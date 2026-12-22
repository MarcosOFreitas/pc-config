<script lang="ts">
  import { colorNames, parseAnsi } from './ansi'
  import type { Scheme, TerminalPrefs } from './types'

  let {
    scheme,
    font,
    size,
    prompt,
    prediction,
  }: { scheme: Scheme; font: string; size: number; prompt: string; prediction: TerminalPrefs['prediction'] } = $props()

  const palette = $derived(colorNames.map((name) => scheme[name]))
  const spans = $derived(parseAnsi(prompt || '> ', palette, scheme.background, scheme.foreground))
</script>

{#snippet ps1()}{#each spans as s}<span
      style:color={s.color}
      style:background={s.background}
      style:font-weight={s.bold ? 'bold' : null}
      style:font-style={s.italic ? 'italic' : null}
      style:text-decoration={s.underline ? 'underline' : null}>{s.text}</span
    >{/each}{/snippet}

<!-- A terminal is measured in points, like Windows Terminal. -->
<pre
  class="preview"
  role="img"
  aria-label={`Prévia do terminal: esquema ${scheme.name}, fonte ${font || 'padrão'}, tamanho ${size}`}
  style:background={scheme.background}
  style:color={scheme.foreground}
  style:font-family={`'${font.replaceAll("'", '')}', 'Cascadia Mono', Consolas, monospace`}
  style:font-size={`${size}pt`}>{@render ps1()}git status
On branch <span style:color={scheme.cyan}>main</span>
Changes to be committed:
        <span style:color={scheme.green}>new file:   app.ts</span>
Changes not staged for commit:
        <span style:color={scheme.red}>modified:   profile.ps1</span>
{@render ps1()}<span style:color={scheme.yellow}>ls</span>
<span style:color={scheme.blue}>app/  docs/  tools/</span>  README.md  <span style:color={scheme.purple}>logo.png</span>
{@render ps1()}<span style:color={scheme.yellow}>git</span> pu<span
    class="cursor"
    style:background={scheme.cursorColor ?? scheme.foreground}> </span>{#if prediction === 'inline'}<span style:color={scheme.brightBlack}
      >sh origin main</span
    >{/if}{#if prediction === 'list'}
<span style:color={scheme.brightBlack}>> git push origin main          [History]
  git pull --rebase             [History]</span>{/if}
</pre>

<style>
  .preview {
    margin: 0;
    padding: 12px;
    border: 1px solid var(--border);
    border-radius: 8px;
    line-height: 1.3;
    min-height: 15em;
    overflow: auto;
    white-space: pre;
  }
  .cursor {
    display: inline-block;
    width: 0.12em;
    overflow: hidden;
    vertical-align: bottom;
  }
</style>
