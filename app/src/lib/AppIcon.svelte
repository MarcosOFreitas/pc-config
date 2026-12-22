<script lang="ts">
  let { name, src }: { name: string; src?: string } = $props()
</script>

{#if src}
  <img class="app-icon" {src} alt="" width="32" height="32" />
{:else}
  <span aria-hidden="true">{name[0]?.toUpperCase()}</span>
{/if}

<style>
  img {
    object-fit: contain;
  }
  span {
    display: grid;
    place-items: center;
    width: 32px;
    height: 32px;
    border-radius: 8px;
    background: var(--surface-2);
    color: var(--accent);
    font-weight: 600;
  }
</style>
