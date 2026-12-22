<script lang="ts">
  import AppIcon from './AppIcon.svelte'
  import Icon from './Icon.svelte'
  import { key, type ListedApp } from './types'

  // One app, drawn as a row or as a tile by the list around it.
  let {
    app,
    icon,
    others,
    picked,
    ontoggle,
    busy,
    editing,
    onrun,
    onuninstall,
    onmove,
    onremove,
  }: {
    app: ListedApp
    icon?: string
    others: string[]
    picked: boolean
    // Not bind:group: it only groups inputs of one component, and each row is its own.
    ontoggle: () => void
    /** A queue is running. */
    busy: boolean
    /** The list is being read: moving would act on stale rows. */
    editing: boolean
    onrun: (action: 'install' | 'update') => void
    onuninstall: () => void
    onmove: (to: string) => void
    onremove: () => void
  } = $props()

  const id = $derived(`app-${key(app).replace(/[^A-Za-z0-9]/g, '-')}`)
  const status = $derived(
    app.installed === null ? 'Desconhecido' : app.update ? 'Atualização' : app.installed ? 'Instalado' : 'Não instalado',
  )
  let menu: HTMLDivElement

  function choose(run: () => void) {
    menu.hidePopover()
    run()
  }
</script>

<li style:view-transition-name={id} class={{ picked }}>
  <span class="pick"><input type="checkbox" checked={picked} onchange={ontoggle} aria-label={`Selecionar ${app.name}`} /></span>
  <span class="art"><AppIcon name={app.name} src={icon} /></span>
  <span class="name" title={`${app.manager} · ${app.id}`}>
    {app.name}
    <!-- winget is the rule: only the others are worth saying. -->
    <small>{[app.manager === 'winget' ? '' : app.manager, app.optional ? 'opcional' : ''].filter(Boolean).join(' · ')}</small>
  </span>
  <span class="version muted">{app.version ?? ''}{app.latest ? ` → ${app.latest}` : ''}</span>
  <span class="actions">
    <!-- Installed is the rule: said to screen readers, drawn only when it is something else. -->
    <span class={['badge', { warn: app.update, 'sr-only': app.installed && !app.update }]}>{status}</span>
    {#if app.installed !== true || app.update}
      <button class="small" onclick={() => onrun(app.update ? 'update' : 'install')} disabled={busy}>
        {app.update ? 'Atualizar' : 'Instalar'}
      </button>
    {/if}
    {#if app.installed}
      <button
        class="small quiet remove"
        onclick={onuninstall}
        disabled={busy}
        title="Desinstalar"
        aria-label={`Desinstalar ${app.name}`}
      >
        <Icon name="trash" />
      </button>
    {/if}
    <button class="small quiet" popovertarget={id} style:anchor-name={`--${id}`} aria-label={`Mais opções de ${app.name}`}>
      <Icon name="more" />
    </button>
    <div bind:this={menu} {id} popover class="menu" style:position-anchor={`--${id}`}>
      {#if others.length}
        <label>
          Mover para
          <select
            value=""
            disabled={editing}
            onchange={(e) => {
              const to = e.currentTarget.value
              choose(() => onmove(to))
            }}
          >
            <option value="" disabled>escolher…</option>
            {#each others as name}<option>{name}</option>{/each}
          </select>
        </label>
      {/if}
      <button onclick={() => choose(onremove)} disabled={editing}><Icon name="close" />Tirar da lista</button>
    </div>
  </span>
</li>

<style>
  /* Three short dots: heavier than the other icons so they read. */
  [popovertarget] :global(svg) {
    stroke-width: 3;
  }
  li.picked {
    background: var(--surface-2);
  }
  .pick {
    grid-area: pick;
  }
  .art {
    grid-area: art;
  }
  .name {
    grid-area: name;
  }
  .version {
    grid-area: version;
  }
  .actions {
    grid-area: actions;
  }
  .menu {
    position: fixed;
    inset: auto;
    margin: 4px 0 0;
    top: anchor(bottom);
    right: anchor(right);
    position-try-fallbacks: flip-block;
    min-width: 220px;
    padding: 6px;
    color: var(--text);
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
    box-shadow: 0 10px 30px rgb(0 0 0 / 0.35);
  }
  .menu:popover-open {
    display: grid;
    gap: 2px;
  }
  .menu button {
    justify-content: flex-start;
    background: none;
    border-color: transparent;
  }
  .menu button:hover:enabled {
    background: var(--surface-2);
  }
  .menu label {
    display: flex;
    justify-content: space-between;
    align-items: center;
    gap: 10px;
    padding: 4px 14px;
  }
</style>
