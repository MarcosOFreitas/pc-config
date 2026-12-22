<script lang="ts" generics="T extends string">
  import Icon, { type IconName } from './Icon.svelte'

  // A set of exclusive choices with a highlight that slides to the chosen one.
  let {
    name,
    label,
    options,
    value,
    onchange,
    disabled = false,
  }: {
    name: string
    label: string
    options: { value: T; label: string; icon?: IconName }[]
    value: T
    onchange: (value: T) => void
    disabled?: boolean
  } = $props()

  // -1: nothing chosen yet, and no highlight.
  const index = $derived(options.findIndex((o) => o.value === value))
</script>

<div class="segmented" role="radiogroup" aria-label={label} style:--count={options.length} style:--index={index}>
  <i hidden={index < 0} style:view-transition-name={`segmented-${name}`}></i>
  {#each options as option (option.value)}
    <label class={{ on: value === option.value }}>
      <input type="radio" {name} {disabled} checked={value === option.value} onchange={() => onchange(option.value)} />
      {#if option.icon}<Icon name={option.icon} />{/if}<span>{option.label}</span>
    </label>
  {/each}
</div>

<style>
  .segmented {
    position: relative;
    display: inline-grid;
    justify-self: start;
    grid-auto-flow: column;
    grid-auto-columns: 1fr;
    padding: 3px;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
  }
  i {
    position: absolute;
    top: 3px;
    bottom: 3px;
    left: 3px;
    width: calc((100% - 6px) / var(--count));
    border-radius: 7px;
    background: var(--accent);
    transform: translateX(calc(var(--index) * 100%));
    transition: transform 220ms cubic-bezier(0.3, 0.7, 0.2, 1);
  }
  label {
    position: relative;
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 6px;
    padding: 4px 14px;
    color: var(--muted);
    white-space: nowrap;
    cursor: pointer;
    transition: color 220ms;
  }
  label:hover {
    color: var(--text);
  }
  label.on {
    color: var(--bg);
    font-weight: 600;
  }
  label:has(:disabled) {
    opacity: 0.5;
    cursor: default;
  }
  label:has(:focus-visible) {
    outline: 2px solid var(--accent);
    outline-offset: 2px;
  }
  input {
    position: absolute;
    opacity: 0;
    pointer-events: none;
  }
  /* A narrow window keeps the icon; the text stays for screen readers. */
  @media (max-width: 899px) {
    label :global(svg + span) {
      position: absolute;
      width: 1px;
      height: 1px;
      overflow: hidden;
      clip-path: inset(50%);
    }
  }
  @media (prefers-reduced-motion: reduce) {
    i,
    label {
      transition: none;
    }
  }
</style>
