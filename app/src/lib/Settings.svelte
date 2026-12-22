<script lang="ts">
  import { animate, applySettings, settings, textSizes } from './appearance.svelte'
  import Segmented from './Segmented.svelte'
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
