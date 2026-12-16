import { Controller } from "@hotwired/stimulus"

// Live preview for admin file inputs before Save.
// Targets: input (file), preview (img), empty (optional placeholder), current (optional existing thumb)
export default class extends Controller {
  static targets = ["input", "preview", "empty", "current"]

  connect() {
    this.objectUrl = null
  }

  disconnect() {
    this.revoke()
  }

  change() {
    const file = this.inputTarget.files?.[0]
    if (!file || !file.type.startsWith("image/")) {
      this.clearChosenPreview()
      return
    }

    this.revoke()
    this.objectUrl = URL.createObjectURL(file)
    this.previewTarget.src = this.objectUrl
    this.previewTarget.hidden = false
    if (this.hasEmptyTarget) this.emptyTarget.hidden = true
    if (this.hasCurrentTarget) this.currentTarget.hidden = true
  }

  clearChosenPreview() {
    this.revoke()
    this.previewTarget.removeAttribute("src")
    this.previewTarget.hidden = true
    if (this.hasCurrentTarget && this.currentTarget.dataset.hasImage === "true") {
      this.currentTarget.hidden = false
      if (this.hasEmptyTarget) this.emptyTarget.hidden = true
    } else if (this.hasEmptyTarget) {
      this.emptyTarget.hidden = false
    }
  }

  revoke() {
    if (this.objectUrl) {
      URL.revokeObjectURL(this.objectUrl)
      this.objectUrl = null
    }
  }
}
