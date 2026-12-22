<script lang="ts">
  import { applySettings, settings, textSizes } from './appearance.svelte'
</script>

<header>
  <div class="row"><h2>Ajustes</h2></div>
</header>

<section class="card" onchange={applySettings}>
  <h3>Aparência</h3>
  <label>
    Tema
    <select bind:value={settings.theme}>
      <option value="system">O do Windows</option>
      <option value="light">Claro</option>
      <option value="dark">Escuro</option>
    </select>
  </label>
  <label>
    Tamanho do texto
    <select bind:value={settings.textSize}>
      {#each textSizes as [size, name]}<option value={size}>{name}</option>{/each}
    </select>
  </label>
  <label class="check"><input type="checkbox" bind:checked={settings.grayLogos} /> Logos dos aplicativos em cinza</label>
</section>
