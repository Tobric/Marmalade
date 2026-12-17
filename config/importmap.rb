# Pin npm packages by running ./bin/importmap

pin "application"
pin "admin"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin "controllers/application", to: "controllers/application.js"
pin "controllers/admin", to: "controllers/admin/index.js"
pin_all_from "app/javascript/controllers/admin", under: "controllers/admin"
pin "lexxy", to: "lexxy.min.js"
pin "@rails/activestorage", to: "activestorage.esm.js"
