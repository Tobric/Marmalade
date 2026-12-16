import { Controller } from "@hotwired/stimulus"
import { containsFrontmatter, createEditor } from "markdown_editor"

// EasyMDE + Turndown are provided as window globals by the admin layout.
export default class extends Controller {
  static targets = ["input", "file"]

  connect() {
    if (!this.hasInputTarget) return
    this.editor = createEditor(this.inputTarget)
  }

  disconnect() {
    if (this.editor) {
      this.editor.toTextArea()
      this.editor = null
    }
  }

  loadFile(event) {
    const input = event.target
    const file = input.files?.[0]
    if (!file) return

    const reader = new FileReader()
    reader.onload = () => {
      const content = String(reader.result ?? "")
      if (containsFrontmatter(content)) {
        window.alert("Markdown files must not contain YAML frontmatter.")
        input.value = ""
        return
      }

      const current = this.currentMarkdown().trim()
      if (current.length > 0) {
        const ok = window.confirm(
          "Replace the current editor contents with this file? Unsaved changes will be lost."
        )
        if (!ok) {
          input.value = ""
          return
        }
      }

      this.setMarkdown(content)
      input.value = ""
    }
    reader.onerror = () => {
      window.alert("Could not read that file.")
      input.value = ""
    }
    reader.readAsText(file)
  }

  currentMarkdown() {
    if (this.editor) return this.editor.value()
    return this.hasInputTarget ? this.inputTarget.value : ""
  }

  setMarkdown(content) {
    if (this.editor) {
      this.editor.value(content)
      this.editor.codemirror?.focus()
      return
    }
    if (this.hasInputTarget) this.inputTarget.value = content
  }
}
