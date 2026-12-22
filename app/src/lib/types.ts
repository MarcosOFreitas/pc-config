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

export type JobState = { running: boolean; action: string; lines: string[] }

export type Tweak = {
  id: string
  category: string
  title: string
  description: string
  risk: 'baixo' | 'medio'
  restart: boolean
  undo: boolean
  applied: boolean | null
}

/** One line of engine.ps1 output during a queue. */
export type JobLine = {
  item?: string
  status?: 'running' | 'ok' | 'fail'
  log?: string
  done?: boolean
  admin?: boolean
  failed?: string[]
  error?: string
}

export type TerminalPrefs = {
  theme: string
  prediction: 'list' | 'inline' | 'off'
  tab: 'MenuComplete' | 'Complete' | 'TabCompleteNext'
  historySearch: boolean
  historySize: number
  noDuplicates: boolean
  aliases: { name: string; command: string }[]
}

export type TerminalState = {
  linked: boolean
  pwsh: boolean
  prefs: TerminalPrefs
  installedFonts: string[]
  fonts: string[]
  wt: { font: string; profile: string; profiles: { guid: string; name: string }[] } | null
  defaultTerminal: 'wt' | 'auto' | 'conhost' | 'outro'
}

export type VsCodeState = { code: boolean; extensions: { id: string; installed: boolean }[]; extra: string[] }

export type VsCodeFile = { name: string; state: 'igual' | 'diferente' | 'ausente'; diff: string; warnings: string[] }

export const key = (app: { manager: string; id: string }) => `${app.manager}:${app.id}`

/** Microsoft Store ids say nothing to a reader, so apps.json keeps a name next to them. */
export const isStoreId = (id: string) => /^(9[A-Z0-9]{11}|XP[A-Z0-9]{12})$/.test(id)
