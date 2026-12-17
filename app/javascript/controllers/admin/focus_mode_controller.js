import { Controller } from "@hotwired/stimulus"
import { Lexical } from "lexxy"

const WORDS_PER_MINUTE = 200
// Focus-only word count: long debounce; Lexical textContent (no DOM/HTML parse).
const WORD_COUNT_MS = 900

// Hides admin chrome so only the writing surface remains.
// In focus mode: MarkText-style top-left burger + word count; Lexxy toolbar
// stays collapsed until the burger is clicked (sticky pin). No hover peek.
export default class extends Controller {
  static targets = [ "toggle", "chrome", "toolbar", "actions", "focusChrome", "cluster", "burger", "wordCount" ]
  static values = { storageKey: { type: String, default: "marmalade-post-focus" } }

  connect() {
    this.enabled = false
    this.toolbarSticky = false
    this.wordCountTimer = null
    this.lastWordDetail = null
    this.editorListenersBound = false
    this.boundOnEditorChange = () => this.onEditorChange()
    this.boundOnEditorReady = () => this.onEditorReady()

    try {
      this.enabled = window.sessionStorage.getItem(this.storageKeyValue) === "1"
    } catch (_) {
      this.enabled = false
    }

    this.apply()
  }

  disconnect() {
    this.clearWordCountTimer()
    this.unbindEditorListeners()
    document.body.classList.remove(
      "admin--focus",
      "admin--focus-toolbar-sticky"
    )
  }

  toggle(event) {
    event.preventDefault()
    this.enabled = !this.enabled
    try {
      window.sessionStorage.setItem(this.storageKeyValue, this.enabled ? "1" : "0")
    } catch (_) {
      // Ignore storage failures (private mode, etc.).
    }

    if (!this.enabled) {
      this.toolbarSticky = false
      this.clearWordCountTimer()
      this.lastWordDetail = null
    }

    this.apply()
  }

  toggleToolbarPin(event) {
    event.preventDefault()
    event.stopPropagation()
    if (!this.enabled) return

    this.toolbarSticky = !this.toolbarSticky
    this.syncToolbarClasses()
    this.syncBurgerState()
  }

  apply() {
    document.body.classList.toggle("admin--focus", this.enabled)

    if (this.hasToggleTarget) {
      this.toggleTarget.setAttribute("aria-pressed", this.enabled ? "true" : "false")
      this.toggleTarget.textContent = this.enabled ? "Exit focus" : "Focus mode"
    }

    if (this.hasFocusChromeTarget) {
      this.focusChromeTarget.hidden = !this.enabled
    }

    if (!this.enabled) {
      this.toolbarSticky = false
      this.syncToolbarClasses()
      this.syncBurgerState()
      this.unbindEditorListeners()
      return
    }

    this.syncToolbarClasses()
    this.syncBurgerState()
    this.bindEditorListeners()
    this.refreshWordCount()
  }

  syncToolbarClasses() {
    document.body.classList.toggle("admin--focus-toolbar-sticky", this.enabled && this.toolbarSticky)
  }

  syncBurgerState() {
    if (!this.hasBurgerTarget) return
    this.burgerTarget.setAttribute("aria-pressed", this.toolbarSticky ? "true" : "false")
    this.burgerTarget.title = this.toolbarSticky
      ? "Unpin formatting toolbar"
      : "Pin formatting toolbar"
    this.burgerTarget.setAttribute(
      "aria-label",
      this.toolbarSticky ? "Unpin formatting toolbar" : "Pin formatting toolbar"
    )
  }

  clearWordCountTimer() {
    if (this.wordCountTimer) {
      window.clearTimeout(this.wordCountTimer)
      this.wordCountTimer = null
    }
  }

  onEditorReady() {
    if (!this.enabled) return
    this.scheduleWordCount()
  }

  onEditorChange() {
    if (!this.enabled) return
    this.scheduleWordCount()
  }

  scheduleWordCount() {
    if (!this.enabled) return
    this.clearWordCountTimer()
    this.wordCountTimer = window.setTimeout(() => {
      this.wordCountTimer = null
      if (this.enabled) this.refreshWordCount()
    }, WORD_COUNT_MS)
  }

  bindEditorListeners() {
    const editor = this.editorElement()
    if (!editor || this.editorListenersBound) return

    // lexxy:change only — avoid doubling with native input.
    editor.addEventListener("lexxy:initialize", this.boundOnEditorReady)
    editor.addEventListener("lexxy:change", this.boundOnEditorChange)
    this.editorListenersBound = true
  }

  unbindEditorListeners() {
    const editor = this.editorElement()
    if (!editor || !this.editorListenersBound) return

    editor.removeEventListener("lexxy:initialize", this.boundOnEditorReady)
    editor.removeEventListener("lexxy:change", this.boundOnEditorChange)
    this.editorListenersBound = false
  }

  editorElement() {
    return this.element.querySelector("lexxy-editor")
  }

  refreshWordCount() {
    if (!this.hasWordCountTarget || !this.enabled) return

    const text = this.editorPlainText()
    const words = this.countWords(text)
    const chars = text.replace(/\s+/g, "").length
    const minutes = words === 0 ? 0 : Math.max(1, Math.round(words / WORDS_PER_MINUTE))
    const wordLabel = words === 1 ? "1 word" : `${words} words`
    const detail = `${wordLabel} · ${chars} characters · ~${minutes} min read`

    if (detail === this.lastWordDetail) return
    this.lastWordDetail = detail

    this.wordCountTarget.textContent = wordLabel
    this.wordCountTarget.title = detail
    this.wordCountTarget.setAttribute("aria-label", detail)
  }

  // Cheapest path: Lexical root textContent (no HTML parse, no layout).
  editorPlainText() {
    const host = this.editorElement()
    if (!host) return ""

    const lexical = host.editor
    if (lexical) {
      try {
        let text = ""
        lexical.getEditorState().read(() => {
          text = Lexical.$getRoot().getTextContent()
        })
        return (text || "").replace(/\s+/g, " ").trim()
      } catch (_) {
        // Fall through.
      }
    }

    try {
      const html = host.value
      if (typeof html === "string" && html.length) {
        const tmp = document.createElement("div")
        tmp.innerHTML = html
        return (tmp.textContent || "").replace(/\s+/g, " ").trim()
      }
    } catch (_) {
      // Fall through.
    }

    const content = host.querySelector(".lexxy-editor__content, [contenteditable='true']")
    if (content) return (content.textContent || "").replace(/\s+/g, " ").trim()

    return ""
  }

  countWords(text) {
    const trimmed = text.trim()
    if (!trimmed) return 0
    return trimmed.split(/\s+/).filter(Boolean).length
  }
}
