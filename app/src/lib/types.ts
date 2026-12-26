export type ListedApp = {
  id: string
  name: string
  manager: string
  installed: boolean | null
  version: string | null
  latest: string | null
  update: boolean
  /** Not installed by a full run of install.ps1. */
  optional: boolean
}

export type AppList = { module: boolean; categories: { name: string; apps: ListedApp[] }[] }

export type Found = {
  manager: string
  id: string
  name: string
  version: string | null
  installed: boolean
}

export type JobState = {
  running: boolean
  action: string
  total?: number
  lines: string[]
  /** The queue ends after the current item. */
  stopping?: boolean
  /** The current item can be killed: an elevated one cannot. */
  forceable?: boolean
}

export type Tweak = {
  id: string
  category: string
  title: string
  description: string
  risk: 'baixo' | 'medio' | 'alto'
  restart: boolean
  undo: boolean
  applied: boolean | null
}

export type Preset = { id: string; title: string; description: string; tweaks: string[] }

export type PersonalizeState = {
  /** The Windhawk dock that replaces the taskbar is enabled. */
  dock: boolean
  settings: {
    id: string
    group: string
    title: string
    options: { value: number; label: string }[]
    restart: boolean
    value: number
    /** Windhawk mod that has to be installed before this can be changed. */
    missingMod: string | null
  }[]
  /** Programs that have an icon near the clock. */
  tray: { name: string; shown: number; running: boolean; icon: string | null }[]
}

/** One line of engine.ps1 output during a queue. */
export type JobLine = {
  item?: string
  status?: 'running' | 'ok' | 'fail'
  log?: string
  done?: boolean
  cancelled?: boolean
  admin?: boolean
  failed?: string[]
  error?: string
  /** What an uninstall left behind. */
  leftovers?: Leftover[]
}

export type Leftover = { id: string; kind: 'pasta' | 'atalho' | 'registro'; path: string; data: boolean; admin: boolean }

export type TerminalPrefs = {
  theme: string
  prediction: 'list' | 'inline' | 'off'
  tab: 'MenuComplete' | 'Complete' | 'TabCompleteNext'
  historySearch: boolean
  historySize: number
  noDuplicates: boolean
  aliases: { name: string; command: string }[]
}

/** Color scheme of Windows Terminal: name plus the colors by their settings.json names. */
export type Scheme = { name: string } & Record<string, string>

export type TerminalState = {
  linked: boolean
  pwsh: boolean
  prefs: TerminalPrefs
  installedFonts: string[]
  fonts: string[]
  wt: { font: string; profile: string; scheme: string; size: number; profiles: { guid: string; name: string }[] } | null
  schemes: Scheme[]
  defaultTerminal: 'wt' | 'auto' | 'conhost' | 'outro'
}

export type VsCodeState = { code: boolean; extensions: { id: string; installed: boolean }[]; extra: string[] }

export type Extension = { id: string; name: string; description: string; installs: number }

export type VsCodeFile = { name: string; state: 'igual' | 'diferente' | 'ausente'; diff: string; warnings: string[] }

export const key = (app: { manager: string; id: string }) => `${app.manager}:${app.id}`

/** Microsoft Store ids say nothing to a reader, so apps.json keeps a name next to them. */
export const isStoreId = (id: string) => /^(9[A-Z0-9]{11}|XP[A-Z0-9]{12})$/.test(id)
