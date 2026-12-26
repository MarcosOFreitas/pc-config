<script lang="ts">
  import { watchJob } from './job.svelte'
  import JobPanel from './JobPanel.svelte'
  import Terminal from './Terminal.svelte'
  import VsCode from './VsCode.svelte'
  import type { JobState } from './types'

  // The Terminal and the VS Code tabs: the same header and queue panel around each one.
  let { section }: { section: 'Terminal' | 'VS Code' } = $props()

  // Bumped when a queue of this tab ends: the tab reads its state again.
  let finished = $state(0)

  // Terminals are installed through the apps queue.
  const ours = (j: JobState) => (section === 'Terminal' ? ['font', 'install'] : ['extensions', 'extensions-remove']).includes(j.action)
  const queue = watchJob(ours, () => (finished += 1))
  const job = $derived(queue.current)
</script>

<header>
  <div class="row"><h2>{section}</h2></div>
</header>

{#if ours(job)}<JobPanel {job} />{/if}

{#if section === 'Terminal'}
  <Terminal busy={job.running} {finished} />
{:else}
  <VsCode busy={job.running} {finished} />
{/if}
