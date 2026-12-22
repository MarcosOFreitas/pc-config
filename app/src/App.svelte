<script lang="ts">
  import Apps from './lib/Apps.svelte'
  import Programming from './lib/Programming.svelte'
  import Tweaks from './lib/Tweaks.svelte'

  const tabs = ['Aplicativos', 'Otimização', 'Programação']
  let tab = $state(tabs[0])
  // Reads VS Code and the terminal only once the tab is opened.
  let programming = $state(false)

  function open(name: string) {
    tab = name
    if (name === 'Programação') programming = true
  }
</script>

<nav aria-label="Seções">
  <h1>PC-Config</h1>
  {#each tabs as name}
    <button class={{ active: tab === name }} aria-current={tab === name} onclick={() => open(name)}>{name}</button>
  {/each}
</nav>

<main>
  <!-- Kept mounted so a search and the selection survive a tab change. -->
  <div hidden={tab !== 'Aplicativos'}><Apps /></div>
  <div hidden={tab !== 'Otimização'}><Tweaks /></div>
  {#if programming}<div hidden={tab !== 'Programação'}><Programming /></div>{/if}
</main>

<style>
  :global(#app) {
    display: grid;
    grid-template-columns: 200px 1fr;
    height: 100vh;
  }
  nav {
    display: flex;
    flex-direction: column;
    gap: 4px;
    padding: 16px 12px;
    background: var(--surface);
    border-right: 1px solid var(--border);
  }
  h1 {
    font-size: 15px;
    margin: 0 0 16px 10px;
  }
  nav button {
    text-align: left;
    background: none;
    border-color: transparent;
    color: var(--muted);
  }
  nav button.active {
    background: var(--surface-2);
    color: var(--text);
  }
  main {
    overflow-y: auto;
    padding: 0 24px 24px;
  }
</style>
