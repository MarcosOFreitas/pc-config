<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { onMount } from 'svelte'
  import Icon from './Icon.svelte'
  import type { PersonalizeState } from './types'

  let machine = $state<PersonalizeState | null>(null)
  let loading = $state(false)
  let saving = $state(false)
  let error = $state('')
  let status = $state('')
  // A choice that the shell only reads when it starts.
  let pending = $state(false)

  const groups = $derived([...new Set(machine?.settings.map((s) => s.group) ?? [])])

  async function load() {
    loading = true
    try {
      machine = await invoke<PersonalizeState>('personalize_state')
    } catch (e) {
      error = String(e)
    }
    loading = false
  }

  async function save(id: string, value: number, title: string, restart = false) {
    saving = true
    error = ''
    status = ''
    try {
      await invoke('personalize_set', { id, value })
      status = `${title}: salvo.`
      pending ||= restart
    } catch (e) {
      error = String(e)
      // Show what the machine really has.
      await load()
    }
    saving = false
  }

  async function restartExplorer() {
    saving = true
    error = ''
    try {
      await invoke('restart_explorer')
      pending = false
      status = 'Explorer reiniciado.'
    } catch (e) {
      error = String(e)
    }
    saving = false
  }

  onMount(() => void load())
</script>

<header>
  <div class="row">
    <h2>Personalização</h2>
    <p>Cada escolha vale na hora em que é feita.</p>
    <button class={{ primary: pending }} onclick={restartExplorer} disabled={saving}>
      <Icon name="refresh" />Reiniciar o Explorer
    </button>
    <button onclick={load} disabled={loading}>{loading ? 'Lendo…' : 'Recarregar'}</button>
  </div>
  <div class="muted" aria-live="polite">
    {pending ? 'Reinicie o Explorer para ver a mudança: as janelas de pastas abertas fecham.' : status}
  </div>
</header>

{#if error}<p class="error" role="alert">{error}</p>{/if}
{#if !machine && loading}<p class="muted">Lendo…</p>{/if}

{#if machine}
  {#if machine.dock}
    <p class="muted">
      O mod <strong>mac-island-dock</strong> está ativo e substitui a barra de tarefas: opções da barra podem não aparecer, e ele não
      combina com o mod de ícones.
    </p>
  {/if}
  {#each groups as group (group)}
    <section class="card">
      <h3>{group}</h3>
      {#if machine.settings.some((s) => s.group === group && s.missingMod)}
        <p class="muted">
          O Windows 11 não deixa esconder estes pelo registro. Instale no Windhawk o mod
          <strong>Taskbar tray system icon tweaks</strong> e use Recarregar.
        </p>
      {/if}
      {#each machine.settings.filter((s) => s.group === group) as setting (setting.id)}
        <label>
          {setting.title}
          <select
            bind:value={setting.value}
            disabled={saving || !!setting.missingMod}
            onchange={() => save(setting.id, setting.value, setting.title, setting.restart)}
          >
            {#each setting.options as option}<option value={option.value}>{option.label}</option>{/each}
          </select>
        </label>
      {/each}
    </section>
  {/each}

  {#if machine.tray.length}
    <section class="card">
      <h3>Apps ao lado do relógio</h3>
      <p class="muted">Desmarcado, o ícone fica guardado na setinha da barra.</p>
      {#each machine.tray as app (app.name)}
        <label class="check">
          <input
            type="checkbox"
            checked={app.shown === 1}
            disabled={saving}
            onchange={(e) => {
              app.shown = e.currentTarget.checked ? 1 : 0
              save(`tray:${app.name}`, app.shown, app.name, true)
            }}
          />
          {app.name}
        </label>
      {/each}
    </section>
  {/if}
{/if}
