<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { onMount } from 'svelte'
  import Icon from './Icon.svelte'
  import Segmented from './Segmented.svelte'
  import TrayIcons from './TrayIcons.svelte'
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
    <button onclick={load} disabled={loading} title="Recarregar">
      <Icon name="refresh" /><span class="wide-only">{loading ? 'Lendo…' : 'Recarregar'}</span>
    </button>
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
    {const settings = $derived(machine.settings.filter((s) => s.group === group))}
    <section class="card">
      <h3>{group}</h3>
      {#if settings.some((s) => s.missingMod)}
        <p class="muted">
          O Windows 11 não deixa esconder {settings.map((s) => s.title).join(', ')} pelo registro. Para isso, instale no Windhawk o mod
          <strong>Taskbar tray system icon tweaks</strong> e use Recarregar.
        </p>
      {/if}
      <!-- Controls that cannot be used are not drawn: the note above says what they are. -->
      {#each settings.filter((s) => !s.missingMod) as setting (setting.id)}
        <div class="field">
          <span>{setting.title}</span>
          {#if setting.options.length <= 3}
            <Segmented
              name={setting.id}
              label={setting.title}
              value={String(setting.value)}
              options={setting.options.map((o) => ({ value: String(o.value), label: o.label }))}
              disabled={saving}
              onchange={(value) => {
                setting.value = Number(value)
                save(setting.id, setting.value, setting.title, setting.restart)
              }}
            />
          {:else}
            <select
              aria-label={setting.title}
              bind:value={setting.value}
              disabled={saving}
              onchange={() => save(setting.id, setting.value, setting.title, setting.restart)}
            >
              {#each setting.options as option}<option value={option.value}>{option.label}</option>{/each}
            </select>
          {/if}
        </div>
      {/each}
    </section>
  {/each}

  {#if machine.tray.length}
    <TrayIcons
      tray={machine.tray}
      disabled={saving}
      onchange={(app, shown) => {
        app.shown = shown
        save(`tray:${app.name}`, shown, app.name, true)
      }}
    />
  {/if}
{/if}
