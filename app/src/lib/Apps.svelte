<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { listen } from '@tauri-apps/api/event'
  import { onMount } from 'svelte'
  import AddDialog from './AddDialog.svelte'
  import AppIcon from './AppIcon.svelte'
  import { animate, applySettings, settings } from './appearance.svelte'
  import AppItem from './AppItem.svelte'
  import Icon from './Icon.svelte'
  import JobPanel from './JobPanel.svelte'
  import { nav } from './nav.svelte'
  import Segmented from './Segmented.svelte'
  import { key, type AppList, type Found, type JobLine, type JobState, type Leftover, type ListedApp } from './types'
  import UninstallDialogs from './UninstallDialogs.svelte'

  const sources = [
    ['winget', 'winget'],
    ['msstore', 'Microsoft Store'],
    ['choco', 'Chocolatey'],
    ['npm', 'npm'],
    ['pypi', 'PyPI (uv, só nome exato)'],
  ] as const

  let list = $state<AppList | null>(null)
  function lastIcons(): Record<string, string> {
    try {
      return JSON.parse(localStorage.getItem('icons') ?? '{}')
    } catch {
      return {}
    }
  }
  let icons = $state(lastIcons())
  let loading = $state(false)
  let error = $state('')
  let selected = $state<string[]>([])
  let admin = $state(false)

  let job = $state<JobState>({ running: false, action: '', lines: [] })
  const ours = (j: JobState) => ['install', 'update', 'uninstall', 'purge', 'clean'].includes(j.action)
  let uninstaller: UninstallDialogs
  // Paths of the leftovers being removed, to name them in the queue panel.
  let leftoverPaths = $state<Record<string, string>>({})
  let done = $state('')

  let query = $state('')
  let searched = $state('')
  let results = $state<Record<string, { loading: boolean; found: Found[]; error: string }>>({})

  let dialog: AddDialog

  // Bulk actions act on what is shown.
  const view = $derived(nav.view)
  type Filter = 'all' | 'installed' | 'updates' | 'missing'
  let filter = $state<Filter>('all')
  const matches: Record<Filter, (a: ListedApp) => boolean> = {
    all: () => true,
    installed: (a) => a.installed === true,
    updates: (a) => a.update,
    missing: (a) => a.installed !== true,
  }
  const names = $derived(list?.categories.map((c) => c.name) ?? [])
  const inCategory = $derived(list?.categories.filter((c) => !view || c.name === view) ?? [])
  const shown = $derived(
    inCategory
      .map((c) => ({ name: c.name, apps: c.apps.filter(matches[filter]) }))
      // A new, empty category still shows when it is the one open.
      .filter((c) => c.apps.length || (view && filter === 'all')),
  )

  const apps = $derived(list?.categories.flatMap((c) => c.apps) ?? [])
  const inView = $derived(shown.flatMap((c) => c.apps))
  const listed = $derived(new Set(apps.map(key)))
  const updates = $derived(inCategory.flatMap((c) => c.apps).filter((a) => a.update))
  // Optional apps (the other terminals) only come in when their category is the one open.
  const missing = $derived(inCategory.flatMap((c) => c.apps).filter((a) => a.installed === false && (view || !a.optional)))
  // What is ticked and visible: nothing hidden by a filter is ever acted on.
  const picked = $derived(inView.filter((a) => selected.includes(key(a))))
  const toUpdate = $derived(picked.filter((a) => a.update))
  const toInstall = $derived(picked.filter((a) => a.installed !== true))
  const toRemove = $derived(picked.filter((a) => a.installed === true))

  function toggle(item: string) {
    selected = selected.includes(item) ? selected.filter((k) => k !== item) : [...selected, item]
  }

  const uninstall = (which: ListedApp[]) => uninstaller.ask(which.map((a) => ({ key: key(a), name: a.name })))

  function setLayout(layout: 'list' | 'grid') {
    animate(() => {
      settings.layout = layout
      applySettings()
    })
  }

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

  // Taking the list to another machine: a copy of apps.json goes out and comes back in.
  async function exportList() {
    error = ''
    try {
      done = `Lista salva em ${await invoke<string>('export_apps')}`
    } catch (e) {
      error = String(e)
    }
  }

  let listMenu: HTMLDivElement
  function fromMenu(action: () => void) {
    listMenu.hidePopover()
    action()
  }

  let picker: HTMLInputElement
  let importer: HTMLDialogElement
  let incoming = $state({ text: '', file: '', total: 0, added: 0, removed: 0 })

  async function pickFile() {
    const file = picker.files?.[0]
    picker.value = '' // the same file can be picked again
    if (!file) return
    error = ''
    done = ''
    try {
      if (file.size > 200_000) throw 'Arquivo grande demais para uma lista de apps.'
      const text = await file.text()
      const changes = await invoke<{ total: number; added: number; removed: number }>('preview_import', { text })
      if (!changes.added && !changes.removed) done = `${file.name} tem os mesmos apps da sua lista.`
      else {
        incoming = { text, file: file.name, ...changes }
        importer.showModal()
      }
    } catch (e) {
      error = String(e)
    }
  }

  async function importList(replace: boolean) {
    importer.close()
    try {
      await invoke('import_apps', { text: incoming.text, replace })
      nav.view = ''
      await load()
      done = 'Lista importada. A anterior ficou em apps.json.bak.'
    } catch (e) {
      error = String(e)
    }
  }

  const installMissing = () =>
    ask({
      title: `Instalar ${missing.length} apps?`,
      text: missing.map((a) => a.name).join(', '),
      label: 'Instalar',
      confirm: () => run('install', missing.map(key)),
    })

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
        nav.view = name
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
        nav.view = ''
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
      // Slower than the list: the icons of the last time stand in until these arrive.
      const installed = list.categories.flatMap((c) => c.apps).filter((a) => a.installed)
      invoke<Record<string, string>>('icons', { apps: installed.map((a) => ({ key: key(a), name: a.name })) })
        .then((found) => {
          icons = found
          try {
            localStorage.setItem('icons', JSON.stringify(found))
          } catch {
            // Too big for the window's storage: they are read again next time.
          }
        })
        .catch(() => {})
    } catch (e) {
      error = String(e)
    }
    loading = false
  }

  // Suggestions are read the first time they are opened.
  let shelf = $state<'mine' | 'recommended'>('mine')
  let recommended = $state<AppList | null>(null)
  async function loadRecommended() {
    try {
      recommended = await invoke<AppList>('list_recommended')
    } catch (e) {
      error = String(e)
    }
  }
  function showShelf(next: 'mine' | 'recommended') {
    shelf = next
    selected = []
    if (next === 'recommended' && !recommended) loadRecommended()
  }
  const suggested = $derived(recommended?.categories.flatMap((c) => c.apps) ?? [])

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
      if (job.action === 'purge') reviewLeftovers(job.lines)
      load()
      if (recommended) loadRecommended()
    }
  }

  function reviewLeftovers(lines: string[]) {
    const events = lines.map((line) => JSON.parse(line) as JobLine)
    const found = events.flatMap((e) =>
      (e.leftovers ?? []).map((item) => ({ ...item, app: apps.find((a) => key(a) === e.item)?.name ?? e.item ?? '' })),
    )
    leftoverPaths = Object.fromEntries(found.map((item) => [item.id, item.path]))
    if (found.length) uninstaller.review(found)
    // Nothing to say when the uninstall itself failed: the panel already does.
    else if (events.some((e) => e.leftovers)) done = 'Desinstalado. Não sobrou nada que o app reconheça.'
  }

  async function run(action: 'install' | 'update' | 'uninstall' | 'purge' | 'clean', items: string[]) {
    error = ''
    done = ''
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

  $effect(() => {
    nav.categories = list?.categories.map((c) => ({ name: c.name, count: c.apps.length })) ?? []
  })

  onMount(() => {
    nav.pick = (name) => {
      nav.view = name
      shelf = 'mine'
      clearSearch()
    }
    nav.add = newCategory
    const listeners = [listen('job', readJob), listen('reload', load)]
    readJob()
    load()
    return () => listeners.forEach((l) => l.then((unlisten) => unlisten()))
  })
</script>

<header>
  <div class="row">
    <h2>Aplicativos</h2>
    <p>{apps.filter((a) => a.installed).length} de {apps.length} instalados · {apps.filter((a) => a.update).length} com atualização</p>
    <button onclick={() => dialog.open(undefined, view)} disabled={!list}><Icon name="plus" />Adicionar por comando</button>
    <button onclick={load} disabled={loading} title="Recarregar">
      <Icon name="refresh" /><span class="wide-only">{loading ? 'Lendo…' : 'Recarregar'}</span>
    </button>
    <button popovertarget="list-menu" style="anchor-name: --list-menu" disabled={!list} aria-label="Importar ou exportar a lista" title="Importar ou exportar a lista">
      <Icon name="more" />
    </button>
    <div id="list-menu" bind:this={listMenu} popover class="menu" style="position-anchor: --list-menu">
      <button onclick={() => fromMenu(exportList)}>Exportar lista</button>
      <button onclick={() => fromMenu(() => picker.click())} disabled={loading || job.running}>Importar lista…</button>
    </div>
  </div>
  <form class="row" role="search" onsubmit={search}>
    <input type="search" bind:value={query} aria-label="Buscar aplicativo" placeholder="Buscar em winget, Store, Chocolatey, npm e PyPI" />
    <button class="primary"><Icon name="search" />Buscar</button>
    {#if searched}<button type="button" onclick={clearSearch}>Voltar à lista</button>{/if}
  </form>
</header>

{#snippet asAdmin()}
  <label class="check"><input type="checkbox" bind:checked={admin} /> Como administrador</label>
{/snippet}

{#if !searched && list}
  <div class="row toolbar">
    <Segmented
      name="source"
      label="Lista"
      value={shelf}
      options={[
        { value: 'mine', label: 'Minha lista' },
        { value: 'recommended', label: 'Recomendados' },
      ]}
      onchange={showShelf}
    />
    {#if shelf === 'mine' && nav.categoriesHidden}
      <select aria-label="Categoria" bind:value={nav.view}>
        <option value="">Todas as categorias</option>
        {#each list.categories as category (category.name)}
          <option value={category.name}>{category.name} ({category.apps.length})</option>
        {/each}
      </select>
      <button onclick={newCategory} disabled={loading} title="Nova categoria" aria-label="Nova categoria"><Icon name="plus" /></button>
    {/if}
    {#if shelf === 'mine'}
    <Segmented
      name="filter"
      label="Mostrar"
      value={filter}
      options={[
        { value: 'all', label: 'Todos' },
        { value: 'installed', label: 'Instalados' },
        { value: 'updates', label: 'Atualizações' },
        { value: 'missing', label: 'Faltando' },
      ]}
      onchange={(next) => (filter = next)}
    />
    {/if}
  </div>
  {#if shelf === 'mine'}
  <div class="row toolbar">
    <button onclick={() => run('update', updates.map(key))} disabled={job.running || !updates.length}>
      <Icon name="update" />{view ? 'Atualizar a categoria' : 'Atualizar todos'} ({updates.length})
    </button>
    <button onclick={installMissing} disabled={job.running || !missing.length}>
      <Icon name="download" />Instalar os que faltam ({missing.length})
    </button>
    {@render asAdmin()}
    <span class="spacer"></span>
    {#if view && view !== 'Terminal'}
      <button class="quiet" onclick={() => deleteCategory(view, inCategory[0]?.apps.length ?? 0)} disabled={loading}>
        <Icon name="trash" />Excluir categoria
      </button>
    {/if}
    <Segmented
      name="layout"
      label="Visualização"
      value={settings.layout}
      options={[
        { value: 'list', label: 'Lista', icon: 'list' },
        { value: 'grid', label: 'Blocos', icon: 'grid' },
      ]}
      onchange={setLayout}
    />
  </div>
  {/if}
{/if}

{#if error}<p class="error" role="alert">{error}</p>{/if}
{#if list && !list.module}
  <p class="error">
    Falta o módulo Microsoft.WinGet.Client: sem ele o app não lê nem busca no winget.
    <button onclick={installModule} disabled={installingModule}>
      {installingModule ? 'Instalando…' : 'Baixar da PowerShell Gallery (só para seu usuário)'}
    </button>
  </p>
{/if}

{#if done}<p role="status">{done}</p>{/if}
{#if ours(job)}
  <JobPanel {job} label={(item) => leftoverPaths[item] ?? [...apps, ...suggested].find((a) => key(a) === item)?.name ?? item} />
{/if}

{#snippet offer(found: Found)}
  <li>
    <span></span>
    <AppIcon name={found.name} src={icons[key(found)]} />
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
{/snippet}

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
            {@render offer(found)}
          {/each}
        </ul>
      {/if}
    </section>
  {/each}
{:else if shelf === 'recommended'}
  <p class="muted">Os mais baixados no Chocolatey (dezembro de 2026), sem drivers e componentes, e outros de uso comum.</p>
  {#each recommended?.categories ?? [] as category (category.name)}
    <section>
      <h3>{category.name}</h3>
      <ul class="items">
        {#each category.apps as app (key(app))}
          {@render offer({ ...app, installed: app.installed === true })}
        {/each}
      </ul>
    </section>
  {:else}
    <p class="muted">Lendo o que já está instalado…</p>
  {/each}
{:else}
  {#each shown as category (category.name)}
    <section>
      <h3>{category.name}</h3>
      <ul class={['items', 'apps', settings.layout]}>
        {#each category.apps as app (key(app))}
          <AppItem
            {app}
            icon={icons[key(app)]}
            others={names.filter((n) => n !== category.name)}
            picked={selected.includes(key(app))}
            ontoggle={() => toggle(key(app))}
            busy={job.running}
            editing={loading}
            onrun={(action) => run(action, [key(app)])}
            onuninstall={() => uninstall([app])}
            onmove={(to) => moveApp(category.name, to, app)}
            onremove={() => removeApp(category.name, app)}
          />
        {/each}
      </ul>
      {#if !category.apps.length}
        <p class="muted">Categoria vazia. Busque um app acima e use Adicionar, ou mova um de outra categoria.</p>
      {/if}
    </section>
  {:else}
    {#if list}
      <p class="muted">Nada com esse filtro. <button onclick={() => (filter = 'all')}>Mostrar todos</button></p>
    {/if}
  {/each}
  {#if picked.length}
    <div class="selection" role="region" aria-label="Ações nos selecionados">
      <strong aria-live="polite">{picked.length} {picked.length === 1 ? 'selecionado' : 'selecionados'}</strong>
      {#if toInstall.length}
        <button class="primary small" onclick={() => run('install', toInstall.map(key))} disabled={job.running}>
          <Icon name="download" />Instalar ({toInstall.length})
        </button>
      {/if}
      {#if toUpdate.length}
        <button class="small" onclick={() => run('update', toUpdate.map(key))} disabled={job.running}>
          <Icon name="update" />Atualizar ({toUpdate.length})
        </button>
      {/if}
      {#if toRemove.length}
        <button class="small" onclick={() => uninstall(toRemove)} disabled={job.running}>
          <Icon name="trash" />Desinstalar ({toRemove.length})
        </button>
      {/if}
      {#if toInstall.length || toUpdate.length}{@render asAdmin()}{/if}
      <button class="small quiet" onclick={() => (selected = inView.map(key))}>Todos</button>
      <button class="small quiet" onclick={() => (selected = [])}>Limpar</button>
    </div>
  {/if}
{/if}

<UninstallDialogs
  bind:this={uninstaller}
  onuninstall={(items, full) => run(full ? 'purge' : 'uninstall', items)}
  onclean={(ids) => run('clean', ids)}
/>

<AddDialog bind:this={dialog} categories={names} onadded={load} />

<input type="file" accept=".json" bind:this={picker} onchange={pickFile} hidden />

<dialog bind:this={importer} aria-labelledby="import-title">
  <h3 id="import-title">Importar {incoming.file}</h3>
  <p>O arquivo tem {incoming.total} apps, {incoming.added} que não estão na sua lista. Nada é instalado agora.</p>
  {#if incoming.removed}
    <p>Substituir tira da lista {incoming.removed} que o arquivo não tem.</p>
  {/if}
  <menu>
    <button type="button" onclick={() => importer.close()}>Cancelar</button>
    <button type="button" onclick={() => importList(true)}>Substituir a minha</button>
    <button type="button" class="primary" onclick={() => importList(false)} disabled={!incoming.added}>Somar à minha</button>
  </menu>
</dialog>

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
  .toolbar {
    margin-bottom: 10px;
  }
  .spacer {
    flex: 1;
  }
  .check {
    display: flex;
    align-items: center;
    gap: 6px;
  }
  /* Search results keep their own columns. */
  ul.items:not(.apps) li {
    grid-template-columns: 16px 32px minmax(0, 1fr) auto minmax(200px, auto);
  }
  ul.apps.list :global(li) {
    grid-template-areas: 'pick art name version actions';
    grid-template-columns: 16px 32px minmax(0, 1fr) auto minmax(210px, auto);
  }
  ul.apps.grid {
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(240px, 1fr));
    gap: 10px;
    background: none;
    border: 0;
  }
  ul.apps.grid :global(li) {
    grid-template-areas:
      'art name pick'
      'art version pick'
      'actions actions actions';
    grid-template-columns: auto minmax(0, 1fr) auto;
    grid-template-rows: auto 1fr auto;
    align-items: start;
    gap: 2px 10px;
    padding: 10px 12px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
  }
  ul.apps.grid :global(li.picked) {
    border-color: var(--accent);
    background: var(--surface-2);
  }
  ul.apps.grid :global(.actions) {
    justify-content: flex-end;
    gap: 6px;
  }
  ul.apps.grid :global(.badge) {
    margin-right: auto;
  }
  .selection {
    position: sticky;
    bottom: 12px;
    z-index: 2;
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 8px;
    margin-top: 12px;
    padding: 10px 14px;
    background: var(--surface-2);
    border: 1px solid var(--accent);
    border-radius: var(--radius);
    box-shadow: 0 10px 30px rgb(0 0 0 / 0.35);
  }
  .selection strong {
    margin-right: auto;
  }
  @media (prefers-reduced-motion: no-preference) {
    .selection {
      animation: rise 200ms ease-out;
    }
  }
  @keyframes rise {
    from {
      opacity: 0;
      transform: translateY(16px);
    }
  }
</style>
