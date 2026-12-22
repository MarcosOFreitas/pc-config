<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { listen } from '@tauri-apps/api/event'
  import { onMount } from 'svelte'
  import AddDialog from './AddDialog.svelte'
  import AppIcon from './AppIcon.svelte'
  import Icon from './Icon.svelte'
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

  // '' shows every category; bulk actions act on what is shown.
  let view = $state('')
  const names = $derived(list?.categories.map((c) => c.name) ?? [])
  const shown = $derived(list?.categories.filter((c) => (view ? c.name === view : c.apps.length)) ?? [])

  const apps = $derived(list?.categories.flatMap((c) => c.apps) ?? [])
  const inView = $derived(shown.flatMap((c) => c.apps))
  const listed = $derived(new Set(apps.map(key)))
  const updates = $derived(inView.filter((a) => a.update))
  const missing = $derived(inView.filter((a) => a.installed === false))
  const toUpdate = $derived(updates.filter((a) => selected.includes(key(a))))
  const toInstall = $derived(inView.filter((a) => a.installed !== true && selected.includes(key(a))))

  // One dialog for the three questions about categories and the list.
  type Question = { title: string; text?: string; label: string; input?: boolean; confirm: () => Promise<void> }
  let asking = $state<Question | null>(null)
  let answer = $state('')
  let problem = $state('')
  let question: HTMLDialogElement

  function ask(next: Question) {
    asking = next
    answer = ''
    problem = ''
    question.showModal()
  }

  async function confirm(event: SubmitEvent) {
    event.preventDefault()
    problem = ''
    try {
      await asking?.confirm()
      question.close()
    } catch (e) {
      problem = String(e)
    }
  }

  // The file changed: mirror it here instead of reading the whole machine again.
  const newCategory = () =>
    ask({
      title: 'Nova categoria',
      label: 'Criar',
      input: true,
      confirm: async () => {
        const name = answer.trim()
        await invoke('add_category', { name })
        list?.categories.push({ name, apps: [] })
        view = name
      },
    })

  const deleteCategory = (name: string, count: number) =>
    ask({
      title: `Excluir ${name}?`,
      text: count ? `Os ${count} apps dela saem da lista. Nada é desinstalado.` : 'A categoria está vazia.',
      label: 'Excluir',
      confirm: async () => {
        await invoke('remove_category', { name })
        if (list) list.categories = list.categories.filter((c) => c.name !== name)
        view = ''
      },
    })

  function drop(category: string, app: ListedApp) {
    const found = list?.categories.find((c) => c.name === category)
    if (found) found.apps = found.apps.filter((a) => key(a) !== key(app))
  }

  const removeApp = (category: string, app: ListedApp) =>
    ask({
      title: `Tirar ${app.name} da lista?`,
      text: 'Não desinstala. A entrada sai do apps.json.',
      label: 'Tirar da lista',
      confirm: async () => {
        await invoke('remove_app', { category, manager: app.manager, id: app.id })
        drop(category, app)
      },
    })

  async function moveApp(from: string, to: string, app: ListedApp) {
    error = ''
    try {
      await invoke('move_app', { from, to, manager: app.manager, id: app.id })
      drop(from, app)
      list?.categories.find((c) => c.name === to)?.apps.push(app)
    } catch (e) {
      error = String(e)
    }
  }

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
    <button onclick={() => dialog.open(undefined, view)} disabled={!list}><Icon name="plus" />Adicionar por comando</button>
    <button onclick={load} disabled={loading}><Icon name="refresh" />{loading ? 'Lendo…' : 'Recarregar'}</button>
  </div>
  <form class="row" role="search" onsubmit={search}>
    <input type="search" bind:value={query} aria-label="Buscar aplicativo" placeholder="Buscar em winget, Store, Chocolatey, npm e PyPI" />
    <button class="primary"><Icon name="search" />Buscar</button>
    {#if searched}<button type="button" onclick={clearSearch}>Voltar à lista</button>{/if}
  </form>
  {#if !searched && list}
    <div class="row" role="group" aria-label="Categorias">
      <button aria-pressed={view === ''} onclick={() => (view = '')}>Todas</button>
      {#each list.categories as category (category.name)}
        <button aria-pressed={view === category.name} onclick={() => (view = category.name)}>
          {category.name} <span class="muted">{category.apps.length}</span>
        </button>
      {/each}
      <button onclick={newCategory} disabled={loading}><Icon name="plus" />Nova categoria</button>
    </div>
  {/if}
  <div class="row">
    {#if !searched}
      <button onclick={() => run('install', toInstall.map(key))} disabled={job.running || !toInstall.length}>
        Instalar selecionados ({toInstall.length})
      </button>
      <button onclick={() => run('update', toUpdate.map(key))} disabled={job.running || !toUpdate.length}>
        Atualizar selecionados ({toUpdate.length})
      </button>
      <button onclick={() => run('update', updates.map(key))} disabled={job.running || !updates.length}>
        {view ? 'Atualizar a categoria' : 'Atualizar todos'} ({updates.length})
      </button>
      {#if view}
        <button onclick={() => run('install', missing.map(key))} disabled={job.running || !missing.length}>
          Instalar os que faltam ({missing.length})
        </button>
        {#if view !== 'Terminal'}
          <button onclick={() => deleteCategory(view, inView.length)} disabled={loading}>
            <Icon name="trash" />Excluir categoria
          </button>
        {/if}
      {/if}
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
                  <button onclick={() => dialog.open(found, view)} disabled={!list}>Adicionar</button>
                {/if}
              </span>
            </li>
          {/each}
        </ul>
      {/if}
    </section>
  {/each}
{:else}
  {#each shown as category (category.name)}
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
                {#if view}
                  <select
                    aria-label={`Mover ${app.name} para outra categoria`}
                    value=""
                    disabled={loading}
                    onchange={(e) => moveApp(category.name, e.currentTarget.value, app)}
                  >
                    <option value="" disabled>Mover para…</option>
                    {#each names.filter((n) => n !== category.name) as name}<option>{name}</option>{/each}
                  </select>
                  <button aria-label={`Tirar ${app.name} da lista`} title="Tirar da lista" disabled={loading} onclick={() => removeApp(category.name, app)}>
                    <Icon name="trash" />
                  </button>
                {/if}
              </span>
            </li>
          {/each}
        </ul>
        {#if !category.apps.length}
          <p class="muted">Categoria vazia. Busque um app acima e use Adicionar, ou mova um de outra categoria.</p>
        {/if}
      </section>
  {/each}
{/if}

<AddDialog bind:this={dialog} categories={names} onadded={load} />

<dialog bind:this={question} aria-labelledby="ask-title">
  <form onsubmit={confirm}>
    <h3 id="ask-title">{asking?.title}</h3>
    {#if asking?.text}<p>{asking.text}</p>{/if}
    {#if asking?.input}
      <p><input bind:value={answer} aria-label="Nome da categoria" placeholder="Streaming" maxlength="30" required /></p>
    {/if}
    {#if problem}<p class="error" role="alert">{problem}</p>{/if}
    <menu>
      <button type="button" onclick={() => question.close()}>Cancelar</button>
      <button class="primary">{asking?.label}</button>
    </menu>
  </form>
</dialog>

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
