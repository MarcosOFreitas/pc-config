<script lang="ts">
  import Apps from './lib/Apps.svelte'
  import Icon, { type IconName } from './lib/Icon.svelte'
  import Personalization from './lib/Personalization.svelte'
  import Programming from './lib/Programming.svelte'
  import Settings from './lib/Settings.svelte'
  import Tweaks from './lib/Tweaks.svelte'

  const tabs: [string, IconName][] = [
    ['Aplicativos', 'apps'],
    ['Otimização', 'gauge'],
    ['Personalização', 'brush'],
    ['Terminal', 'terminal'],
    ['VS Code', 'code'],
    ['Ajustes', 'settings'],
  ]
  let tab = $state(tabs[0][0])
  // Kept mounted once opened, so a search and the selection survive a tab change. The slower
  // tabs only read the machine when first opened.
  let opened = $state(['Aplicativos', 'Otimização'])

  function open(name: string) {
    tab = name
    if (!opened.includes(name)) opened.push(name)
  }
</script>

<nav aria-label="Seções">
  <h1>PC-Config</h1>
  {#each tabs as [name, icon]}
    <button class={{ active: tab === name, last: name === 'Ajustes' }} aria-current={tab === name} onclick={() => open(name)}>
      <Icon name={icon} />{name}
    </button>
  {/each}
</nav>

<main>
  <div hidden={tab !== 'Aplicativos'}><Apps /></div>
  <div hidden={tab !== 'Otimização'}><Tweaks /></div>
  {#if opened.includes('Personalização')}<div hidden={tab !== 'Personalização'}><Personalization /></div>{/if}
  {#if opened.includes('Terminal')}<div hidden={tab !== 'Terminal'}><Programming section="Terminal" /></div>{/if}
  {#if opened.includes('VS Code')}<div hidden={tab !== 'VS Code'}><Programming section="VS Code" /></div>{/if}
  {#if tab === 'Ajustes'}<Settings />{/if}
</main>

<style>
  :global(#app) {
    display: grid;
    grid-template-columns: max-content minmax(0, 1fr);
    height: 100vh;
  }
  nav {
    display: flex;
    flex-direction: column;
    gap: 4px;
    min-width: 200px;
    padding: 16px 12px;
    background: var(--surface);
    border-right: 1px solid var(--border);
  }
  h1 {
    font-size: 1.07rem;
    margin: 0 0 16px 10px;
  }
  nav button {
    justify-content: flex-start;
    gap: 10px;
    background: none;
    border-color: transparent;
    color: var(--muted);
  }
  nav button.active {
    background: var(--surface-2);
    color: var(--text);
  }
  nav button.last {
    margin-top: auto;
  }
  main {
    overflow-y: auto;
    padding: 0 24px 24px;
  }
</style>
