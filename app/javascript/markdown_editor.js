// Shared EasyMDE setup for admin markdown fields (posts + theme settings).
// EasyMDE and Turndown are classic UMD scripts on window (admin layout).

// Matches MarkdownUploader::FRONTMATTER (YAML opening --- / closing --- or ...).
export const FRONTMATTER_PATTERN =
  /^\uFEFF?[ \t]*---[ \t]*\r?\n(?:.*\r?\n)*?(?:---|\.\.\.)[ \t]*(?:\r?\n|$)/m

const MEANINGFUL_HTML = /<(?:a|strong|b|em|i|h[1-6])\b/i

export function containsFrontmatter(content) {
  return FRONTMATTER_PATTERN.test(String(content ?? ""))
}

export function easymdeOptions(element, overrides = {}) {
  return {
    element,
    spellChecker: false,
    status: false,
    autofocus: false,
    forceSync: true,
    minHeight: "280px",
    placeholder: "Write in Markdown…",
    ...overrides
  }
}

export function createEditor(element, overrides = {}) {
  const EasyMDE = window.EasyMDE
  if (!EasyMDE || !element) return null

  const editor = new EasyMDE(easymdeOptions(element, overrides))
  attachHtmlPaste(editor)
  return editor
}

export function attachHtmlPaste(editor) {
  const TurndownService = window.TurndownService
  if (!TurndownService || !editor?.codemirror) return

  const turndown = new TurndownService({
    headingStyle: "atx",
    codeBlockStyle: "fenced",
    emDelimiter: "*",
    strongDelimiter: "**",
    linkStyle: "inlined",
    bulletListMarker: "-"
  })

  editor.codemirror.on("paste", (_cm, event) => {
    const html = event.clipboardData?.getData("text/html")
    if (!html || !MEANINGFUL_HTML.test(html)) return

    event.preventDefault()
    const markdown = turndown.turndown(html)
    editor.codemirror.replaceSelection(markdown)
  })
}
