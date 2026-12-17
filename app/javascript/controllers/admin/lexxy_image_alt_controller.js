import { Controller } from "@hotwired/stimulus"
import { Lexical, $isCustomActionTextAttachmentNode } from "lexxy"

const SYNC_MS = 50

// Lexxy's built-in caption editor only edits `caption`. This controller adds a
// sibling alt field whenever that caption editor opens, and writes `altText`
// back onto the Lexical attachment node so it survives into ActionText HTML.
export default class extends Controller {
  connect() {
    this.nodeKey = null
    this.syncTimer = null
    this.syncing = false
    this.altInput = document.createElement("textarea")
    this.altInput.className = "lexxy-alt-editor"
    this.altInput.hidden = true
    this.altInput.tabIndex = -1
    this.altInput.rows = 1
    this.altInput.placeholder = "Add alt text…"
    this.altInput.setAttribute("aria-label", "Image alt text")
    this.element.append(this.altInput)

    this.onAltBlur = () => this.saveAlt()
    this.onAltKeydown = (event) => this.handleAltKeydown(event)
    this.altInput.addEventListener("blur", this.onAltBlur)
    this.altInput.addEventListener("keydown", this.onAltKeydown)

    // Lexical flips toolbar/button classes constantly while typing. Debounce and
    // ignore our own alt field so the observer cannot feedback-loop or thrash.
    this.observer = new MutationObserver((mutations) => this.scheduleSync(mutations))
    this.observer.observe(this.element, {
      subtree: true,
      attributes: true,
      attributeFilter: [ "hidden", "class" ]
    })
  }

  disconnect() {
    this.observer?.disconnect()
    if (this.syncTimer) window.clearTimeout(this.syncTimer)
    this.altInput?.removeEventListener("blur", this.onAltBlur)
    this.altInput?.removeEventListener("keydown", this.onAltKeydown)
    this.altInput?.remove()
  }

  scheduleSync(mutations) {
    if (this.syncing) return
    if (mutations && mutations.length && mutations.every((m) => m.target === this.altInput)) return

    if (this.syncTimer) window.clearTimeout(this.syncTimer)
    this.syncTimer = window.setTimeout(() => {
      this.syncTimer = null
      this.syncWithCaptionEditor()
    }, SYNC_MS)
  }

  syncWithCaptionEditor() {
    const captionInput = this.element.querySelector(".lexxy-caption-editor")
    const editingCaption = this.element.querySelector("figcaption.attachment__caption--editing")
    if (!captionInput || captionInput.hidden || !editingCaption) {
      this.hideAlt()
      return
    }

    const figure = editingCaption.closest("figure")
    const key = this.nodeKeyForFigure(figure)
    if (!key) {
      this.hideAlt()
      return
    }

    this.syncing = true
    try {
      if (this.nodeKey !== key) {
        this.nodeKey = key
        this.altInput.value = this.readAltText(key)
      }

      this.positionAlt(captionInput)
      this.altInput.hidden = false
    } finally {
      this.syncing = false
    }
  }

  positionAlt(captionInput) {
    const style = this.altInput.style
    style.left = captionInput.style.left
    style.width = captionInput.style.width
    const top = Number.parseFloat(captionInput.style.top || "0")
    const height = Number.parseFloat(captionInput.style.height || captionInput.offsetHeight || "0")
    style.top = `${top + height + 6}px`
    style.font = captionInput.style.font || getComputedStyle(captionInput).font
    style.color = captionInput.style.color || getComputedStyle(captionInput).color
  }

  hideAlt() {
    this.nodeKey = null
    if (!this.altInput || this.altInput.hidden) return
    this.syncing = true
    try {
      this.altInput.hidden = true
    } finally {
      this.syncing = false
    }
  }

  handleAltKeydown(event) {
    if (!event.isComposing && [ "Enter", "Escape" ].includes(event.key)) {
      event.preventDefault()
      this.altInput.blur()
    }
    event.stopPropagation()
  }

  saveAlt() {
    const key = this.nodeKey
    if (!key) return

    const value = this.altInput.value
    const editor = this.lexicalEditor()
    if (!editor) return

    editor.update(() => {
      const node = Lexical.$getNodeByKey(key)
      if (!$isCustomActionTextAttachmentNode(node)) return
      if (node.altText === value) return
      node.getWritable().altText = value
    })
  }

  readAltText(key) {
    const editor = this.lexicalEditor()
    if (!editor) return ""

    let value = ""
    editor.getEditorState().read(() => {
      const node = Lexical.$getNodeByKey(key)
      if ($isCustomActionTextAttachmentNode(node)) value = node.altText || ""
    })
    return value
  }

  nodeKeyForFigure(figure) {
    const editor = this.lexicalEditor()
    if (!editor || !figure) return null

    let key = null
    editor.getEditorState().read(() => {
      let node = Lexical.$getNearestNodeFromDOMNode(figure)
      while (node) {
        if ($isCustomActionTextAttachmentNode(node)) {
          key = node.getKey()
          break
        }
        node = node.getParent()
      }
    })
    return key
  }

  lexicalEditor() {
    return this.element.editor || null
  }
}
