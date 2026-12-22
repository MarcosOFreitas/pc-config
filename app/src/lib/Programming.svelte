<script lang="ts">
  import { invoke } from '@tauri-apps/api/core'
  import { listen } from '@tauri-apps/api/event'
  import { onMount } from 'svelte'
  import JobPanel from './JobPanel.svelte'
  import Terminal from './Terminal.svelte'
  import VsCode from './VsCode.svelte'
  import type { JobState } from './types'

  const sections = ['Terminal', 'VS Code']
  let section = $state(sections[0])
  // VS Code asks the Marketplace: only once the section is opened.
  let seen = $state(false)
  let job = $state<JobState>({ running: false, action: '', lines: [] })
  // Bumped when a queue of this tab ends: both sections read their state again.
  let finished = $state(0)

  // Terminals are installed through the apps queue.
  const ours = (j: JobState) => ['font', 'extensions', 'install'].includes(j.action)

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
  <div class="row">
    <h2>Programação</h2>
    {#each sections as name}
      <button
        aria-pressed={section === name}
        onclick={() => {
          section = name
          seen ||= name === 'VS Code'
        }}>{name}</button
      >
    {/each}
  </div>
</header>

{#if ours(job)}<JobPanel {job} />{/if}

<div hidden={section !== 'Terminal'}><Terminal busy={job.running} {finished} /></div>
{#if seen}<div hidden={section !== 'VS Code'}><VsCode busy={job.running} {finished} /></div>{/if}
