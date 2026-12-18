// Admin-only entry: Turbo/Stimulus plus Lexxy for Action Text editing.
import "@hotwired/turbo-rails"
import "controllers/admin"
import "@rails/activestorage"
import "lexxy"

// Apply stored layout prefs on the incoming body before Turbo paints it
// (mirrors the blocking inline boots in admin layout / settings).
document.addEventListener("turbo:before-render", (event) => {
  const newBody = event.detail.newBody
  if (!newBody) return

  const focusForm = newBody.querySelector('[data-controller~="focus-mode"]')
  let focusOn = false
  try {
    focusOn = window.sessionStorage.getItem("marmalade-post-focus") === "1"
  } catch (_) {
    focusOn = false
  }
  newBody.classList.toggle("admin--focus", Boolean(focusForm && focusOn))
  if (!focusForm || !focusOn) {
    newBody.classList.remove("admin--focus-toolbar-sticky")
  }

  const settings = newBody.querySelector('[data-controller~="settings-mode"]')
  if (settings) {
    const key = settings.getAttribute("data-settings-mode-storage-key-value") || "marmalade-settings-mode"
    let mode = "simple"
    try {
      mode = window.localStorage.getItem(key) || "simple"
    } catch (_) {
      mode = "simple"
    }
    if (mode !== "simple" && mode !== "advanced") mode = "simple"
    settings.dataset.mode = mode
  }
})
