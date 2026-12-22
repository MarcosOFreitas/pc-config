<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { key, type AppList, type ListedApp, type TerminalState } from './types'

  let { busy, finished }: { busy: boolean; finished: number } = $props()

  let info = $state<TerminalState | null>(null)
  let terminals = $state<ListedApp[]>([])
  let error = $state('')
  let message = $state('')
  let saving = $state(false)

  // Form values, filled from the machine on load.
  let prefs = $state<TerminalState['prefs'] | null>(null)
  let font = $state('')
  let profile = $state('')
  let defaultTerminal = $state<TerminalState['defaultTerminal']>('auto')
  let newFont = $state('CascadiaCode')

  async function load() {
    error = ''
    try {
      info = await invoke<TerminalState>('terminal_state')
      // A font installed just now must not throw away what is being edited.
      prefs ??= info.prefs
      font ||= info.wt?.font ?? ''
      profile ||= info.wt?.profile ?? ''
      defaultTerminal = info.defaultTerminal
    } catch (e) {
      error = String(e)
    }
    try {
      const list = await invoke<AppList>('list_apps')
      terminals = list.categories.find((c) => c.name === 'Terminal')?.apps.filter((a) => a.optional) ?? []
    } catch (e) {
      error = String(e)
    }
  }

  // Runs on mount and again when a queue ends.
  $effect(() => {
    void finished
    load()
  })

  async function save(event: SubmitEvent) {
    event.preventDefault()
    error = ''
    message = ''
    saving = true
    try {
      await invoke('terminal_save', { settings: { prefs, font, profile, defaultTerminal } })
      message = 'Salvo. Abra um terminal novo para valer.'
      await load()
    } catch (e) {
      error = String(e)
    }
    saving = false
  }

  async function link() {
    error = ''
    try {
      await invoke('terminal_link')
      await load()
    } catch (e) {
      error = String(e)
    }
  }

  async function run(action: 'font' | 'install', items: string[]) {
    error = ''
    try {
      await invoke('start_job', { action, items, admin: false })
    } catch (e) {
      error = String(e)
    }
  }
</script>

{#if error}<p class="error" role="alert">{error}</p>{/if}

{#if !info || !prefs}
  <p class="muted">Lendo…</p>
{:else}
  {#if !info.pwsh}
    <p class="error">PowerShell 7 não está instalado: instale pela aba Aplicativos. As preferências abaixo valem só nele.</p>
  {/if}
  {#if !info.linked}
    <p class="error">
      O perfil do PowerShell 7 não carrega o profile.ps1 deste repo: as preferências não valem.
      <button onclick={link}>Ligar (o perfil atual vira .bak)</button>
    </p>
  {/if}

  <form onsubmit={save}>
    <section class="card">
      <h3>Prompt</h3>
      <label>
        Tema do Oh My Posh
        <input bind:value={prefs.theme} list="themes" placeholder="padrão: amro (do repo)" />
      </label>
      <datalist id="themes">
        {#each ['atomic', 'jandedobbeleer', 'paradox', 'powerlevel10k_rainbow', 'catppuccin_mocha'] as theme}
          <option value={theme}></option>
        {/each}
      </datalist>
      <small class="muted">Nome de tema do Oh My Posh (pode baixar na primeira vez) ou caminho de um .omp.json.</small>
    </section>

    <section class="card">
      <h3>Histórico e autocomplete</h3>
      <label>
        Sugestões do histórico
        <select bind:value={prefs.prediction}>
          <option value="list">Em lista</option>
          <option value="inline">Na própria linha</option>
          <option value="off">Desligadas</option>
        </select>
      </label>
      <label>
        Tab
        <select bind:value={prefs.tab}>
          <option value="MenuComplete">Menu de opções</option>
          <option value="Complete">Completa o que for comum</option>
          <option value="TabCompleteNext">Percorre as opções</option>
        </select>
      </label>
      <label>
        Comandos guardados
        <input type="number" min="100" max="100000" bind:value={prefs.historySize} />
      </label>
      <label class="check"><input type="checkbox" bind:checked={prefs.historySearch} /> Setas buscam pelo que já foi digitado</label>
      <label class="check"><input type="checkbox" bind:checked={prefs.noDuplicates} /> Sem repetidos no histórico</label>
    </section>

    <section class="card">
      <h3>Aliases</h3>
      <small class="muted">O comando é código PowerShell seu e roda como está escrito. Os aliases do perfil continuam valendo.</small>
      {#each prefs.aliases as alias, i}
        <div class="row">
          <input class="alias" bind:value={alias.name} aria-label="Nome do alias" placeholder="nome" required />
          <input class="command" bind:value={alias.command} aria-label="Comando do alias" placeholder="git log --oneline" required />
          <button type="button" onclick={() => prefs?.aliases.splice(i, 1)}>Remover</button>
        </div>
        <code>function {alias.name || 'nome'} {'{'} {alias.command} @args {'}'}</code>
      {/each}
      <div><button type="button" onclick={() => prefs?.aliases.push({ name: '', command: '' })}>Adicionar alias</button></div>
    </section>

    <section class="card">
      <h3>Windows Terminal</h3>
      {#if info.wt}
        <label>
          Fonte
          <select bind:value={font}>
            {#if font && !info.installedFonts.includes(font)}<option value={font}>{font}</option>{/if}
            {#if !font}<option value="">padrão do Windows Terminal</option>{/if}
            {#each info.installedFonts as name}<option value={name}>{name}</option>{/each}
          </select>
        </label>
        <label>
          Shell que abre
          <select bind:value={profile}>
            {#each info.wt.profiles as item}<option value={item.guid}>{item.name}</option>{/each}
          </select>
        </label>
      {:else}
        <p class="muted">Windows Terminal ausente, nunca aberto ou com um settings.json que não consigo ler (comentários).</p>
      {/if}
      <label>
        Terminal padrão do Windows
        <select bind:value={defaultTerminal}>
          <option value="wt">Windows Terminal</option>
          <option value="auto">O Windows decide</option>
          <option value="conhost">Console clássico</option>
          {#if defaultTerminal === 'outro'}<option value="outro">Outro (não alterar)</option>{/if}
        </select>
      </label>
    </section>

    <div class="row save">
      <button class="primary" disabled={saving}>{saving ? 'Salvando…' : 'Salvar'}</button>
      {#if message}<span role="status">{message}</span>{/if}
    </div>
  </form>

  <section class="card">
    <h3>Instalar Nerd Font</h3>
    <div class="row">
      <select bind:value={newFont} aria-label="Fonte a instalar">
        {#each info.fonts as name}<option value={name}>{name}</option>{/each}
      </select>
      <button onclick={() => run('font', [newFont])} disabled={busy}>Instalar fonte</button>
    </div>
  </section>

  <section>
    <h3>Outros terminais</h3>
    <ul class="items">
      {#each terminals as app (key(app))}
        <li>
          <span class="name">{app.name}<small>{app.manager} · {app.id}</small></span>
          <span class="actions">
            {#if app.installed}
              <span class="badge ok">Instalado</span>
            {:else}
              <button onclick={() => run('install', [key(app)])} disabled={busy}>Instalar</button>
            {/if}
          </span>
        </li>
      {/each}
    </ul>
  </section>
{/if}

<style>
  form {
    display: grid;
    gap: 0;
  }
  .card {
    display: grid;
    gap: 8px;
    margin-top: 12px;
    padding: 0 12px 12px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
  }
  h3 {
    margin-bottom: 0;
  }
  label {
    display: grid;
    grid-template-columns: 220px minmax(0, 360px);
    align-items: center;
    gap: 8px;
  }
  label.check {
    display: flex;
  }
  .alias {
    width: 140px;
  }
  .command {
    flex: 1;
  }
  code {
    color: var(--muted);
    overflow-wrap: anywhere;
  }
  .save {
    margin-top: 12px;
  }
  ul.items li {
    grid-template-columns: minmax(0, 1fr) auto;
  }
</style>
