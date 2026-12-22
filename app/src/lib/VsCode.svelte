<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { onMount } from 'svelte'
  import Icon from './Icon.svelte'
  import Segmented from './Segmented.svelte'
  import type { Extension, VsCodeFile, VsCodeState } from './types'

  let { busy, finished }: { busy: boolean; finished: number } = $props()

  // Three separate jobs: stacked, the last one was five screens down.
  let view = $state<'repo' | 'search' | 'config'>('repo')
  let info = $state<VsCodeState | null>(null)
  // null until asked: apply and export only appear after the differences were shown.
  let files = $state<VsCodeFile[] | null>(null)
  let error = $state('')
  let message = $state('')
  let working = $state(false)

  const missing = $derived(info?.extensions.filter((e) => !e.installed).map((e) => e.id) ?? [])
  const different = $derived(files?.some((f) => f.state !== 'igual') ?? false)
  const exportable = $derived(files?.some((f) => f.state === 'diferente') ?? false)

  let query = $state('')
  let searched = $state('')
  let gallery = $state<Extension[] | null>(null)
  let galleryError = $state('')
  const installed = $derived(
    new Set([...(info?.extensions.filter((e) => e.installed).map((e) => e.id) ?? []), ...(info?.extra ?? [])].map((id) => id.toLowerCase())),
  )
  const count = new Intl.NumberFormat('pt-BR', { notation: 'compact', maximumFractionDigits: 1 })

  async function browse() {
    const text = query.trim()
    searched = text
    gallery = null
    galleryError = ''
    try {
      const answer = await invoke<{ results: Extension[] }>('vscode_gallery', { query: text })
      if (searched === text) gallery = answer.results
    } catch (e) {
      if (searched === text) galleryError = String(e)
    }
  }

  onMount(() => void browse())

  async function load() {
    try {
      info = await invoke<VsCodeState>('vscode_state')
    } catch (e) {
      error = String(e)
    }
  }

  $effect(() => {
    void finished
    load()
  })

  async function compare() {
    error = ''
    working = true
    try {
      files = (await invoke<{ files: VsCodeFile[] }>('vscode_diff')).files
    } catch (e) {
      error = String(e)
    }
    working = false
  }

  async function copy(command: 'vscode_apply' | 'vscode_export', done: string) {
    error = ''
    message = ''
    working = true
    try {
      await invoke(command)
      message = done
      await compare()
    } catch (e) {
      error = String(e)
    }
    working = false
  }

  async function run(action: 'extensions' | 'extensions-remove', items: string[]) {
    error = ''
    try {
      await invoke('start_job', { action, items, admin: false })
    } catch (e) {
      error = String(e)
    }
  }
  const install = (items: string[]) => run('extensions', items)
</script>

<!-- No confirmation: installing again brings it back. -->
{#snippet remove(id: string)}
  <button
    class="small quiet remove"
    onclick={() => run('extensions-remove', [id])}
    disabled={busy}
    title="Desinstalar"
    aria-label={`Desinstalar ${id}`}
  >
    <Icon name="trash" />
  </button>
{/snippet}

<Segmented
  name="vscode-view"
  label="Seção"
  value={view}
  options={[
    { value: 'repo', label: 'Do repositório' },
    { value: 'search', label: 'Buscar extensões' },
    { value: 'config', label: 'Configurações' },
  ]}
  onchange={(next) => (view = next)}
/>

{#if error}<p class="error" role="alert">{error}</p>{/if}

{#if !info}
  <p class="muted">Lendo…</p>
{:else if !info.code}
  <p class="error">VS Code não encontrado: instale pela aba Aplicativos.</p>
{:else}
  <section hidden={view !== 'repo'}>
    <div class="row">
      <h3>Extensões do repositório</h3>
      <button onclick={() => install(missing)} disabled={busy || !missing.length}>Instalar as que faltam ({missing.length})</button>
    </div>
    <ul class="items">
      {#each info.extensions as extension (extension.id)}
        <li>
          <span class="name">{extension.id}</span>
          <span class="actions">
            {#if extension.installed}
              <span class="sr-only">Instalada</span>
              {@render remove(extension.id)}
            {:else}
              <button class="small" onclick={() => install([extension.id])} disabled={busy}>Instalar</button>
            {/if}
          </span>
        </li>
      {/each}
    </ul>
    {#if info.extra.length}
      <details>
        <summary>Instaladas fora da lista ({info.extra.length})</summary>
        <ul class="items">
          {#each info.extra as id (id)}
            <li>
              <span class="name">{id}</span>
              <span class="actions">{@render remove(id)}</span>
            </li>
          {/each}
        </ul>
      </details>
    {/if}
  </section>

  <section hidden={view !== 'config'}>
    <div class="row">
      <h3>settings.json e keybindings.json</h3>
      <button onclick={compare} disabled={working}>Ver diferenças</button>
    </div>
    {#if message}<p role="status">{message}</p>{/if}
    {#each files ?? [] as file (file.name)}
      <p>
        {file.name}:
        {file.state === 'igual' ? 'igual ao repositório' : file.state === 'ausente' ? 'não existe neste PC' : 'diferente (+ é o deste PC)'}
      </p>
      {#if file.warnings.length}
        <p class="error">O repositório é público. Confira estas linhas antes de exportar:</p>
        <pre class="error">{file.warnings.join('\n')}</pre>
      {/if}
      {#if file.diff && file.state === 'diferente'}<pre>{file.diff}</pre>{/if}
    {/each}
    {#if different}
      <div class="row">
        <button onclick={() => copy('vscode_apply', 'Aplicado. O anterior virou .bak. Reabra o VS Code.')} disabled={working}>
          Aplicar o do repositório neste PC (faz .bak)
        </button>
        <button
          onclick={() => copy('vscode_export', 'Exportado para vscode/. Revise o diff antes do commit.')}
          disabled={working || !exportable}>Exportar o deste PC para o repositório</button
        >
      </div>
    {/if}
  </section>
{/if}

<section hidden={view !== 'search'}>
  <h3>{searched ? `Resultado para "${searched}"` : 'Extensões mais baixadas'}</h3>
  <form
    class="row"
    role="search"
    onsubmit={(e) => {
      e.preventDefault()
      browse()
    }}
  >
    <input type="search" bind:value={query} aria-label="Buscar extensão" placeholder="Buscar extensão no Marketplace" />
    <button><Icon name="search" />Buscar</button>
  </form>
  <p class="muted">Vem do Marketplace do VS Code, com a descrição do autor (em geral em inglês). Extensão é código de terceiros: confira quem publica.</p>
  {#if galleryError}
    <p class="error" role="alert">{galleryError}</p>
  {:else if !gallery}
    <p class="muted">Buscando…</p>
  {:else if !gallery.length}
    <p class="muted">Nada encontrado.</p>
  {:else}
    <ul class="items">
      {#each gallery as extension (extension.id)}
        <li>
          <span class="name">
            {extension.name}
            <small>{extension.id} · {count.format(extension.installs)} instalações</small>
            <small>{extension.description}</small>
          </span>
          <span class="actions">
            {#if installed.has(extension.id.toLowerCase())}
              <span class="badge ok">Instalada</span>
              {@render remove(extension.id)}
            {:else}
              <button onclick={() => install([extension.id])} disabled={busy || !info?.code}><Icon name="download" />Instalar</button>
            {/if}
          </span>
        </li>
      {/each}
    </ul>
  {/if}
</section>

<style>
  .row h3 {
    margin-right: auto;
  }
  input[type='search'] {
    flex: 1;
  }
  ul.items li {
    grid-template-columns: minmax(0, 1fr) auto;
  }
  pre {
    max-height: 320px;
    overflow: auto;
    padding: 8px 12px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
    white-space: pre-wrap;
  }
</style>
