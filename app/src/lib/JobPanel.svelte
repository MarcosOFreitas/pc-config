<script lang="ts">
  import type { JobLine, JobState } from './types'

  let { job, label = (item: string) => item }: { job: JobState; label?: (item: string) => string } = $props()

  const statusText = { running: 'em andamento', ok: 'concluído', fail: 'falhou' }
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
</script>

{#if job.lines.length && !hidden}
  <section class="job" aria-live="polite">
    <div class="row">
      <h3>{job.running ? 'Trabalhando…' : 'Terminou'}</h3>
      {#if !job.running}<button onclick={() => (hidden = true)}>Fechar</button>{/if}
    </div>
    {#each statuses as [item, state]}
      <p class={{ error: state === 'fail' }}>{label(item)}: {statusText[state]}</p>
    {/each}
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
    padding: 0 12px 8px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
  }
  p {
    margin: 4px 0;
  }
  pre {
    max-height: 240px;
    overflow: auto;
    white-space: pre-wrap;
  }
</style>
