<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { isStoreId } from './types'

  let { categories, onadded }: { categories: string[]; onadded: () => void } = $props()

  let dialog: HTMLDialogElement
  let command = $state('')
  let fromCommand = $state(true)
  let chosen = $state<{ manager: string; id: string } | null>(null)
  let category = $state('')
  let name = $state('')
  let error = $state('')

  /** Without a package the dialog starts by asking for the command. */
  export function open(found?: { manager: string; id: string; name: string }) {
    command = ''
    error = ''
    fromCommand = !found
    chosen = found ?? null
    name = found && isStoreId(found.id) ? found.name : ''
    category ||= categories[0] ?? ''
    dialog.showModal()
  }

  async function submit(event: SubmitEvent) {
    event.preventDefault()
    error = ''
    try {
      if (!chosen) {
        chosen = await invoke('parse_command', { text: command })
        return
      }
      await invoke('add_app', { category, manager: chosen.manager, id: chosen.id, name: name || null })
      dialog.close()
      onadded()
    } catch (e) {
      error = String(e)
    }
  }
</script>

<dialog bind:this={dialog} aria-labelledby="add-title">
  <form onsubmit={submit}>
    <h3 id="add-title">Adicionar à lista</h3>
    {#if !chosen}
      <label>
        Comando de instalação
        <textarea rows="3" bind:value={command} placeholder="winget install --id Obsidian.Obsidian" required></textarea>
      </label>
      <p>Aceita winget, choco, npm install -g e uv tool install. O comando não é executado.</p>
    {:else}
      <p><strong>{chosen.manager}</strong> · {chosen.id}</p>
      <label>
        Categoria
        <select bind:value={category}>
          {#each categories as option}<option>{option}</option>{/each}
        </select>
      </label>
      <label>
        Nome exibido (opcional)
        <input bind:value={name} />
      </label>
      <p>Grava no apps.json, que vai para o repositório público.</p>
    {/if}
    {#if error}<p class="error" role="alert">{error}</p>{/if}
    <menu>
      {#if fromCommand && chosen}<button type="button" onclick={() => (chosen = null)}>Voltar</button>{/if}
      <button type="button" onclick={() => dialog.close()}>Cancelar</button>
      <button class="primary">{chosen ? 'Adicionar' : 'Ler comando'}</button>
    </menu>
  </form>
</dialog>

<style>
  dialog {
    width: min(520px, 90vw);
    color: var(--text);
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
    padding: 20px;
  }
  dialog::backdrop {
    background: rgb(0 0 0 / 0.6);
  }
  h3 {
    margin: 0 0 12px;
  }
  label {
    display: grid;
    gap: 4px;
    margin-bottom: 12px;
  }
  textarea {
    resize: vertical;
  }
  p {
    color: var(--muted);
  }
  menu {
    display: flex;
    justify-content: flex-end;
    gap: 8px;
    margin: 0;
    padding: 0;
  }
</style>
