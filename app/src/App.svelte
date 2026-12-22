<script lang="ts">
  import { applySettings, settings } from './lib/appearance.svelte'
  import Apps from './lib/Apps.svelte'
  import Icon, { type IconName } from './lib/Icon.svelte'
  import { nav } from './lib/nav.svelte'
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

  // A narrow window starts with icons only; the button overrides it and is remembered.
  const small = window.matchMedia('(max-width: 899px)')
  let narrow = $state(small.matches)
  small.addEventListener('change', () => (narrow = small.matches))
  const collapsed = $derived(settings.collapsed ?? narrow)
  $effect(() => {
    nav.categoriesHidden = collapsed || !settings.categoriesOpen
  })

  function toggleCategories() {
    settings.categoriesOpen = !settings.categoriesOpen
    applySettings()
  }

  function toggle() {
    settings.collapsed = !collapsed
    applySettings()
  }
</script>

<nav aria-label="Seções" class={{ collapsed }}>
  <div class="top">
    {#if !collapsed}<h1>PC-Config</h1>{/if}
    <button
      class="toggle"
      onclick={toggle}
      aria-expanded={!collapsed}
      aria-label={collapsed ? 'Expandir a barra lateral' : 'Recolher a barra lateral'}
      title={collapsed ? 'Expandir' : 'Recolher'}
    >
      <Icon name="panel" />
    </button>
  </div>
  {#each tabs as [name, icon]}
    {const side = $derived(name === 'Aplicativos' ? nav : name === 'Otimização' ? nav.tweaks : null)}
    {const categories = $derived(side && tab === name && !collapsed && side.categories.length > 0)}
    <div class={['entry', { last: name === 'Ajustes' }]}>
      <button
        class={['tab', { active: tab === name }]}
        aria-current={tab === name ? 'page' : undefined}
        aria-label={collapsed ? name : undefined}
        title={collapsed ? name : undefined}
        onclick={() => open(name)}
      >
        <Icon name={icon} />{#if !collapsed}{name}{/if}
      </button>
      {#if categories}
        <button
          class={['fold', { closed: !settings.categoriesOpen }]}
          onclick={toggleCategories}
          aria-expanded={settings.categoriesOpen}
          aria-label="Categorias"
          title={settings.categoriesOpen ? 'Recolher as categorias' : 'Mostrar as categorias'}
        >
          <Icon name="chevron" />
        </button>
      {/if}
    </div>
    {#if side && categories && settings.categoriesOpen}
      <ul aria-label="Categorias">
        <li><button aria-current={side.view === ''} onclick={() => side.pick('')}>Todas</button></li>
        {#each side.categories as category (category.name)}
          <li>
            <button aria-current={side.view === category.name} onclick={() => side.pick(category.name)}>
              <span>{category.name}</span><small>{category.count}</small>
            </button>
          </li>
        {/each}
        {#if side === nav}
          <li><button onclick={() => nav.add()}><Icon name="plus" />Nova categoria</button></li>
        {/if}
      </ul>
    {/if}
  {/each}
</nav>

<main>
  <div hidden={tab !== 'Aplicativos'}><Apps /></div>
  <div hidden={tab !== 'Otimização'}><Tweaks /></div>
  {#if opened.includes('Personalização')}<div hidden={tab !== 'Personalização'}><Personalization /></div>{/if}
  {#if opened.includes('Terminal')}<div hidden={tab !== 'Terminal'}><Programming section="Terminal" /></div>{/if}
  {#if opened.includes('VS Code')}<div hidden={tab !== 'VS Code'}><Programming section="VS Code" /></div>{/if}
  {#if tab === 'Ajustes'}<div><Settings /></div>{/if}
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
    width: 210px;
    min-height: 0;
    overflow: hidden auto;
    padding: 12px;
    background: var(--surface);
    border-right: 1px solid var(--border);
  }
  nav.collapsed {
    width: 60px;
    padding: 12px 8px;
  }
  @media (prefers-reduced-motion: no-preference) {
    nav {
      transition: width 180ms ease-out;
    }
  }
  .top {
    display: flex;
    align-items: center;
    justify-content: space-between;
    margin-bottom: 10px;
  }
  .collapsed .top {
    justify-content: center;
  }
  h1 {
    font-size: 1.07rem;
    margin: 0 0 0 10px;
    white-space: nowrap;
  }
  nav button {
    flex: none;
    justify-content: flex-start;
    gap: 10px;
    background: none;
    border-color: transparent;
    color: var(--muted);
    white-space: nowrap;
  }
  nav .toggle,
  nav.collapsed .tab {
    justify-content: center;
    padding: 8px;
  }
  nav button.active {
    background: var(--surface-2);
    color: var(--text);
  }
  .entry {
    display: flex;
    flex: none;
    gap: 2px;
  }
  .entry.last {
    margin-top: auto;
  }
  .entry .tab {
    flex: 1;
  }
  nav .fold {
    padding: 4px 8px;
  }
  .fold.closed :global(svg) {
    rotate: 180deg;
  }
  @media (prefers-reduced-motion: no-preference) {
    .fold :global(svg) {
      transition: rotate 180ms ease-out;
    }
  }
  ul {
    list-style: none;
    margin: 0 0 4px 18px;
    padding: 0 0 0 8px;
    border-left: 1px solid var(--border);
  }
  ul button {
    width: 100%;
    padding: 2px 10px;
    gap: 6px;
  }
  ul span {
    overflow: hidden;
    text-overflow: ellipsis;
  }
  ul small {
    margin-left: auto;
  }
  ul button[aria-current='true'] {
    background: var(--surface-2);
    color: var(--text);
    font-weight: 600;
  }
  main {
    /* Holds the hidden-text spans: without it they stretch the page itself. */
    position: relative;
    overflow-y: auto;
    padding: 0 24px 24px;
  }
  /* Long rows are hard to follow on a wide screen; tiles use all of it. */
  main > :global(div:not(:has(ul.grid))) {
    max-width: 1100px;
    margin-inline: auto;
  }
</style>
