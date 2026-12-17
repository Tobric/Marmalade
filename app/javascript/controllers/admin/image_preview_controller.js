import { Controller } from "@hotwired/stimulus"

// Live preview for admin file inputs before Save.
// Targets: input (file), preview (img), empty (optional placeholder),
// current (optional existing thumb), alt (optional alt-text block shown only with an image)
export default class extends Controller {
  static targets = ["input", "preview", "empty", "current", "alt"]

  connect() {
    this.objectUrl = null
    this.syncAltVisibility()
  }

  disconnect() {
    this.revoke()
  }

  change() {
    const file = this.inputTarget.files?.[0]
    if (!file || !file.type.startsWith("image/")) {
      this.clearChosenPreview()
      this.syncAltVisibility()
      return
    }

    this.revoke()
    this.objectUrl = URL.createObjectURL(file)
    this.previewTarget.src = this.objectUrl
    this.previewTarget.hidden = false
    if (this.hasEmptyTarget) this.emptyTarget.hidden = true
    if (this.hasCurrentTarget) this.currentTarget.hidden = true
    this.showAlt()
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
    this.syncAltVisibility()
  }

  syncAltVisibility() {
    if (!this.hasAltTarget) return
    if (this.hasImage()) {
      this.showAlt()
    } else {
      this.hideAlt()
    }
  }

  hasImage() {
    const fileChosen = this.hasInputTarget && this.inputTarget.files?.[0]?.type?.startsWith("image/")
    const existing = this.hasCurrentTarget &&
      this.currentTarget.dataset.hasImage === "true" &&
      !this.currentTarget.hidden
    return !!(fileChosen || existing)
  }

  showAlt() {
    if (!this.hasAltTarget) return
    this.altTarget.hidden = false
  }

  hideAlt() {
    if (!this.hasAltTarget) return
    this.altTarget.hidden = true
  }

  revoke() {
    if (this.objectUrl) {
      URL.revokeObjectURL(this.objectUrl)
      this.objectUrl = null
    }
  }
}
