<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import FontInstaller from './FontInstaller.svelte'
  import TerminalPreview from './TerminalPreview.svelte'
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
  let scheme = $state('')
  let fontSize = $state(12)
  let prompt = $state('')
  let promptError = $state('')
  let drawing = $state(false)
  let otherTheme = $state('')
  let savedTheme = $state('')
  const themes = ['atomic', 'jandedobbeleer', 'paradox', 'powerlevel10k_rainbow', 'catppuccin_mocha']

  // What the form holds, and what was last read or saved: the bar shows when they differ.
  const current = $derived(JSON.stringify({ prefs, font, profile, defaultTerminal, scheme, fontSize }))
  let saved = $state('')
  const dirty = $derived(!!saved && current !== saved)

  function discard() {
    const was = JSON.parse(saved)
    ;({ prefs, font, profile, defaultTerminal, scheme, fontSize } = was)
    error = ''
    loadPrompt()
  }

  const shownScheme = $derived(
    info?.schemes.find((s) => s.name === scheme) ?? info?.schemes.find((s) => s.name === 'Campbell'),
  )

  // The saved theme stays in the list after trying others.
  const extraThemes = $derived([...new Set([savedTheme, prefs?.theme ?? ''])].filter((t) => t && !themes.includes(t)))

  async function loadPrompt() {
    promptError = ''
    drawing = true
    const theme = prefs?.theme ?? ''
    // oh-my-posh takes seconds: an answer for a theme no longer chosen is dropped.
    try {
      const answer = await invoke<{ ansi: string }>('terminal_prompt', { theme })
      if (theme !== prefs?.theme) return
      prompt = answer.ansi
    } catch (e) {
      if (theme !== prefs?.theme) return
      prompt = ''
      promptError = String(e)
    }
    drawing = false
  }

  function useOtherTheme() {
    if (!prefs || !otherTheme.trim()) return
    prefs.theme = otherTheme.trim()
    otherTheme = ''
    loadPrompt()
  }
  async function load() {
    error = ''
    // Reading again (a font was installed) must not hide edits that are still unsaved.
    const clean = !saved || current === saved
    try {
      info = await invoke<TerminalState>('terminal_state')
      savedTheme = info.prefs.theme
      // A font installed just now must not throw away what is being edited.
      if (!prefs) {
        prefs = info.prefs
        scheme = info.wt?.scheme || 'Campbell'
        fontSize = info.wt?.size ?? 12
        loadPrompt()
      }
      font ||= info.wt?.font ?? ''
      profile ||= info.wt?.profile ?? ''
      defaultTerminal = info.defaultTerminal
      if (clean) saved = current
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
      // "Campbell" is what Windows Terminal uses when nothing is written: do not write it then.
      const chosen = info?.wt && !info.wt.scheme && scheme === 'Campbell' ? '' : scheme
      await invoke('terminal_save', { settings: { prefs, font, profile, defaultTerminal, scheme: chosen, fontSize } })
      saved = current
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

  <form id="terminal-form" onsubmit={save}>
    <section class="card look">
      <h3>Aparência e prévia</h3>
      {#if shownScheme}
        <div class="preview">
          <TerminalPreview scheme={shownScheme} {font} size={fontSize || 12} {prompt} prediction={prefs.prediction} />
        </div>
      {/if}
      {#if drawing}<p class="muted" role="status">Desenhando o prompt…</p>{/if}
      {#if promptError}<p class="error">Prompt não desenhado: {promptError}</p>{/if}
      {#if info.wt}
        <div class="row" role="group" aria-label="Esquema de cores">
          {#each info.schemes as item (item.name)}
            <button type="button" aria-pressed={scheme === item.name} onclick={() => (scheme = item.name)}>
              <span class="swatch" aria-hidden="true" style:background={item.background}>
                {#each ['red', 'green', 'blue'] as color}<i style:background={item[color]}></i>{/each}
              </span>
              {item.name}
            </button>
          {/each}
        </div>
        <label>
          Fonte
          <select bind:value={font}>
            {#if font && !info.installedFonts.includes(font)}<option value={font}>{font}</option>{/if}
            {#if !font}<option value="">padrão do Windows Terminal</option>{/if}
            {#each info.installedFonts as name}<option value={name}>{name}</option>{/each}
          </select>
        </label>
        <label>
          Tamanho da fonte
          <input type="number" min="6" max="72" bind:value={fontSize} />
        </label>
      {/if}
      <!-- A select, not a datalist: a datalist only offers what matches the name already typed. -->
      <label>
        Tema do prompt (Oh My Posh)
        <select bind:value={prefs.theme} onchange={loadPrompt}>
          <option value="">padrão: amro (do repo)</option>
          {#each extraThemes as theme}<option value={theme}>{theme}</option>{/each}
          {#each themes as theme}<option value={theme}>{theme}</option>{/each}
        </select>
      </label>
      <label>
        Outro tema
        <input
          bind:value={otherTheme}
          onchange={useOtherTheme}
          onkeydown={(event) => {
            // Enter applies the name; it must not save the whole form.
            if (event.key === 'Enter') {
              event.preventDefault()
              useOtherTheme()
            }
          }}
          placeholder="nome ou caminho de um .omp.json"
        />
      </label>
      <small class="muted">Um tema novo do Oh My Posh pode ser baixado na primeira vez.</small>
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
  </form>

  <FontInstaller fonts={info.fonts} scheme={shownScheme} {busy} oninstall={(name) => run('font', [name])} />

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

  {#if dirty || message || saving}
    <div class="savebar" role="region" aria-label="Salvar preferências do terminal">
      <span role="status">{dirty ? 'Alterações não salvas' : message}</span>
      {#if dirty && error}<span class="error">{error}</span>{/if}
      {#if dirty}
        <button class="quiet" type="button" onclick={discard} disabled={saving}>Descartar</button>
        <button class="primary" form="terminal-form" disabled={saving}>{saving ? 'Salvando…' : 'Salvar'}</button>
      {/if}
    </div>
  {/if}
{/if}

<style>
  form {
    display: grid;
    gap: 0;
  }
  .swatch {
    display: flex;
    gap: 2px;
    padding: 3px;
    border: 1px solid var(--border);
    border-radius: 4px;
  }
  .swatch i {
    width: 6px;
    height: 12px;
    border-radius: 2px;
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
  /* A flex column, not a grid: a grid item cannot stick beyond its own row. */
  .look {
    display: flex;
    flex-direction: column;
  }
  /* The preview stays in sight while the choices below it change. */
  @media (min-height: 640px) {
    .preview {
      position: sticky;
      top: 62px;
      z-index: 1;
      padding-bottom: 4px;
      background: var(--surface);
    }
  }
  .savebar {
    position: sticky;
    bottom: 12px;
    z-index: 2;
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 8px;
    margin-top: 12px;
    padding: 10px 14px;
    background: var(--surface-2);
    border: 1px solid var(--accent);
    border-radius: var(--radius);
    box-shadow: 0 10px 30px rgb(0 0 0 / 0.35);
  }
  .savebar span:first-child {
    margin-right: auto;
  }
  ul.items li {
    grid-template-columns: minmax(0, 1fr) auto;
  }
</style>
