export type ListedApp = {
  id: string
  name: string
  manager: string
  installed: boolean | null
  version: string | null
  latest: string | null
  update: boolean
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

export const key = (app: { manager: string; id: string }) => `${app.manager}:${app.id}`

/** Microsoft Store ids say nothing to a reader, so apps.json keeps a name next to them. */
export const isStoreId = (id: string) => /^(9[A-Z0-9]{11}|XP[A-Z0-9]{12})$/.test(id)
