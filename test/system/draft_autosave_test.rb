require "application_system_test_case"

class DraftAutosaveTest < ApplicationSystemTestCase
  setup do
    visit new_session_url
    fill_in "email_address", with: users(:one).email_address
    fill_in "password", with: "password"
    click_button "Sign in"
    assert_no_current_path new_session_path, wait: 5
  end

  test "new post body survives refresh after debounce" do
    visit new_admin_post_url
    assert_selector "lexxy-editor[data-draft-autosave-target='body']"

    fill_in "Title", with: "Autosave Probe"
    type_into_lexxy("Hello autosave body")

    # Wait past debounce (700ms) and confirm localStorage has body HTML
    sleep 1.2
    stored = page.evaluate_script(<<~JS)
      (() => {
        const keys = Object.keys(localStorage).filter(k => k.startsWith("marmalade-post-draft:"))
        return keys.map(k => ({ key: k, value: localStorage.getItem(k) }))
      })()
    JS
    assert stored.any?, "expected a localStorage draft key, got: #{stored.inspect}"
    body_html = stored.map { |row| JSON.parse(row["value"])["body"] }.join
    assert_includes body_html, "Hello autosave body", "localStorage body missing typed text: #{stored.inspect}"

    visit current_path
    assert_selector "lexxy-editor"
    wait_for_lexxy
    assert_selector ".draft-autosave-status", visible: true, text: /Restored unsaved draft/, wait: 5
    assert_lexxy_includes "Hello autosave body"
  end

  test "edit post body survives refresh after debounce" do
    post_record = Post.create!(title: "Existing", slug: "existing-autosave", body: "<p>Server body</p>", status: "draft")
    visit edit_admin_post_url(post_record)
    assert_selector "lexxy-editor"

    type_into_lexxy(" Edited draft")
    sleep 1.2

    stored = page.evaluate_script("localStorage.getItem('marmalade-post-draft:#{post_record.id}')")
    assert stored.present?, "expected edit draft in localStorage"
    assert_includes JSON.parse(stored)["body"], "Edited draft"

    visit edit_admin_post_url(post_record)
    wait_for_lexxy
    assert_selector ".draft-autosave-status", visible: true, text: /Restored unsaved draft/, wait: 5
    assert_lexxy_includes "Edited draft"
  end

  private
    def type_into_lexxy(text)
      wait_for_lexxy
      find("lexxy-editor .lexxy-editor__content, lexxy-editor [contenteditable='true']", match: :first).click
      page.send_keys(text)
    end

    def wait_for_lexxy
      assert_selector "lexxy-editor[connected], lexxy-editor .lexxy-editor__content", wait: 5
      sleep 0.3
    end

    def assert_lexxy_includes(text)
      content = nil
      Timeout.timeout(5) do
        loop do
          content = page.evaluate_script(<<~JS)
            (() => {
              const editor = document.querySelector("lexxy-editor")
              if (!editor) return ""
              try { return editor.value || "" } catch (e) { return editor.innerText || "" }
            })()
          JS
          break if content.include?(text)
          sleep 0.1
        end
      end
      assert_includes content, text, "Lexxy editor missing expected text after restore"
    end
end
