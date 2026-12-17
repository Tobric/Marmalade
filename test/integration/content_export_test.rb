require "test_helper"
require "zip"

class ContentExportIntegrationTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as(users(:one))
    Post.create!(
      title: "Ship It",
      slug: "ship-it",
      body: "<p>Ready.</p>",
      status: "draft"
    )
  end

  test "admin can download export zip" do
    get admin_export_path
    assert_response :success
    assert_equal "application/zip", response.media_type
    assert_match(/marmalade-export-.*\.zip/, response.headers["Content-Disposition"])

    names = []
    Zip::InputStream.open(StringIO.new(response.body)) do |zip|
      while (entry = zip.get_next_entry)
        names << entry.name
      end
    end

    assert_includes names, "posts/ship-it.html"
    assert_includes names, "manifest.json"
  end

  test "export requires authentication" do
    sign_out
    get admin_export_path
    assert_redirected_to new_session_path
  end
end
