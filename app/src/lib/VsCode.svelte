<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import type { VsCodeFile, VsCodeState } from './types'

  let { busy, finished }: { busy: boolean; finished: number } = $props()

  let info = $state<VsCodeState | null>(null)
  // null until asked: apply and export only appear after the differences were shown.
  let files = $state<VsCodeFile[] | null>(null)
  let error = $state('')
  let message = $state('')
  let working = $state(false)

  const missing = $derived(info?.extensions.filter((e) => !e.installed).map((e) => e.id) ?? [])
  const different = $derived(files?.some((f) => f.state !== 'igual') ?? false)
  const exportable = $derived(files?.some((f) => f.state === 'diferente') ?? false)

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

  async function install(items: string[]) {
    error = ''
    try {
      await invoke('start_job', { action: 'extensions', items, admin: false })
    } catch (e) {
      error = String(e)
    }
  }
</script>

{#if error}<p class="error" role="alert">{error}</p>{/if}

{#if !info}
  <p class="muted">Lendo…</p>
{:else if !info.code}
  <p class="error">VS Code não encontrado: instale pela aba Aplicativos.</p>
{:else}
  <section>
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
              <span class="badge ok">Instalada</span>
            {:else}
              <button onclick={() => install([extension.id])} disabled={busy}>Instalar</button>
            {/if}
          </span>
        </li>
      {/each}
    </ul>
    {#if info.extra.length}
      <details>
        <summary>Instaladas fora da lista ({info.extra.length})</summary>
        <p class="muted">{info.extra.join(', ')}</p>
      </details>
    {/if}
  </section>

  <section>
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

<style>
  h3 {
    margin-right: auto;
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
