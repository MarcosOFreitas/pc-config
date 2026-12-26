import { invoke } from '@tauri-apps/api/core'
import { listen } from '@tauri-apps/api/event'
import { onMount } from 'svelte'
import type { JobState } from './types'

/**
 * The queue as the Rust side has it, kept up to date. `ended` runs when a queue of this tab
 * finishes. Call it while the component is being created.
 */
export function watchJob(ours: (job: JobState) => boolean, ended: (job: JobState) => void) {
  let job = $state<JobState>({ running: false, action: '', lines: [] })

  async function read() {
    const wasRunning = job.running
    job = await invoke<JobState>('job_state')
    if (wasRunning && !job.running && ours(job)) ended(job)
  }

  onMount(() => {
    const listening = listen('job', read)
    read()
    return () => listening.then((unlisten) => unlisten())
  })

  return {
    get current() {
      return job
    },
  }
}
