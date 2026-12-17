import { Controller } from "@hotwired/stimulus"

// Simple = collapsed sections, no technical hints.
// Advanced = open layout with descriptions (current-style).
export default class extends Controller {
  static targets = ["simple", "advanced", "panel"]
  static values = { storageKey: { type: String, default: "marmalade-settings-mode" } }

  connect() {
    let mode = "simple"
    try {
      mode = window.localStorage.getItem(this.storageKeyValue) || "simple"
    } catch (_) {
      mode = "simple"
    }
    if (mode !== "simple" && mode !== "advanced") mode = "simple"
    this.setMode(mode)
  }

  chooseSimple(event) {
    event.preventDefault()
    this.setMode("simple")
  }

  chooseAdvanced(event) {
    event.preventDefault()
    this.setMode("advanced")
  }

  toggleSection(event) {
    if (this.mode !== "simple") return
    const button = event.currentTarget
    const panel = button.closest("[data-settings-section]")
    if (!panel) return
    const open = panel.dataset.open === "true"
    panel.dataset.open = open ? "false" : "true"
    button.setAttribute("aria-expanded", open ? "false" : "true")
  }

  setMode(mode) {
    this.mode = mode
    try {
      window.localStorage.setItem(this.storageKeyValue, mode)
    } catch (_) {
      // Ignore storage failures.
    }

    this.element.dataset.mode = mode
    if (this.hasSimpleTarget) this.simpleTarget.classList.toggle("is-active", mode === "simple")
    if (this.hasAdvancedTarget) this.advancedTarget.classList.toggle("is-active", mode === "advanced")

    this.panelTargets.forEach((panel) => {
      const button = panel.querySelector("[data-action*='toggleSection']")
      if (mode === "advanced") {
        panel.dataset.open = "true"
        if (button) button.setAttribute("aria-expanded", "true")
      } else {
        // Always collapse when entering Simple so Advanced → Simple resets.
        panel.dataset.open = "false"
        if (button) button.setAttribute("aria-expanded", "false")
      }
    })
  }
}
