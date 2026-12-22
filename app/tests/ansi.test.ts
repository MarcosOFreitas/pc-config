import assert from 'node:assert/strict'
import { test } from 'node:test'
import { colorNames, parseAnsi } from '../src/lib/ansi.ts'

const palette = colorNames.map((_, i) => `p${i}`)
const parse = (text: string) => parseAnsi(text, palette, 'bg', 'fg')
const e = '\x1b'

test('keeps the text and reads the colors oh-my-posh prints', () => {
  const spans = parse(`${e}]7777;1\x07${e}[38;2;69;241;194m me on${e}[0m${e}[31m git ${e}[92;1mok${e}[39m.`)
  assert.equal(spans.map((s) => s.text).join(''), ' me on git ok.')
  assert.deepEqual(spans[0], { text: ' me on', color: '#45f1c2' })
  assert.equal(spans[1].color, 'p1')
  assert.deepEqual(spans[2], { text: 'ok', color: 'p10', bold: true })
  assert.equal(spans[3].color, undefined)
})

test('handles 256 colors, inverse, "move right" and unknown escapes', () => {
  assert.equal(parse(`${e}[38;5;196mx`)[0].color, '#ff0000')
  assert.equal(parse(`${e}[48;5;232mx`)[0].background, '#080808')
  assert.deepEqual(parse(`${e}[7mx`)[0], { text: 'x', color: 'bg', background: 'fg' })
  assert.equal(parse(`a${e}[3Cb${e}[2K${e}Mc`).map((s) => s.text).join(''), 'a   bc')
})
