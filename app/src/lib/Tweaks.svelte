<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { listen } from '@tauri-apps/api/event'
  import { onMount } from 'svelte'
  import JobPanel from './JobPanel.svelte'
  import type { JobState, Tweak } from './types'

  let tweaks = $state<Tweak[]>([])
  let loading = $state(false)
  let error = $state('')
  let selected = $state<string[]>([])
  let job = $state<JobState>({ running: false, action: '', lines: [] })

  // Ids waiting for the "cannot be undone" confirmation.
  let pending = $state<string[]>([])
  let confirm: HTMLDialogElement

  const ours = (j: JobState) => j.action === 'apply' || j.action === 'undo'
  const categories = $derived([...new Set(tweaks.map((t) => t.category))])
  const toApply = $derived(tweaks.filter((t) => t.applied !== true && selected.includes(t.id)).map((t) => t.id))
  const irreversible = $derived(tweaks.filter((t) => !t.undo && pending.includes(t.id)))
  const title = (id: string) => tweaks.find((t) => t.id === id)?.title ?? 'Ponto de restauração'

  async function load() {
    loading = true
    error = ''
    try {
      tweaks = (await invoke<{ tweaks: Tweak[] }>('list_tweaks')).tweaks
    } catch (e) {
      error = String(e)
    }
    loading = false
  }

  async function readJob() {
    const wasRunning = job.running
    job = await invoke<JobState>('job_state')
    if (wasRunning && !job.running && ours(job)) {
      selected = []
      load()
    }
  }

  async function run(action: 'apply' | 'undo', items: string[]) {
    error = ''
    try {
      await invoke('start_job', { action, items, admin: true })
    } catch (e) {
      error = String(e)
    }
  }

  function apply(ids: string[]) {
    pending = ids
    if (tweaks.some((t) => !t.undo && ids.includes(t.id))) confirm.showModal()
    else run('apply', ids)
  }

  onMount(() => {
    const listeners = [listen('job', readJob)]
    readJob()
    load()
    return () => listeners.forEach((l) => l.then((unlisten) => unlisten()))
  })
</script>

<header>
  <div class="row">
    <h2>Otimização</h2>
    <p>{tweaks.filter((t) => t.applied).length} de {tweaks.length} aplicados</p>
    <button class="primary" onclick={() => apply(toApply)} disabled={job.running || !toApply.length}>
      Aplicar selecionados ({toApply.length})
    </button>
    <button onclick={load} disabled={loading}>{loading ? 'Lendo…' : 'Recarregar'}</button>
  </div>
  <div class="muted">Pede administrador uma vez por lote e tenta criar um ponto de restauração antes.</div>
</header>

{#if error}<p class="error" role="alert">{error}</p>{/if}
{#if ours(job)}<JobPanel {job} label={title} />{/if}

{#each categories as category (category)}
  <section>
    <h3>{category}</h3>
    <ul class="items">
      {#each tweaks.filter((t) => t.category === category) as tweak (tweak.id)}
        <li>
          <span>
            {#if tweak.applied !== true}
              <input type="checkbox" bind:group={selected} value={tweak.id} aria-label={`Selecionar ${tweak.title}`} />
            {/if}
          </span>
          <span class="name">
            {tweak.title}
            <small>
              {tweak.description}
              {#if tweak.risk === 'medio'}<span class="badge warn">Risco médio</span>{/if}
              {#if tweak.restart}<span class="badge">Vale após reiniciar</span>{/if}
              {#if !tweak.undo}<span class="badge">Sem desfazer</span>{/if}
            </small>
          </span>
          <span class="actions">
            <span class={['badge', { ok: tweak.applied }]}>
              {tweak.applied === null ? 'Não detectado' : tweak.applied ? 'Aplicado' : 'Não aplicado'}
            </span>
            {#if tweak.applied !== true}
              <button onclick={() => apply([tweak.id])} disabled={job.running}>Aplicar</button>
            {:else if tweak.undo}
              <button
                onclick={() => run('undo', [tweak.id])}
                disabled={job.running}
                title="Volta ao valor anterior; sem valor salvo, ao padrão do Windows">Desfazer</button
              >
            {/if}
          </span>
        </li>
      {/each}
    </ul>
  </section>
{/each}

<dialog bind:this={confirm} aria-labelledby="confirm-title">
  <h3 id="confirm-title">Sem desfazer pelo app</h3>
  <p>Para ter de volta, só reinstalando pela Microsoft Store:</p>
  <ul>
    {#each irreversible as tweak (tweak.id)}<li>{tweak.title}</li>{/each}
  </ul>
  <form method="dialog" class="row">
    <button>Cancelar</button>
    <button class="primary" onclick={() => run('apply', pending)}>Aplicar {pending.length}</button>
  </form>
</dialog>

<style>
  ul.items li {
    grid-template-columns: 16px minmax(0, 1fr) minmax(200px, auto);
  }
  .name small .badge {
    margin-left: 8px;
  }
  dialog {
    max-width: 440px;
    color: var(--text);
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
  }
  dialog::backdrop {
    background: rgb(0 0 0 / 0.6);
  }
  form {
    justify-content: flex-end;
  }
</style>
