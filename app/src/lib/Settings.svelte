<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { onMount } from 'svelte'
  import { animate, applySettings, settings, textSizes } from './appearance.svelte'
  import Segmented from './Segmented.svelte'

  let folder = $state('')
  let custom = $state(false)
  let error = $state('')

  async function readFolder() {
    const current = await invoke<{ folder: string; custom: boolean }>('get_folder')
    folder = current.folder
    custom = current.custom
  }

  // Every tab holds what it read from the old folder: start the window over.
  async function useFolder(path: string) {
    error = ''
    try {
      await invoke('set_folder', { path })
      location.reload()
    } catch (e) {
      error = String(e)
    }
  }

  onMount(readFolder)
</script>

<header>
  <div class="row"><h2>Ajustes</h2></div>
</header>

<section class="card" onchange={applySettings}>
  <h3>Aparência</h3>
  <div class="field">
    <span>Tema</span>
    <Segmented
      name="theme"
      label="Tema"
      value={settings.theme}
      options={[
        { value: 'system', label: 'O do Windows' },
        { value: 'light', label: 'Claro' },
        { value: 'dark', label: 'Escuro' },
      ]}
      onchange={(theme) =>
        animate(() => {
          settings.theme = theme
          applySettings()
        })}
    />
  </div>
  <label>
    Tamanho do texto
    <select bind:value={settings.textSize}>
      {#each textSizes as [size, name]}<option value={size}>{name}</option>{/each}
    </select>
  </label>
  <label class="check"><input type="checkbox" bind:checked={settings.grayLogos} /> Logos dos aplicativos em cinza</label>
</section>

<section class="card">
  <h3>Pasta dos scripts</h3>
  <p class="muted">De onde o app roda os scripts e lê a lista de aplicativos. Aponte para o seu clone do repositório se ele estiver em outro lugar.</p>
  <label>
    Pasta
    <input type="text" bind:value={folder} spellcheck="false" />
  </label>
  <div class="row">
    <button onclick={() => useFolder(folder)} disabled={!folder.trim()}>Usar esta pasta</button>
    {#if custom}<button onclick={() => useFolder('')}>Voltar à pasta padrão</button>{/if}
  </div>
  {#if error}<p class="error" role="alert">{error}</p>{/if}
</section>
