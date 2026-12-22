export type Span = { text: string; color?: string; background?: string; bold?: boolean; italic?: boolean; underline?: boolean }

/** The 16 colors in the order of the SGR codes, by their names in a Windows Terminal scheme. */
export const colorNames = [
  'black', 'red', 'green', 'yellow', 'blue', 'purple', 'cyan', 'white',
  'brightBlack', 'brightRed', 'brightGreen', 'brightYellow', 'brightBlue', 'brightPurple', 'brightCyan', 'brightWhite',
]

const hex = (r: number, g: number, b: number) => '#' + [r, g, b].map((n) => n.toString(16).padStart(2, '0')).join('')

/** A color of the 256-color table. */
function indexed(n: number, palette: string[]) {
  if (n < 16) return palette[n]
  if (n >= 232) return hex(...(Array(3).fill(8 + (n - 232) * 10) as [number, number, number]))
  const step = (v: number) => (v ? 55 + v * 40 : 0)
  return hex(step(Math.floor((n - 16) / 36)), step(Math.floor((n - 16) / 6) % 6), step((n - 16) % 6))
}

/**
 * Turns terminal output into styled runs of text. Colors (SGR) and "move right" are read;
 * every other escape sequence is dropped.
 */
export function parseAnsi(input: string, palette: string[], background: string, foreground: string): Span[] {
  const spans: Span[] = []
  let style: Omit<Span, 'text'> = {}
  let inverse = false
  const push = (text: string) => {
    if (!text) return
    if (!inverse) spans.push({ text, ...style })
    else spans.push({ text, ...style, color: style.background ?? background, background: style.color ?? foreground })
  }

  // OSC (window title and marks), CSI, or any other two-byte escape.
  const escape = /\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)|\x1b\[([0-9;]*)([ -/]*[@-~])|\x1b./g
  let from = 0
  for (const match of input.matchAll(escape)) {
    push(input.slice(from, match.index))
    from = match.index + match[0].length
    const [, parameters, final] = match
    if (final === 'C') push(' '.repeat(Number(parameters) || 1))
    if (final !== 'm') continue
    const codes = parameters.split(';').map(Number)
    for (let i = 0; i < codes.length; i++) {
      const code = codes[i]
      if (code === 0) [style, inverse] = [{}, false]
      else if (code === 1) style.bold = true
      else if (code === 3) style.italic = true
      else if (code === 4) style.underline = true
      else if (code === 7) inverse = true
      else if (code === 22) style.bold = false
      else if (code === 23) style.italic = false
      else if (code === 24) style.underline = false
      else if (code === 27) inverse = false
      else if (code >= 30 && code <= 37) style.color = palette[code - 30]
      else if (code >= 90 && code <= 97) style.color = palette[code - 82]
      else if (code >= 40 && code <= 47) style.background = palette[code - 40]
      else if (code >= 100 && code <= 107) style.background = palette[code - 92]
      else if (code === 39) delete style.color
      else if (code === 49) delete style.background
      else if (code === 38 || code === 48) {
        const target = code === 38 ? 'color' : 'background'
        if (codes[i + 1] === 2) {
          style[target] = hex(codes[i + 2], codes[i + 3], codes[i + 4])
          i += 4
        } else if (codes[i + 1] === 5) {
          style[target] = indexed(codes[i + 2], palette)
          i += 2
        }
      }
    }
  }
  push(input.slice(from))
  return spans
}
