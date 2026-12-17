import { application } from "controllers/application"
import { eagerLoadControllersFrom } from "@hotwired/stimulus-loading"

// Pin path is controllers/admin/* → Stimulus identifiers stay unprefixed (focus-mode, etc.).
eagerLoadControllersFrom("controllers/admin", application)
