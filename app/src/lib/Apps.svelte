<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { listen } from '@tauri-apps/api/event'
  import { onMount } from 'svelte'
  import AddDialog from './AddDialog.svelte'
  import AppIcon from './AppIcon.svelte'
  import JobPanel from './JobPanel.svelte'
  import { key, type AppList, type Found, type JobState, type ListedApp } from './types'

  const sources = [
    ['winget', 'winget'],
    ['msstore', 'Microsoft Store'],
    ['choco', 'Chocolatey'],
    ['npm', 'npm'],
    ['pypi', 'PyPI (uv, só nome exato)'],
  ] as const

  let list = $state<AppList | null>(null)
  let icons = $state<Record<string, string>>({})
  let loading = $state(false)
  let error = $state('')
  let selected = $state<string[]>([])
  let admin = $state(false)

  let job = $state<JobState>({ running: false, action: '', lines: [] })
  const ours = (j: JobState) => j.action === 'install' || j.action === 'update'

  let query = $state('')
  let searched = $state('')
  let results = $state<Record<string, { loading: boolean; found: Found[]; error: string }>>({})

  let dialog: AddDialog

  const apps = $derived(list?.categories.flatMap((c) => c.apps) ?? [])
  const listed = $derived(new Set(apps.map(key)))
  const updates = $derived(apps.filter((a) => a.update))
  const toUpdate = $derived(updates.filter((a) => selected.includes(key(a))))
  const toInstall = $derived(apps.filter((a) => a.installed !== true && selected.includes(key(a))))

  async function load() {
    loading = true
    error = ''
    try {
      list = await invoke<AppList>('list_apps')
      // Slower than the list: rows show the initial until the icons arrive.
      invoke<Record<string, string>>('icons')
        .then((found) => (icons = found))
        .catch(() => {})
    } catch (e) {
      error = String(e)
    }
    loading = false
  }

  let installingModule = $state(false)
  async function installModule() {
    installingModule = true
    try {
      await invoke('install_module')
      await load()
    } catch (e) {
      error = String(e)
    }
    installingModule = false
  }

  async function readJob() {
    const wasRunning = job.running
    job = await invoke<JobState>('job_state')
    if (wasRunning && !job.running && ours(job)) {
      selected = []
      load()
    }
  }

  async function run(action: 'install' | 'update', items: string[]) {
    error = ''
    try {
      await invoke('start_job', { action, items, admin })
    } catch (e) {
      error = String(e)
    }
  }

  function search(event: SubmitEvent) {
    event.preventDefault()
    const text = query.trim()
    if (!text) return
    searched = text
    results = Object.fromEntries(sources.map(([id]) => [id, { loading: true, found: [], error: '' }]))
    // Each source answers on its own: a slow or missing one does not hold the others.
    for (const [source] of sources) {
      invoke<{ results: Found[] }>('search', { source, query: text })
        .then((answer) => {
          if (searched === text) results[source] = { loading: false, found: answer.results, error: '' }
        })
        .catch((e) => {
          if (searched === text) results[source] = { loading: false, found: [], error: String(e) }
        })
    }
  }

  function clearSearch() {
    query = ''
    searched = ''
  }

  function status(app: ListedApp) {
    if (app.installed === null) return 'Desconhecido'
    if (app.update) return 'Atualização'
    return app.installed ? 'Instalado' : 'Não instalado'
  }

  onMount(() => {
    const listeners = [listen('job', readJob), listen('reload', load)]
    readJob()
    load()
    return () => listeners.forEach((l) => l.then((unlisten) => unlisten()))
  })
</script>

<header>
  <div class="row">
    <h2>Aplicativos</h2>
    <p>{apps.filter((a) => a.installed).length} de {apps.length} instalados · {updates.length} com atualização</p>
    <button onclick={() => dialog.open()} disabled={!list}>Adicionar por comando</button>
    <button onclick={load} disabled={loading}>{loading ? 'Lendo…' : 'Recarregar'}</button>
  </div>
  <form class="row" role="search" onsubmit={search}>
    <input type="search" bind:value={query} aria-label="Buscar aplicativo" placeholder="Buscar em winget, Store, Chocolatey, npm e PyPI" />
    <button class="primary">Buscar</button>
    {#if searched}<button type="button" onclick={clearSearch}>Voltar à lista</button>{/if}
  </form>
  <div class="row">
    {#if !searched}
      <button onclick={() => run('install', toInstall.map(key))} disabled={job.running || !toInstall.length}>
        Instalar selecionados ({toInstall.length})
      </button>
      <button onclick={() => run('update', toUpdate.map(key))} disabled={job.running || !toUpdate.length}>
        Atualizar selecionados ({toUpdate.length})
      </button>
      <button onclick={() => run('update', updates.map(key))} disabled={job.running || !updates.length}>
        Atualizar todos ({updates.length})
      </button>
    {/if}
    <label class="check"><input type="checkbox" bind:checked={admin} /> Como administrador</label>
  </div>
</header>

{#if error}<p class="error" role="alert">{error}</p>{/if}
{#if list && !list.module}
  <p class="error">
    Falta o módulo Microsoft.WinGet.Client: sem ele o app não lê nem busca no winget.
    <button onclick={installModule} disabled={installingModule}>
      {installingModule ? 'Instalando…' : 'Baixar da PowerShell Gallery (só para seu usuário)'}
    </button>
  </p>
{/if}

{#if ours(job)}<JobPanel {job} />{/if}

{#if searched}
  {#each sources as [source, label]}
    {const group = $derived(results[source])}
    <section>
      <h3>{label}</h3>
      {#if group.loading}
        <p class="muted">Buscando…</p>
      {:else if group.error}
        <p class="error">{group.error}</p>
      {:else if !group.found.length}
        <p class="muted">Nada encontrado.</p>
      {:else}
        <ul class="items">
          {#each group.found as found (found.id)}
            <li>
              <span></span>
              <AppIcon name={found.name} />
              <span class="name">{found.name}<small>{found.manager} · {found.id}</small></span>
              <span class="muted">{found.version ?? ''}</span>
              <span class="actions">
                {#if found.installed}
                  <span class="badge ok">Instalado</span>
                {:else}
                  <button onclick={() => run('install', [key(found)])} disabled={job.running}>Instalar</button>
                {/if}
                {#if listed.has(key(found))}
                  <span class="badge">Na lista</span>
                {:else}
                  <button onclick={() => dialog.open(found)} disabled={!list}>Adicionar</button>
                {/if}
              </span>
            </li>
          {/each}
        </ul>
      {/if}
    </section>
  {/each}
{:else}
  {#each list?.categories ?? [] as category (category.name)}
    {#if category.apps.length}
      <section>
        <h3>{category.name}</h3>
        <ul class="items">
          {#each category.apps as app (key(app))}
            {const actionable = $derived(app.installed !== true || app.update)}
            <li>
              <span>
                {#if actionable}
                  <input type="checkbox" bind:group={selected} value={key(app)} aria-label={`Selecionar ${app.name}`} />
                {/if}
              </span>
              <AppIcon name={app.name} src={icons[key(app)]} />
              <span class="name">{app.name}<small>{app.manager} · {app.id}{app.optional ? ' · opcional' : ''}</small></span>
              <span class="muted">{app.version ?? ''}{app.latest ? ` → ${app.latest}` : ''}</span>
              <span class="actions">
                <span class={['badge', { ok: app.installed && !app.update, warn: app.update }]}>{status(app)}</span>
                {#if actionable}
                  <button onclick={() => run(app.update ? 'update' : 'install', [key(app)])} disabled={job.running}>
                    {app.update ? 'Atualizar' : 'Instalar'}
                  </button>
                {/if}
              </span>
            </li>
          {/each}
        </ul>
      </section>
    {/if}
  {/each}
{/if}

<AddDialog bind:this={dialog} categories={list?.categories.map((c) => c.name) ?? []} onadded={load} />

<style>
  input[type='search'] {
    flex: 1;
  }
  .check {
    display: flex;
    align-items: center;
    gap: 6px;
    margin-left: auto;
  }
  li {
    grid-template-columns: 16px 32px minmax(0, 1fr) auto minmax(200px, auto);
  }
</style>
