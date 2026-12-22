<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { listen } from '@tauri-apps/api/event'
  import { onMount } from 'svelte'
  import JobPanel from './JobPanel.svelte'
  import Terminal from './Terminal.svelte'
  import VsCode from './VsCode.svelte'
  import type { JobState } from './types'

  // The Terminal and the VS Code tabs: the same header and queue panel around each one.
  let { section }: { section: 'Terminal' | 'VS Code' } = $props()

  let job = $state<JobState>({ running: false, action: '', lines: [] })
  // Bumped when a queue of this tab ends: the tab reads its state again.
  let finished = $state(0)

  // Terminals are installed through the apps queue.
  const ours = (j: JobState) => (section === 'Terminal' ? ['font', 'install'] : ['extensions', 'extensions-remove']).includes(j.action)

  async function readJob() {
    const wasRunning = job.running
    job = await invoke<JobState>('job_state')
    if (wasRunning && !job.running && ours(job)) finished += 1
  }

  onMount(() => {
    const listeners = [listen('job', readJob)]
    readJob()
    return () => listeners.forEach((l) => l.then((unlisten) => unlisten()))
  })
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
