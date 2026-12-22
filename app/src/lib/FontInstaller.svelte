<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import Icon from './Icon.svelte'
  import Segmented from './Segmented.svelte'
  import type { Scheme } from './types'

  let {
    fonts,
    scheme,
    busy,
    oninstall,
  }: { fonts: string[]; scheme?: Scheme; busy: boolean; oninstall: (font: string) => void } = $props()

  let chosen = $state('')
  let ready = $state<string[]>([])
  let loading = $state(false)
  let error = $state('')

  const family = (font: string) => `preview-${font}`

  // The file is only fetched for a font that was asked to be seen.
  async function show(font: string) {
    chosen = font
    error = ''
    if (ready.includes(font)) return
    loading = true
    try {
      const { data } = await invoke<{ data: string }>('font_preview', { name: font })
      const bytes = Uint8Array.from(atob(data), (c) => c.charCodeAt(0))
      document.fonts.add(await new FontFace(family(font), bytes.buffer).load())
      ready.push(font)
    } catch (e) {
      if (chosen === font) error = String(e)
    }
    loading = false
  }
</script>

<section class="card">
  <h3>Instalar Nerd Font</h3>
  <div class="row">
    <Segmented
      name="nerd-font"
      label="Fonte a ver"
      value={chosen}
      options={fonts.map((font) => ({ value: font, label: font }))}
      onchange={show}
    />
    <button class="primary" onclick={() => oninstall(chosen)} disabled={busy || !chosen}>
      <Icon name="download" />Instalar {chosen}
    </button>
  </div>
  {#if error}
    <p class="error" role="alert">{error}</p>
  {:else if ready.includes(chosen)}
    <pre
      role="img"
      aria-label={`Amostra da fonte ${chosen}`}
      style:font-family={`'${family(chosen)}'`}
      style:background={scheme?.background}
      style:color={scheme?.foreground}><span style:color={scheme?.blue}>&#xf07b; ~/dev/projeto</span> <span style:color={scheme?.purple}>&#xe725; main</span>
ABCDEFGHIJKLM abcdefghijklm 0123456789
{`O0 l1I| {} [] () ; : ' "  != == >= <= => ->`}
<span style:color={scheme?.green}>&#xf121;  &#xf15b;  &#xf07c;  &#xe718;  &#xe73c;  &#xe7a8;  &#xf308;  &#xf1d3;  &#xe70f;</span></pre>
  {:else}
    <p class="muted" role="status">
      {loading ? 'Baixando a fonte para a prévia…' : 'Escolha uma fonte para ver como fica antes de instalar (baixa cerca de 3 MB).'}
    </p>
  {/if}
</section>

<style>
  pre {
    margin: 0;
    padding: 12px;
    border: 1px solid var(--border);
    border-radius: 8px;
    font-size: 13pt;
    line-height: 1.5;
    overflow: auto;
  }
  p {
    margin: 0;
  }
</style>
