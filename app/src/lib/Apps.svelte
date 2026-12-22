<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { listen } from '@tauri-apps/api/event'
  import { onMount } from 'svelte'
  import AddDialog from './AddDialog.svelte'
  import AppIcon from './AppIcon.svelte'
  import { key, type AppList, type Found, type JobLine, type JobState, type ListedApp } from './types'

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

  let job = $state<JobState>({ running: false, lines: [] })
  let jobHidden = $state(false)

  let query = $state('')
  let searched = $state('')
  let results = $state<Record<string, { loading: boolean; found: Found[]; error: string }>>({})

  let dialog: AddDialog

  const apps = $derived(list?.categories.flatMap((c) => c.apps) ?? [])
  const listed = $derived(new Set(apps.map(key)))
  const updates = $derived(apps.filter((a) => a.update))
  const toUpdate = $derived(updates.filter((a) => selected.includes(key(a))))
  const toInstall = $derived(apps.filter((a) => a.installed !== true && selected.includes(key(a))))

  const events = $derived(job.lines.map((line) => JSON.parse(line) as JobLine))
  // Last status of each item.
  const statuses = $derived([...new Map(events.flatMap((e) => (e.item && e.status ? [[e.item, e.status] as const] : [])))])
  const log = $derived(events.filter((e) => e.log || e.error).map((e) => (e.item ? `[${e.item}] ${e.log}` : e.error)))
  const jobErrors = $derived(events.filter((e) => e.error).map((e) => e.error))
  const statusText = { running: 'em andamento', ok: 'concluído', fail: 'falhou' }
  const done = $derived(events.find((e) => e.done))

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
    if (job.running) jobHidden = false
    if (wasRunning && !job.running) {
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

{#if job.lines.length && !jobHidden}
  <section class="job" aria-live="polite">
    <div class="row">
      <h3>{job.running ? 'Trabalhando…' : 'Terminou'}</h3>
      {#if !job.running}<button onclick={() => (jobHidden = true)}>Fechar</button>{/if}
    </div>
    {#each statuses as [item, state]}
      <p class={{ error: state === 'fail' }}>{item}: {statusText[state]}</p>
    {/each}
    {#each jobErrors as message}<p class="error">{message}</p>{/each}
    {#if done?.failed?.length}
      <p class="error">
        {done.admin
          ? 'Alguns instaladores por usuário recusam administrador: desmarque e repita.'
          : 'Se o instalador pediu permissão, marque "Como administrador" e repita.'}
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
        <ul>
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
        <ul>
          {#each category.apps as app (key(app))}
            {const actionable = $derived(app.installed !== true || app.update)}
            <li>
              <span>
                {#if actionable}
                  <input type="checkbox" bind:group={selected} value={key(app)} aria-label={`Selecionar ${app.name}`} />
                {/if}
              </span>
              <AppIcon name={app.name} src={icons[key(app)]} />
              <span class="name">{app.name}<small>{app.manager} · {app.id}</small></span>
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
  header {
    position: sticky;
    top: 0;
    z-index: 1;
    display: grid;
    gap: 10px;
    padding: 16px 0 12px;
    background: var(--bg);
  }
  .row {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 8px;
  }
  h2 {
    margin: 0;
    font-size: 20px;
  }
  header p {
    margin: 0 auto 0 4px;
    color: var(--muted);
  }
  input[type='search'] {
    flex: 1;
  }
  .check {
    display: flex;
    align-items: center;
    gap: 6px;
    margin-left: auto;
  }
  h3 {
    font-size: 12px;
    text-transform: uppercase;
    letter-spacing: 0.06em;
    color: var(--muted);
  }
  ul {
    list-style: none;
    margin: 0;
    padding: 0;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
  }
  li {
    display: grid;
    grid-template-columns: 16px 32px minmax(0, 1fr) auto minmax(200px, auto);
    align-items: center;
    gap: 12px;
    padding: 8px 12px;
  }
  li + li {
    border-top: 1px solid var(--border);
  }
  .name {
    overflow-wrap: anywhere;
  }
  .name small {
    display: block;
    color: var(--muted);
  }
  .actions {
    display: flex;
    justify-content: flex-end;
    align-items: center;
    gap: 10px;
  }
  .badge {
    font-size: 12px;
    color: var(--muted);
  }
  .badge.ok {
    color: var(--ok);
  }
  .badge.warn {
    color: var(--warn);
  }
  .job {
    margin-top: 8px;
    padding: 0 12px 8px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
  }
  .job p {
    margin: 4px 0;
  }
  pre {
    max-height: 240px;
    overflow: auto;
    white-space: pre-wrap;
  }
</style>
