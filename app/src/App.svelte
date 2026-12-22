<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { listen } from '@tauri-apps/api/event'

  type App = {
    id: string
    name: string
    manager: string
    installed: boolean | null
    version: string | null
    latest: string | null
    update: boolean
  }
  type AppList = { module: boolean; categories: { name: string; apps: App[] }[] }

  const tabs = ['Aplicativos', 'Otimização', 'Programação']
  let tab = $state(tabs[0])
  let list = $state<AppList | null>(null)
  let loading = $state(false)
  let error = $state('')
  let log = $state<string[]>([])
  let probing = $state(false)

  const apps = $derived(list?.categories.flatMap((c) => c.apps) ?? [])
  const installed = $derived(apps.filter((a) => a.installed).length)
  const updates = $derived(apps.filter((a) => a.update).length)

  listen<string>('engine', (event) => log.push(event.payload))

  async function refresh() {
    loading = true
    error = ''
    try {
      list = await invoke<AppList>('list_apps')
    } catch (e) {
      error = String(e)
    }
    loading = false
  }

  async function probe(admin: boolean) {
    probing = true
    error = ''
    log = []
    try {
      await invoke('probe', { admin })
    } catch (e) {
      error = String(e)
    }
    probing = false
  }

  function status(app: App) {
    if (app.installed === null) return 'Desconhecido'
    if (app.update) return 'Atualização'
    return app.installed ? 'Instalado' : 'Não instalado'
  }

  refresh()
</script>

<nav aria-label="Seções">
  <h1>PC-Config</h1>
  {#each tabs as name}
    <button class={{ active: tab === name }} aria-current={tab === name} onclick={() => (tab = name)}>{name}</button>
  {/each}
</nav>

<main>
  <header>
    <h2>{tab}</h2>
    {#if tab === 'Aplicativos'}
      <p>{installed} de {apps.length} instalados · {updates} com atualização</p>
      <button onclick={refresh} disabled={loading}>{loading ? 'Lendo…' : 'Recarregar'}</button>
      <button onclick={() => probe(true)} disabled={probing}>Testar elevação</button>
    {/if}
  </header>

  {#if error}<p class="error" role="alert">{error}</p>{/if}

  {#if tab !== 'Aplicativos'}
    <p class="muted">Ainda não implementado.</p>
  {:else}
    {#if log.length}<pre aria-live="polite">{log.join('\n')}</pre>{/if}
    {#if list && !list.module}
      <p class="error">Módulo Microsoft.WinGet.Client ausente: o estado dos apps do winget não é lido.</p>
    {/if}
    {#each list?.categories ?? [] as category}
      {#if category.apps.length}
        <section>
          <h3>{category.name}</h3>
          <ul>
            {#each category.apps as app}
              <li>
                <span class="initial" aria-hidden="true">{app.name[0]}</span>
                <span class="name">{app.name}<small>{app.manager} · {app.id}</small></span>
                <span class="version">{app.version ?? ''}{app.latest ? ` → ${app.latest}` : ''}</span>
                <span class={['badge', { ok: app.installed && !app.update, warn: app.update }]}>{status(app)}</span>
              </li>
            {/each}
          </ul>
        </section>
      {/if}
    {/each}
  {/if}
</main>

<style>
  :global(#app) {
    display: grid;
    grid-template-columns: 200px 1fr;
    height: 100vh;
  }
  nav {
    display: flex;
    flex-direction: column;
    gap: 4px;
    padding: 16px 12px;
    background: var(--surface);
    border-right: 1px solid var(--border);
  }
  h1 {
    font-size: 15px;
    margin: 0 0 16px 10px;
  }
  nav button {
    text-align: left;
    background: none;
    border-color: transparent;
    color: var(--muted);
  }
  nav button.active {
    background: var(--surface-2);
    color: var(--text);
  }
  main {
    overflow-y: auto;
    padding: 0 24px 24px;
  }
  header {
    position: sticky;
    top: 0;
    display: flex;
    align-items: center;
    gap: 12px;
    padding: 16px 0;
    background: var(--bg);
  }
  h2 {
    margin: 0;
    font-size: 20px;
  }
  header p {
    margin: 0 auto 0 0;
    color: var(--muted);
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
    grid-template-columns: 32px 1fr auto 110px;
    align-items: center;
    gap: 12px;
    padding: 8px 12px;
  }
  li + li {
    border-top: 1px solid var(--border);
  }
  .initial {
    display: grid;
    place-items: center;
    width: 32px;
    height: 32px;
    border-radius: 8px;
    background: var(--surface-2);
    color: var(--accent);
    font-weight: 600;
  }
  .name small {
    display: block;
    color: var(--muted);
  }
  .version,
  .muted {
    color: var(--muted);
  }
  .badge {
    justify-self: end;
    font-size: 12px;
    color: var(--muted);
  }
  .badge.ok {
    color: var(--ok);
  }
  .badge.warn {
    color: var(--warn);
  }
  .error {
    color: var(--warn);
  }
  pre {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
    padding: 12px;
    white-space: pre-wrap;
  }
</style>
