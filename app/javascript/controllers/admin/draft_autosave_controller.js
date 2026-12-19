import { Controller } from "@hotwired/stimulus"

// Debounced localStorage autosave for the admin Lexxy post form.
// Survives refresh / brief offline; clears after a successful Turbo save.
//
// Lexxy can finish `lexxy:initialize` before Stimulus finishes eager-loading
// this controller (dynamic importmap). We therefore detect an already-connected
// editor and also bind listeners in connect(), not only via data-action.
export default class extends Controller {
  static targets = [
    "title", "slug", "body", "status", "publishedAt", "publishedAtTime",
    "seoTitle", "seoDescription", "canonicalUrl", "excludeFromSitemap", "statusBanner"
  ]
  static values = {
    postId: { type: Number, default: 0 },
    serverUpdatedAt: { type: Number, default: 0 },
    debounceMs: { type: Number, default: 700 }
  }

  connect() {
    // Turbo restoration paints the cached form first. Snapshotting that DOM
    // would treat unsaved edits as the server baseline and wipe localStorage.
    if (document.documentElement.hasAttribute("data-turbo-preview")) return

    this.timer = null
    this.restoring = false
    this.editorReady = false
    this.readyAttempts = 0
    this.serverSnapshot = this.snapshotFromDom()

    this.handleSubmitEnd = this.handleSubmitEnd.bind(this)
    this.handleEditorReady = () => this.markEditorReady()
    this.handleEditorChange = () => this.queueSave()

    this.element.addEventListener("turbo:submit-end", this.handleSubmitEnd)
    this.bindBodyListeners()
    this.scheduleEditorReadyCheck()
  }

  disconnect() {
    if (!this.handleSubmitEnd) return

    this.element.removeEventListener("turbo:submit-end", this.handleSubmitEnd)
    this.unbindBodyListeners()
    if (this.timer) clearTimeout(this.timer)
    if (this.readyTimer) clearTimeout(this.readyTimer)
  }

  // data-action hook (may fire if Stimulus was bound before Lexxy initialized)
  editorReady() {
    this.markEditorReady()
  }

  markEditorReady() {
    if (this.editorReady) return

    this.editorReady = true
    // Re-read after Lexxy has mounted so empty-pre-upgrade snapshots don't win.
    this.serverSnapshot = this.snapshotFromDom()
    this.tryRestore()
  }

  queueSave() {
    if (this.restoring) return
    if (this.timer) clearTimeout(this.timer)
    this.timer = setTimeout(() => this.saveDraft(), this.debounceMsValue)
  }

  saveDraft() {
    const snapshot = this.snapshotFromDom()
    if (this.equalSnapshots(snapshot, this.serverSnapshot)) {
      // Nothing beyond what's already on the server — drop any stale draft.
      this.clearDraft({ silent: true })
      return
    }

    const payload = {
      savedAt: Date.now(),
      ...snapshot
    }

    try {
      window.localStorage.setItem(this.storageKey(), JSON.stringify(payload))
      this.showBanner("Draft saved in this browser", { ephemeral: true })
    } catch (_) {
      // Quota / private mode — ignore.
    }
  }

  tryRestore() {
    if (!this.editorReady && this.hasBodyTarget) {
      // Wait until Lexxy is actually mounted.
      return
    }

    const draft = this.readDraft()
    if (!draft) return

    const localNewer = draft.savedAt > this.serverUpdatedAtValue
    if (!localNewer) {
      // Server save is fresher — drop the stale browser draft.
      this.clearDraft({ silent: true })
      return
    }

    const draftSnapshot = this.snapshotFromDraft(draft)
    if (this.equalSnapshots(draftSnapshot, this.serverSnapshot)) {
      this.clearDraft({ silent: true })
      return
    }

    this.restoring = true
    this.applySnapshot(draftSnapshot)
    this.restoring = false
    this.showBanner("Restored unsaved draft from this browser", { offerRevert: true })
  }

  revertToServer(event) {
    event?.preventDefault()
    this.clearDraft({ silent: true })
    window.location.reload()
  }

  handleSubmitEnd(event) {
    if (event.detail?.success) {
      this.clearDraft({ silent: true })
      if (!this.postIdValue) this.clearNewDraftKey()
    }
  }

  clearDraft({ silent = false } = {}) {
    try {
      window.localStorage.removeItem(this.storageKey())
    } catch (_) {
      // Ignore.
    }
    if (!silent) this.hideBanner()
  }

  storageKey() {
    if (this.postIdValue > 0) return `marmalade-post-draft:${this.postIdValue}`
    return `marmalade-post-draft:new:${this.newDraftKey()}`
  }

  newDraftKey() {
    const key = "marmalade-post-draft-new-id"
    try {
      let id = window.sessionStorage.getItem(key)
      if (!id) {
        id = (window.crypto?.randomUUID?.() || `t${Date.now()}`)
        window.sessionStorage.setItem(key, id)
      }
      return id
    } catch (_) {
      return "anonymous"
    }
  }

  clearNewDraftKey() {
    try {
      window.sessionStorage.removeItem("marmalade-post-draft-new-id")
    } catch (_) {
      // Ignore.
    }
  }

  readDraft() {
    try {
      const raw = window.localStorage.getItem(this.storageKey())
      if (!raw) return null
      const parsed = JSON.parse(raw)
      if (!parsed || typeof parsed.savedAt !== "number") return null
      return parsed
    } catch (_) {
      return null
    }
  }

  snapshotFromDom() {
    return {
      title: this.hasTitleTarget ? this.titleTarget.value : "",
      slug: this.hasSlugTarget ? this.slugTarget.value : "",
      body: this.readBody(),
      status: this.hasStatusTarget ? this.statusTarget.value : "",
      publishedAt: this.hasPublishedAtTarget ? this.publishedAtTarget.value : "",
      publishedAtTime: this.hasPublishedAtTimeTarget ? this.publishedAtTimeTarget.value : "",
      seoTitle: this.hasSeoTitleTarget ? this.seoTitleTarget.value : "",
      seoDescription: this.hasSeoDescriptionTarget ? this.seoDescriptionTarget.value : "",
      canonicalUrl: this.hasCanonicalUrlTarget ? this.canonicalUrlTarget.value : "",
      excludeFromSitemap: this.hasExcludeFromSitemapTarget ? this.excludeFromSitemapTarget.checked : false
    }
  }

  snapshotFromDraft(draft) {
    return {
      title: draft.title ?? "",
      slug: draft.slug ?? "",
      body: draft.body ?? "",
      status: draft.status ?? "",
      publishedAt: draft.publishedAt ?? "",
      publishedAtTime: draft.publishedAtTime ?? "",
      seoTitle: draft.seoTitle ?? "",
      seoDescription: draft.seoDescription ?? "",
      canonicalUrl: draft.canonicalUrl ?? "",
      excludeFromSitemap: !!draft.excludeFromSitemap
    }
  }

  applySnapshot(snapshot) {
    if (this.hasTitleTarget) this.titleTarget.value = snapshot.title
    if (this.hasSlugTarget) this.slugTarget.value = snapshot.slug
    if (this.hasStatusTarget) {
      this.statusTarget.value = snapshot.status
      this.statusTarget.dispatchEvent(new Event("change", { bubbles: true }))
    }
    if (this.hasPublishedAtTarget) this.publishedAtTarget.value = snapshot.publishedAt
    if (this.hasPublishedAtTimeTarget) this.publishedAtTimeTarget.value = snapshot.publishedAtTime
    if (this.hasSeoTitleTarget) this.seoTitleTarget.value = snapshot.seoTitle
    if (this.hasSeoDescriptionTarget) this.seoDescriptionTarget.value = snapshot.seoDescription
    if (this.hasCanonicalUrlTarget) this.canonicalUrlTarget.value = snapshot.canonicalUrl
    if (this.hasExcludeFromSitemapTarget) this.excludeFromSitemapTarget.checked = snapshot.excludeFromSitemap
    this.writeBody(snapshot.body)
  }

  readBody() {
    if (!this.hasBodyTarget) return ""
    try {
      const value = this.bodyTarget.value
      if (value != null && value !== "") return value
    } catch (_) {
      // Fall through to contenteditable / attribute.
    }

    const content = this.bodyTarget.querySelector?.(".lexxy-editor__content, [contenteditable='true']")
    if (content?.innerHTML) return content.innerHTML

    return this.bodyTarget.getAttribute("value") || ""
  }

  writeBody(html) {
    if (!this.hasBodyTarget) return
    const next = html || "<p><br></p>"
    try {
      this.bodyTarget.value = next
    } catch (_) {
      this.bodyTarget.setAttribute("value", next)
      const content = this.bodyTarget.querySelector?.(".lexxy-editor__content, [contenteditable='true']")
      if (content) content.innerHTML = next
    }
  }

  bindBodyListeners() {
    if (!this.hasBodyTarget) return
    const body = this.bodyTarget
    body.addEventListener("lexxy:initialize", this.handleEditorReady)
    body.addEventListener("lexxy:change", this.handleEditorChange)
    // Native input from the contenteditable (bubbles) as a backup sync path.
    body.addEventListener("input", this.handleEditorChange)
  }

  unbindBodyListeners() {
    if (!this.hasBodyTarget) return
    const body = this.bodyTarget
    body.removeEventListener("lexxy:initialize", this.handleEditorReady)
    body.removeEventListener("lexxy:change", this.handleEditorChange)
    body.removeEventListener("input", this.handleEditorChange)
  }

  scheduleEditorReadyCheck() {
    const check = () => {
      if (this.editorReady) return

      if (this.hasBodyTarget && this.bodyTarget.hasAttribute("connected")) {
        this.markEditorReady()
        return
      }

      this.readyAttempts += 1
      if (this.readyAttempts < 30) {
        this.readyTimer = setTimeout(check, 50)
      }
    }

    requestAnimationFrame(check)
  }

  equalSnapshots(a, b) {
    return JSON.stringify(this.normalizeSnapshot(a)) === JSON.stringify(this.normalizeSnapshot(b))
  }

  normalizeSnapshot(snapshot) {
    return {
      title: (snapshot.title || "").trim(),
      slug: (snapshot.slug || "").trim(),
      body: this.normalizeHtml(snapshot.body || ""),
      status: snapshot.status || "",
      publishedAt: snapshot.publishedAt || "",
      publishedAtTime: snapshot.publishedAtTime || "",
      seoTitle: (snapshot.seoTitle || "").trim(),
      seoDescription: (snapshot.seoDescription || "").trim(),
      canonicalUrl: (snapshot.canonicalUrl || "").trim(),
      excludeFromSitemap: !!snapshot.excludeFromSitemap
    }
  }

  normalizeHtml(html) {
    return html
      .replace(/\s+/g, " ")
      .replace(/>\s+</g, "><")
      .replace(/<p><br><\/p>/gi, "")
      .trim()
  }

  showBanner(message, { ephemeral = false, offerRevert = false } = {}) {
    if (!this.hasStatusBannerTarget) return
    const banner = this.statusBannerTarget
    banner.hidden = false
    banner.replaceChildren()

    const text = document.createElement("span")
    text.textContent = message
    banner.appendChild(text)

    if (offerRevert) {
      const button = document.createElement("button")
      button.type = "button"
      button.className = "link-button draft-autosave-revert"
      button.textContent = "Use saved version instead"
      button.addEventListener("click", (event) => this.revertToServer(event))
      banner.appendChild(button)
    }

    if (this.bannerTimer) clearTimeout(this.bannerTimer)
    if (ephemeral) {
      this.bannerTimer = setTimeout(() => this.hideBanner(), 2200)
    }
  }

  hideBanner() {
    if (!this.hasStatusBannerTarget) return
    this.statusBannerTarget.hidden = true
    this.statusBannerTarget.replaceChildren()
  }
}
