// What the sidebar and the Aplicativos tab share: the categories are listed in the sidebar.
export const nav = $state({
  /** The sidebar is not listing them: the tab offers a selector instead. */
  categoriesHidden: false,
  /** Open category; '' shows them all. */
  view: '',
  categories: [] as { name: string; count: number }[],
  pick: (_name: string) => {},
  add: () => {},
})
