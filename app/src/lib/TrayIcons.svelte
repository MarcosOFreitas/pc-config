<script lang="ts">
  import AppIcon from './AppIcon.svelte'
  import Icon from './Icon.svelte'
  import type { PersonalizeState } from './types'

  type TrayApp = PersonalizeState['tray'][number]
  let { tray, disabled, onchange }: { tray: TrayApp[]; disabled: boolean; onchange: (app: TrayApp, shown: number) => void } = $props()

  const open = $derived(tray.filter((a) => a.running))
  const closed = $derived(tray.filter((a) => !a.running))
  const visible = $derived(open.filter((a) => a.shown))
  const tucked = $derived(open.length - visible.length)
</script>

{#snippet row(app: TrayApp)}
  <li>
    <AppIcon name={app.name} src={app.icon ?? undefined} />
    <label>
      <span>{app.name}<small>{app.shown ? 'Sempre à vista' : 'Guardado na setinha'}</small></span>
      <input
        type="checkbox"
        role="switch"
        checked={app.shown === 1}
        {disabled}
        onchange={(e) => onchange(app, e.currentTarget.checked ? 1 : 0)}
      />
    </label>
  </li>
{/snippet}

<section class="card">
  <h3>Ícones perto do relógio</h3>
  <p class="muted">
    Alguns programas deixam um ícone no canto da barra de tarefas. Ligue os que você quer ver sempre; os outros ficam guardados atrás da
    setinha.
  </p>
  <!-- A drawing of the corner of the taskbar, following the switches below. -->
  <div class="bar" role="img" aria-label={`À vista: ${visible.map((a) => a.name).join(', ') || 'nenhum programa'}. ${tucked} na setinha.`}>
    <span class="arrow" title={`${tucked} na setinha`}><Icon name="chevron" />{tucked}</span>
    {#each visible as app (app.name)}<AppIcon name={app.name} src={app.icon ?? undefined} />{/each}
    <span class="clock">14:32</span>
  </div>
  <ul class="items">
    {#each open as app (app.name)}{@render row(app)}{/each}
  </ul>
  {#if closed.length}
    <details>
      <summary>Programas fechados agora ({closed.length})</summary>
      <ul class="items">
        {#each closed as app (app.name)}{@render row(app)}{/each}
      </ul>
    </details>
  {/if}
</section>

<style>
  p {
    margin: 0;
  }
  .bar {
    justify-self: end;
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 10px;
    padding: 8px 14px;
    background: var(--surface-2);
    border: 1px solid var(--border);
    border-radius: var(--radius);
  }
  .bar :global(img),
  .bar :global(span[aria-hidden]) {
    width: 20px;
    height: 20px;
    font-size: 0.8rem;
  }
  .arrow {
    display: flex;
    align-items: center;
    gap: 2px;
    color: var(--muted);
  }
  .clock {
    font-variant-numeric: tabular-nums;
  }
  ul.items li {
    grid-template-columns: 32px minmax(0, 1fr);
  }
  li label {
    display: flex;
    justify-content: space-between;
    align-items: center;
    gap: 12px;
    cursor: pointer;
  }
  small {
    display: block;
    color: var(--muted);
  }
  details ul {
    margin-top: 8px;
  }
</style>
