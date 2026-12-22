<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { listen } from '@tauri-apps/api/event'
  import { onMount } from 'svelte'
  import Icon from './Icon.svelte'
  import JobPanel from './JobPanel.svelte'
  import Segmented from './Segmented.svelte'
  import type { JobState, Preset, Tweak } from './types'

  let tweaks = $state<Tweak[]>([])
  let presets = $state<Preset[]>([])
  let loading = $state(false)
  let error = $state('')
  let selected = $state<string[]>([])
  let job = $state<JobState>({ running: false, action: '', lines: [] })

  // Ids waiting for the "cannot be undone" confirmation.
  let pending = $state<string[]>([])
  let confirm: HTMLDialogElement

  const ours = (j: JobState) => ['apply', 'undo', 'restore'].includes(j.action)
  type Filter = 'all' | 'pending' | 'applied'
  let filter = $state<Filter>('all')
  const matches: Record<Filter, (t: Tweak) => boolean> = {
    all: () => true,
    pending: (t) => t.applied !== true,
    applied: (t) => t.applied === true,
  }
  const visible = $derived(tweaks.filter(matches[filter]))
  const categories = $derived([...new Set(visible.map((t) => t.category))])
  // Nothing hidden by the filter is ever applied.
  const toApply = $derived(visible.filter((t) => t.applied !== true && selected.includes(t.id)).map((t) => t.id))
  const count = (which: Filter) => tweaks.filter(matches[which]).length

  function preset(chosen: Preset) {
    // A preset ticks what is left to apply: it has to be on screen.
    if (filter === 'applied') filter = 'all'
    selected = left(chosen)
  }
  const irreversible = $derived(tweaks.filter((t) => !t.undo && pending.includes(t.id)))
  // A preset is on while the ticked boxes are exactly what is left of it.
  const left = (preset: Preset) => preset.tweaks.filter((id) => tweaks.some((t) => t.id === id && t.applied !== true))
  const active = $derived(
    presets.find((p) => selected.length && left(p).length === selected.length && left(p).every((id) => selected.includes(id))),
  )
  const title = (id: string) => tweaks.find((t) => t.id === id)?.title ?? 'Ponto de restauração'

  async function load() {
    loading = true
    error = ''
    try {
      ;({ tweaks, presets } = await invoke<{ tweaks: Tweak[]; presets: Preset[] }>('list_tweaks'))
    } catch (e) {
      error = String(e)
    }
    loading = false
  }

  async function readJob() {
    const wasRunning = job.running
    job = await invoke<JobState>('job_state')
    if (wasRunning && !job.running && ours(job)) {
      // A restore point changes no tweak: the ticked boxes stay.
      if (job.action !== 'restore') selected = []
      load()
    }
  }

  async function run(action: 'apply' | 'undo' | 'restore', items: string[]) {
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
      <Icon name="check" />Aplicar selecionados ({toApply.length})
    </button>
    <button onclick={load} disabled={loading} title="Recarregar">
      <Icon name="refresh" /><span class="wide-only">{loading ? 'Lendo…' : 'Recarregar'}</span>
    </button>
  </div>
</header>

{#if error}<p class="error" role="alert">{error}</p>{/if}
{#if ours(job)}<JobPanel {job} label={title} />{/if}

<div class="row">
  <Segmented
    name="tweaks-filter"
    label="Mostrar"
    value={filter}
    options={[
      { value: 'all', label: `Todos (${tweaks.length})` },
      { value: 'pending', label: `Não aplicados (${count('pending')})` },
      { value: 'applied', label: `Aplicados (${count('applied')})` },
    ]}
    onchange={(next) => (filter = next)}
  />
  <span class="spacer"></span>
  <button onclick={() => run('restore', ['ponto-de-restauracao'])} disabled={job.running}>
    <Icon name="shield" />Criar ponto de restauração
  </button>
</div>
<div class="row presets" role="group" aria-label="Presets">
  <span class="muted">Presets:</span>
  {#each presets as item (item.id)}
    <button class="small" aria-pressed={active === item} onclick={() => preset(item)}>
      {item.title} <span class="muted">{left(item).length}</span>
    </button>
  {/each}
  {#if selected.length}<button class="small quiet" onclick={() => (selected = [])}>Limpar seleção</button>{/if}
</div>
<p class="muted" aria-live="polite">
  {#if active}
    {active.description} Confira os itens marcados e use Aplicar.
  {:else}
    Um preset só marca os itens. Aplicar pede administrador uma vez e tenta criar um ponto de restauração antes.
  {/if}
</p>

{#if tweaks.length && !visible.length}
  <p class="muted">Nada com esse filtro. <button onclick={() => (filter = 'all')}>Mostrar todos</button></p>
{/if}
{#each categories as category (category)}
  <section>
    <h3>{category}</h3>
    <ul class="items">
      {#each visible.filter((t) => t.category === category) as tweak (tweak.id)}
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
  form {
    justify-content: flex-end;
  }
  .spacer {
    flex: 1;
  }
  .presets {
    margin-top: 10px;
  }
</style>
