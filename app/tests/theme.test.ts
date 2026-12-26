import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'

// .gitattributes checks text out with CRLF.
const css = readFileSync(new URL('../src/app.css', import.meta.url), 'utf8').replaceAll('\r\n', '\n')

function colors(selector: string) {
  const block = css.slice(css.indexOf(`${selector} {`)).split('}')[0]
  return Object.fromEntries([...block.matchAll(/(--[\w-]+): (#[0-9a-f]{6})/g)].map((m) => [m[1], m[2]]))
}

function luminance(hex: string) {
  const [r, g, b] = [1, 3, 5]
    .map((i) => parseInt(hex.slice(i, i + 2), 16) / 255)
    .map((v) => (v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4))
  return 0.2126 * r + 0.7152 * g + 0.0722 * b
}

const contrast = (a: string, b: string) => {
  const [high, low] = [luminance(a), luminance(b)].sort((x, y) => y - x)
  return (high + 0.05) / (low + 0.05)
}

// WCAG 1.4.11: the edge that shows where a field is needs 3:1 against what is around it.
test('the border of a field is visible in both themes', () => {
  assert.match(css, /input,\nselect,\ntextarea \{[^}]*border: 1px solid var\(--field-border\)/)
  for (const selector of [':root', ":root[data-theme='light']"]) {
    const theme = colors(selector)
    for (const around of ['--bg', '--surface']) {
      const ratio = contrast(theme['--field-border'] ?? theme['--border'], theme[around])
      assert.ok(ratio >= 3, `${selector} against ${around}: ${ratio.toFixed(2)}:1`)
    }
  }
})
