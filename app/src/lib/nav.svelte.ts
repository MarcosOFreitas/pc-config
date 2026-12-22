// What the sidebar shares with the tabs that have categories (Aplicativos and Otimização).
export const nav = $state({
  /** The sidebar is not listing them: the tab offers a selector instead. */
  categoriesHidden: false,
  /** Open category; '' shows them all. */
  view: '',
  categories: [] as { name: string; count: number }[],
  pick: (_name: string) => {},
  add: () => {},
  tweaks: {
    view: '',
    categories: [] as { name: string; count: number }[],
    pick: (name: string) => {
      nav.tweaks.view = name
    },
  },
})
