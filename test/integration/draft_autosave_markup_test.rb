require "test_helper"

class DraftAutosaveMarkupTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as(users(:one))
  end

  test "new post form wires draft autosave onto lexxy editor" do
    get new_admin_post_url
    assert_response :success

    assert_select "form.post-form[data-controller~='draft-autosave']"
    assert_select "lexxy-editor[data-draft-autosave-target='body']"
    assert_select "lexxy-editor[data-controller~='lexxy-image-alt']"
    assert_select "lexxy-editor[headings=?]", '["h1","h2","h3","h4","h5","h6"]'
    assert_match(/lexxy:change-&gt;draft-autosave#queueSave/, response.body)
    assert_match(/lexxy:initialize-&gt;draft-autosave#editorReady/, response.body)
  end

  test "edit post form keys draft autosave by post id" do
    post_record = Post.create!(title: "Draft Key", slug: "draft-key", body: "<p>Hi</p>", status: "draft")
    get edit_admin_post_url(post_record)
    assert_response :success
    assert_select "form.post-form[data-draft-autosave-post-id-value=?]", post_record.id.to_s
    assert_select "lexxy-editor[data-draft-autosave-target='body']"
  end
end
