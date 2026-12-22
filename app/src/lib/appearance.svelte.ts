import { getCurrentWindow } from '@tauri-apps/api/window'
import { flushSync } from 'svelte'

export type Settings = {
  theme: 'system' | 'light' | 'dark'
  textSize: number
  grayLogos: boolean
  /** How the Aplicativos tab draws the apps. */
  layout: 'list' | 'grid'
  /** Sidebar with icons only; null follows the window width. */
  collapsed: boolean | null
  /** The category list under Aplicativos. */
  categoriesOpen: boolean
}

export const textSizes = [
  [13, 'Pequeno'],
  [14, 'Normal'],
  [16, 'Grande'],
  [18, 'Muito grande'],
] as const

const defaults: Settings = { theme: 'system', textSize: 14, grayLogos: false, layout: 'list', collapsed: null, categoriesOpen: true }

function load(): Settings {
  try {
    return { ...defaults, ...JSON.parse(localStorage.getItem('settings') ?? '{}') }
  } catch {
    return { ...defaults }
  }
}

// Only about this window, so it stays in the WebView: nothing for the scripts to read.
export const settings = $state(load())

const dark = window.matchMedia('(prefers-color-scheme: dark)')

export function applySettings() {
  const root = document.documentElement
  root.dataset.theme = settings.theme === 'system' ? (dark.matches ? 'dark' : 'light') : settings.theme
  root.style.setProperty('--font-size', `${settings.textSize}px`)
  root.toggleAttribute('data-mono', settings.grayLogos)
  localStorage.setItem('settings', JSON.stringify(settings))
  // The title bar follows too; null is "what Windows uses".
  getCurrentWindow()
    .setTheme(settings.theme === 'system' ? null : settings.theme)
    .catch(() => {})
}

/** Runs a change of the screen as a short transition, unless Windows asks for less motion. */
export function animate(change: () => void) {
  if (!document.startViewTransition || window.matchMedia('(prefers-reduced-motion: reduce)').matches) return change()
  document.startViewTransition(() => flushSync(change))
}

dark.addEventListener('change', applySettings)
