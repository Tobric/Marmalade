require "application_system_test_case"

class FocusModeLayoutTest < ApplicationSystemTestCase
  setup do
    visit new_session_url
    fill_in "email_address", with: users(:one).email_address
    fill_in "password", with: "password"
    click_button "Sign in"
    assert_no_current_path new_session_path, wait: 5
  end

  test "lexxy toolbar stays visible in normal mode before focus" do
    visit new_admin_post_url
    assert_selector "lexxy-editor"
    assert_selector "lexxy-toolbar"

    # Clear any prior focus session and ensure we are not in focus.
    page.execute_script(<<~JS)
      try { sessionStorage.removeItem("marmalade-post-focus") } catch (e) {}
      document.body.classList.remove(
        "admin--focus",
        "admin--focus-toolbar-sticky"
      )
    JS

    visit new_admin_post_url
    assert_selector "lexxy-editor"
    assert_no_selector "body.admin--focus"
    assert_button "Focus mode"

    metrics = page.evaluate_script(<<~JS)
      (() => {
        const toolbar = document.querySelector("lexxy-toolbar")
        if (!toolbar) return { missing: true }
        const cs = getComputedStyle(toolbar)
        const rect = toolbar.getBoundingClientRect()
        return {
          missing: false,
          visibility: cs.visibility,
          opacity: cs.opacity,
          display: cs.display,
          height: Math.round(rect.height),
          transform: cs.transform
        }
      })()
    JS

    assert_equal false, metrics["missing"]
    assert_equal "visible", metrics["visibility"]
    assert_operator metrics["opacity"].to_f, :>, 0.9
    assert_operator metrics["height"], :>, 10
  end

  test "focus mode fills viewport with 700px writing column and MarkText chrome" do
    visit new_admin_post_url
    assert_selector "lexxy-editor"

    page.execute_script('try { sessionStorage.removeItem("marmalade-post-focus") } catch (e) {}')

    click_button "Focus mode"
    assert_selector "body.admin--focus"
    assert_button "Exit focus"
    assert_selector ".focus-chrome-burger"
    assert_selector ".focus-chrome-words"
    assert_no_selector ".focus-chrome-coach"
    assert_no_selector "body.admin--focus-coaching"

    metrics = page.evaluate_script(<<~JS)
      (() => {
        const body = document.body
        const editor = document.querySelector("lexxy-editor")
        const content = editor && editor.querySelector(".lexxy-editor__content")
        const toolbar = editor && editor.querySelector("lexxy-toolbar")
        const main = document.querySelector(".admin-main")
        const words = document.querySelector(".focus-chrome-words")
        const cs = (el) => el && getComputedStyle(el)
        const bodyCs = cs(body)
        const editorCs = cs(editor)
        const contentCs = cs(content)
        const toolbarCs = cs(toolbar)
        const mainCs = cs(main)
        return {
          bodyOverflow: bodyCs.overflow,
          mainMaxWidth: mainCs.maxWidth,
          mainPadding: mainCs.padding,
          editorWidth: Math.round(editor.getBoundingClientRect().width),
          editorHeight: Math.round(editor.getBoundingClientRect().height),
          viewportWidth: window.innerWidth,
          viewportHeight: window.innerHeight,
          editorOverflowY: editorCs.overflowY,
          contentMaxWidth: contentCs.maxWidth,
          contentWidth: content ? Math.round(content.getBoundingClientRect().width) : null,
          toolbarVisibility: toolbarCs.visibility,
          toolbarTransform: toolbarCs.transform,
          wordText: words ? words.textContent.trim() : null
        }
      })()
    JS

    assert_equal "hidden", metrics["bodyOverflow"]
    assert_includes %w[none 0px], metrics["mainMaxWidth"]
    assert_equal "0px", metrics["mainPadding"].to_s.split.first
    assert_in_delta metrics["viewportWidth"], metrics["editorWidth"], 2
    assert_in_delta metrics["viewportHeight"], metrics["editorHeight"], 2
    assert_includes %w[auto scroll overlay], metrics["editorOverflowY"]
    assert_equal "700px", metrics["contentMaxWidth"]
    assert metrics["contentWidth"] <= 700, "writing column wider than 700px: #{metrics.inspect}"
    assert_equal "hidden", metrics["toolbarVisibility"]
    refute_equal "none", metrics["toolbarTransform"]
    assert_match(/\d+ words?\z/, metrics["wordText"].to_s)

    # Hover must not reveal the toolbar — only burger click pins it.
    find(".focus-chrome-cluster").hover
    assert_no_selector "body.admin--focus-toolbar-sticky"
    assert_no_selector "body.admin--focus-toolbar-peek"
    hovered = page.evaluate_script(<<~JS)
      (() => {
        const toolbar = document.querySelector("lexxy-toolbar")
        const cs = getComputedStyle(toolbar)
        return { visibility: cs.visibility }
      })()
    JS
    assert_equal "hidden", hovered["visibility"]

    # Click burger pins the toolbar sticky.
    find(".focus-chrome-burger").click
    assert_selector "body.admin--focus-toolbar-sticky"
    sticky = page.evaluate_script(<<~JS)
      (() => {
        const toolbar = document.querySelector("lexxy-toolbar")
        const burger = document.querySelector(".focus-chrome-burger")
        const exitBtn = document.querySelector(".post-form-toolbar .button")
        const undo = toolbar.querySelector('button[name="undo"]')
        const cs = getComputedStyle(toolbar)
        const burgerRect = burger.getBoundingClientRect()
        const undoRect = undo ? undo.getBoundingClientRect() : null
        const exitRect = exitBtn ? exitBtn.getBoundingClientRect() : null
        const padLeft = parseFloat(cs.paddingLeft)
        const padRight = parseFloat(cs.paddingRight)
        return {
          visibility: cs.visibility,
          position: cs.position,
          pressed: burger.getAttribute("aria-pressed"),
          padLeft,
          padRight,
          burgerRight: burgerRect.right,
          undoLeft: undoRect ? undoRect.left : null,
          undoRight: undoRect ? undoRect.right : null,
          exitLeft: exitRect ? exitRect.left : null
        }
      })()
    JS
    assert_equal "visible", sticky["visibility"]
    assert_equal "sticky", sticky["position"]
    assert_equal "true", sticky["pressed"]
    assert_operator sticky["padLeft"], :>=, 100, "toolbar should clear burger: #{sticky.inspect}"
    assert_operator sticky["padRight"], :>=, 80, "toolbar should clear Exit focus: #{sticky.inspect}"
    if sticky["undoLeft"]
      assert_operator sticky["undoLeft"], :>, sticky["burgerRight"], "undo overlaps burger: #{sticky.inspect}"
    end
    if sticky["undoRight"] && sticky["exitLeft"]
      assert_operator sticky["undoRight"], :<, sticky["exitLeft"], "undo overlaps Exit: #{sticky.inspect}"
    end

    # Click again unpins.
    find(".focus-chrome-burger").click
    assert_no_selector "body.admin--focus-toolbar-sticky"

    # Exit focus restores a visible Lexxy toolbar in normal mode.
    click_button "Exit focus"
    assert_no_selector "body.admin--focus"
    restored = page.evaluate_script(<<~JS)
      (() => {
        const toolbar = document.querySelector("lexxy-toolbar")
        const cs = getComputedStyle(toolbar)
        const rect = toolbar.getBoundingClientRect()
        return {
          visibility: cs.visibility,
          height: Math.round(rect.height),
          transform: cs.transform
        }
      })()
    JS
    assert_equal "visible", restored["visibility"]
    assert_equal "none", restored["transform"]
    assert_operator restored["height"], :>, 10
  end
end
