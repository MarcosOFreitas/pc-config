<script lang="ts">
  import type { Leftover } from './types'

  let {
    onuninstall,
    onclean,
  }: { onuninstall: (items: string[], full: boolean) => void; onclean: (ids: string[]) => void } = $props()

  const kinds = { pasta: 'Pasta', atalho: 'Atalho', registro: 'Chave de registro' }

  let first: HTMLDialogElement
  let apps = $state<{ key: string; name: string }[]>([])
  let full = $state(false)

  let second: HTMLDialogElement
  let found = $state<(Leftover & { app: string })[]>([])
  let chosen = $state<string[]>([])

  export function ask(list: { key: string; name: string }[]) {
    apps = list
    full = false
    first.showModal()
  }

  export function review(list: (Leftover & { app: string })[]) {
    found = list
    // Program files start ticked; settings and registry keys only by choice.
    chosen = list.filter((item) => !item.data).map((item) => item.id)
    second.showModal()
  }
</script>

<dialog bind:this={first} aria-labelledby="uninstall-title">
  <form
    onsubmit={(e) => {
      e.preventDefault()
      first.close()
      onuninstall(
        apps.map((a) => a.key),
        full,
      )
    }}
  >
    <h3 id="uninstall-title">Desinstalar {apps.length === 1 ? apps[0].name : `${apps.length} aplicativos`}?</h3>
    {#if apps.length > 1}<p class="muted">{apps.map((a) => a.name).join(', ')}</p>{/if}
    {#if apps.some((a) => a.key === 'uv:python')}<p class="error">Python: remove todas as versões instaladas pelo uv.</p>{/if}
    <label class="choice">
      <input type="radio" name="how" checked={!full} onchange={() => (full = false)} />
      <span><strong>Só desinstalar</strong>Roda o desinstalador do programa. Configurações e pastas podem ficar.</span>
    </label>
    <label class="choice">
      <input type="radio" name="how" checked={full} onchange={() => (full = true)} />
      <span><strong>Desinstalação completa</strong>Depois procura o que sobrou. Nada é apagado sem você marcar.</span>
    </label>
    <menu>
      <button type="button" onclick={() => first.close()}>Cancelar</button>
      <button class="primary">Desinstalar</button>
    </menu>
  </form>
</dialog>

<dialog bind:this={second} class="wide" aria-labelledby="leftover-title">
  <form
    onsubmit={(e) => {
      e.preventDefault()
      second.close()
      onclean(chosen)
    }}
  >
    <h3 id="leftover-title">Sobraram {found.length} itens</h3>
    <p class="muted">
      Pastas e atalhos vão para a Lixeira. Chaves de registro são copiadas antes de apagar. O que guarda suas configurações começa
      desmarcado.
    </p>
    <ul class="items">
      {#each found as item (item.id)}
        <li>
          <label>
            <input type="checkbox" bind:group={chosen} value={item.id} />
            <span>
              <span class="path">{item.path}</span>
              <small>
                {item.app} · {kinds[item.kind]}{item.data ? ' · configurações ou dados' : ''}{item.admin ? ' · pede administrador' : ''}
              </small>
            </span>
          </label>
        </li>
      {/each}
    </ul>
    <menu>
      <button type="button" onclick={() => second.close()}>Deixar como está</button>
      <button class="primary" disabled={!chosen.length}>Remover marcados ({chosen.length})</button>
    </menu>
  </form>
</dialog>

<style>
  .wide {
    width: min(760px, 92vw);
  }
  .choice,
  li label {
    display: flex;
    gap: 10px;
    align-items: flex-start;
    cursor: pointer;
  }
  .choice {
    margin-bottom: 10px;
    padding: 10px 12px;
    border: 1px solid var(--border);
    border-radius: var(--radius);
  }
  .choice:has(:checked) {
    border-color: var(--accent);
    background: var(--surface-2);
  }
  .choice input,
  li input {
    margin-top: 4px;
  }
  strong,
  small {
    display: block;
  }
  small {
    color: var(--muted);
  }
  ul.items {
    max-height: 50vh;
    overflow: auto;
    margin-bottom: 14px;
  }
  ul.items li {
    display: block;
  }
  .path {
    overflow-wrap: anywhere;
  }
</style>
