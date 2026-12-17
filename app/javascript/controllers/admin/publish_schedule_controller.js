import { Controller } from "@hotwired/stimulus"

// Show publish time only when status is scheduled.
export default class extends Controller {
  static targets = ["status", "timeWrap", "time", "hint"]

  connect() {
    this.sync()
  }

  sync() {
    const scheduled = this.statusTarget.value === "scheduled"
    if (this.hasTimeWrapTarget) {
      this.timeWrapTarget.hidden = !scheduled
    }
    if (this.hasTimeTarget) {
      this.timeTarget.disabled = !scheduled
    }
    if (this.hasHintTarget) {
      this.hintTarget.textContent = scheduled
        ? "Date and time required for scheduled posts (app timezone)."
        : "Date only. Set automatically when publishing if blank."
    }
  }
}
