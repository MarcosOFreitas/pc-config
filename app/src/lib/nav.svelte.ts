// What the sidebar and the Aplicativos tab share: the categories are listed in the sidebar.
export const nav = $state({
  collapsed: false,
  /** Open category; '' shows them all. */
  view: '',
  categories: [] as { name: string; count: number }[],
  pick: (_name: string) => {},
  add: () => {},
})
