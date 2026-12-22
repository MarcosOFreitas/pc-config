<script module lang="ts">
  // One stroke, current color. Drawn on a 24x24 grid.
  const paths = {
    apps: 'M4 4h6v6H4z M14 4h6v6h-6z M4 14h6v6H4z M14 14h6v6h-6z',
    gauge: 'M4 18a8 8 0 1 1 16 0 M12 18l4-5 M3 18h18',
    brush: 'M14 4l6 6-8 8-6-6z M6 12l-3 7 2 2 7-3 M11 7l6 6',
    code: 'M8 7l-5 5 5 5 M16 7l5 5-5 5 M13.5 5l-3 14',
    terminal: 'M3 5h18v14H3z M7 9l3 3-3 3 M12.5 15H17',
    settings: 'M4 7h10 M18 7h2 M16 5v4 M4 17h4 M12 17h8 M10 15v4',
    refresh: 'M20 12a8 8 0 1 1-2.3-5.6 M20 4v5h-5',
    plus: 'M12 5v14 M5 12h14',
    search: 'M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14z M16 16l5 5',
    download: 'M12 4v11 M7 11l5 5 5-5 M5 20h14',
    update: 'M12 20V9 M7 13l5-5 5 5 M5 4h14',
    undo: 'M9 7L4 12l5 5 M4 12h11a5 5 0 0 1 0 10',
    check: 'M5 12l5 5 9-11',
    trash: 'M4 7h16 M9 7V4h6v3 M6 7l1 13h10l1-13',
    more: 'M5 12h.01 M12 12h.01 M19 12h.01',
    list: 'M8 6h12 M8 12h12 M8 18h12 M4 6h.01 M4 12h.01 M4 18h.01',
    grid: 'M4 4h7v7H4z M13 4h7v7h-7z M4 13h7v7H4z M13 13h7v7h-7z',
    close: 'M6 6l12 12 M18 6L6 18',
    chevron: 'M6 14l6-6 6 6',
    panel: 'M4 5h16v14H4z M9 5v14',
    shield: 'M12 3l8 3v6c0 5-3.500 8-8 9-4.500-1-8-4-8-9V6z',
  }
  export type IconName = keyof typeof paths
</script>

<script lang="ts">
  let { name }: { name: IconName } = $props()
</script>

<svg viewBox="0 0 24 24" aria-hidden="true"><path d={paths[name]} /></svg>

<style>
  svg {
    width: 1.15em;
    height: 1.15em;
    flex: none;
    fill: none;
    stroke: currentColor;
    stroke-width: 1.8;
    stroke-linecap: round;
    stroke-linejoin: round;
  }
</style>
