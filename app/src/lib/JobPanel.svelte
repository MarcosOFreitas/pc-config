<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import Icon from './Icon.svelte'
  import type { ComponentProps } from 'svelte'
  import type { JobLine, JobState } from './types'

  let { job, label = (item: string) => item }: { job: JobState; label?: (item: string) => string } = $props()

  const statusText = { running: 'em andamento', ok: 'concluído', fail: 'falhou' }
  // What the little PC shows for each action: verb, icon and how the icon moves.
  const kinds: Record<string, { verb: string; icon: ComponentProps<typeof Icon>['name']; move: 'in' | 'up' | 'out' | 'spin' }> = {
    install: { verb: 'Instalando', icon: 'download', move: 'in' },
    font: { verb: 'Instalando a fonte', icon: 'download', move: 'in' },
    extensions: { verb: 'Instalando', icon: 'download', move: 'in' },
    update: { verb: 'Atualizando', icon: 'update', move: 'up' },
    uninstall: { verb: 'Desinstalando', icon: 'trash', move: 'out' },
    purge: { verb: 'Desinstalando', icon: 'trash', move: 'out' },
    clean: { verb: 'Limpando', icon: 'trash', move: 'out' },
    'extensions-remove': { verb: 'Removendo', icon: 'trash', move: 'out' },
    apply: { verb: 'Aplicando', icon: 'refresh', move: 'spin' },
    undo: { verb: 'Desfazendo', icon: 'refresh', move: 'spin' },
    restore: { verb: 'Criando o ponto de restauração', icon: 'shield', move: 'spin' },
  }

  let hidden = $state(false)
  $effect(() => {
    if (job.running) hidden = false
  })

  const events = $derived(job.lines.map((line) => JSON.parse(line) as JobLine))
  // Last status of each item.
  const statuses = $derived([...new Map(events.flatMap((e) => (e.item && e.status ? [[e.item, e.status] as const] : [])))])
  const log = $derived(events.filter((e) => e.log || e.error).map((e) => (e.item ? `[${label(e.item)}] ${e.log}` : e.error)))
  const errors = $derived(events.filter((e) => e.error).map((e) => e.error))
  const done = $derived(events.find((e) => e.done))
  const apps = $derived(['install', 'update', 'uninstall', 'purge'].includes(job.action))

  const kind = $derived(kinds[job.action] ?? { verb: 'Trabalhando', icon: 'refresh', move: 'spin' as const })
  const current = $derived(statuses.find(([, status]) => status === 'running')?.[0])
  const finished = $derived(statuses.filter(([, status]) => status !== 'running'))
  const total = $derived(Math.max(job.total ?? 1, statuses.length))
  const failed = $derived(finished.some(([, status]) => status === 'fail') || errors.length > 0)
  const lastLine = $derived(events.findLast((e) => e.log && e.item === current)?.log)
  const stop = (force: boolean) => invoke('cancel_job', { force })
  const title = $derived.by(() => {
    if (!job.running) return done?.cancelled || job.stopping ? 'Cancelado' : failed ? 'Terminou com falha' : 'Pronto'
    if (job.action === 'restore') return `${kind.verb}…`
    return current ? `${kind.verb} ${label(current)}…` : 'Preparando…'
  })
</script>

{#if job.lines.length && !hidden || job.running}
  <section class={['job', { running: job.running }]}>
    <div class="head">
      <div class={['pc', job.running ? kind.move : failed ? 'failed' : 'ok']} aria-hidden="true">
        <div class="screen"><Icon name={job.running ? kind.icon : failed ? 'close' : 'check'} /></div>
        <div class="stand"></div>
      </div>
      <div class="what">
        <h3 aria-live="polite">{title}</h3>
        {#if job.running}
          <div
            class="track"
            role="progressbar"
            aria-label="Progresso"
            aria-valuemin="0"
            aria-valuemax={total}
            aria-valuenow={total === 1 ? undefined : finished.length}
          >
            <div style:width={`${(100 * finished.length) / total}%`}></div>
          </div>
          <p class="live">
            {#if total > 1}<strong>{Math.min(finished.length + 1, total)} de {total}</strong>{/if}
            <span aria-hidden="true">{job.stopping ? 'Parando depois deste item…' : (lastLine ?? 'Aguarde, pode levar alguns minutos.')}</span>
          </p>
        {/if}
      </div>
      {#if !job.running}
        <button onclick={() => (hidden = true)}>Fechar</button>
      {:else if !job.stopping && total > 1}
        <button onclick={() => stop(false)}>Parar depois deste item</button>
      {:else if job.forceable}
        <button onclick={() => stop(true)} title="Encerra o instalador que está rodando: o item pode ficar pela metade">Forçar parada</button>
      {/if}
    </div>
    {#if !job.running || total > 1}
      {#each finished as [item, state]}
        <p class={{ error: state === 'fail' }}>{label(item)}: {statusText[state]}</p>
      {/each}
    {/if}
    {#each errors as message}<p class="error">{message}</p>{/each}
    {#if done?.failed?.length}
      <p class="error">
        {#if !apps}
          Veja o motivo no log.
        {:else if done.admin}
          Alguns instaladores por usuário recusam administrador: desmarque e repita.
        {:else}
          Se o instalador pediu permissão, marque "Como administrador" e repita.
        {/if}
      </p>
    {/if}
    {#if log.length}
      <details>
        <summary>Log</summary>
        <pre>{log.join('\n')}</pre>
      </details>
    {/if}
  </section>
{/if}

<style>
  .job {
    margin-top: 8px;
    padding: 12px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
  }
  /* Stays in sight while working, however far the list was scrolled. */
  .job.running {
    position: sticky;
    top: 8px;
    z-index: 3;
    border-color: var(--accent);
    box-shadow: 0 6px 18px rgb(0 0 0 / 25%);
  }
  .head {
    display: flex;
    align-items: center;
    gap: 16px;
  }
  .what {
    flex: 1;
    min-width: 0;
  }
  /* A sentence, not a section label. */
  h3 {
    margin: 0;
    color: var(--text);
    font-size: 1em;
    letter-spacing: normal;
    text-transform: none;
  }
  p {
    margin: 4px 0;
  }
  .live {
    display: flex;
    gap: 8px;
    color: var(--muted);
    font-size: 0.85em;
  }
  .live strong {
    flex: none;
  }
  .live span {
    overflow: hidden;
    white-space: nowrap;
    text-overflow: ellipsis;
  }
  pre {
    max-height: 240px;
    overflow: auto;
    white-space: pre-wrap;
  }

  .pc {
    flex: none;
    color: var(--accent);
  }
  .screen {
    display: grid;
    place-items: center;
    width: 64px;
    height: 44px;
    overflow: hidden;
    border: 3px solid currentColor;
    border-radius: 6px;
    font-size: 22px;
  }
  .stand {
    width: 30px;
    height: 7px;
    margin: 0 auto;
    background: currentColor;
    clip-path: polygon(30% 0, 70% 0, 70% 55%, 100% 55%, 100% 100%, 0 100%, 0 55%, 30% 55%);
  }
  .pc.failed {
    color: var(--warn);
  }

  .track {
    position: relative;
    height: 6px;
    margin-top: 6px;
    overflow: hidden;
    background: var(--border);
    border-radius: 3px;
  }
  .track div {
    height: 100%;
    background: var(--accent);
    border-radius: 3px;
    transition: width 300ms ease-out;
  }
  /* Moves over the finished part: the current item is still being worked on. */
  .track::after {
    content: '';
    position: absolute;
    inset: 0 auto 0 0;
    width: 30%;
    background: color-mix(in srgb, var(--accent) 60%, transparent);
    border-radius: 3px;
  }

  /* These play even with the Windows animation effects off: they are the only sign that a long
     install is still alive, small and in place. Decorative transitions elsewhere do follow it. */
  .in .screen :global(svg) {
    animation: drop 1.2s ease-in infinite;
  }
  .up .screen :global(svg) {
    animation: rise 1.2s ease-in infinite;
  }
  .out .screen :global(svg) {
    animation: shake 0.9s ease-in-out infinite;
  }
  .spin .screen :global(svg) {
    animation: spin 1.4s linear infinite;
  }
  .running .screen {
    animation: glow 1.6s ease-in-out infinite alternate;
  }
  .track::after {
    animation: slide 1.3s ease-in-out infinite;
  }
  @keyframes drop {
    from {
      translate: 0 -30px;
    }
    55%,
    80% {
      translate: 0 0;
      opacity: 1;
    }
    to {
      translate: 0 6px;
      opacity: 0;
    }
  }
  @keyframes rise {
    from {
      translate: 0 30px;
    }
    55%,
    80% {
      translate: 0 0;
      opacity: 1;
    }
    to {
      translate: 0 -8px;
      opacity: 0;
    }
  }
  @keyframes shake {
    25% {
      rotate: -12deg;
    }
    75% {
      rotate: 12deg;
    }
  }
  @keyframes spin {
    to {
      rotate: 360deg;
    }
  }
  @keyframes glow {
    to {
      background: color-mix(in srgb, var(--accent) 18%, transparent);
    }
  }
  @keyframes slide {
    from {
      translate: -100% 0;
    }
    to {
      translate: 340% 0;
    }
  }
</style>
