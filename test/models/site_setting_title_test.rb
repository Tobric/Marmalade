require "test_helper"

class SiteSettingTitleTest < ActiveSupport::TestCase
  setup do
    @settings = SiteSetting.current
    @settings.update!(name: "Marmalade Brand", title: "", meta_description: "", description: "A quiet place.")
  end

  test "effective_title falls back to name when title blank" do
    assert_equal "", @settings.title
    assert_equal "Marmalade Brand", @settings.effective_title
  end

  test "effective_title uses title when set" do
    @settings.update!(title: "Marmalade Docs")
    assert_equal "Marmalade Docs", @settings.effective_title
  end

  test "document_title_for_home uses effective title" do
    assert_equal "Marmalade Brand", @settings.document_title_for_home

    @settings.update!(title: "Home Docs")
    assert_equal "Home Docs", @settings.document_title_for_home
  end

  test "document_title_for_post uses SEO title and site name suffix" do
    post = Post.create!(
      title: "Hello World",
      slug: "hello-world",
      body_markdown: "Hi",
      status: "draft",
      seo_title: ""
    )

    assert_equal "Hello World — Marmalade Brand", @settings.document_title_for_post(post)

    post.update!(seo_title: "Custom SEO")
    @settings.update!(title: "Site Docs", name: "Brand Name")
    assert_equal "Custom SEO — Brand Name", @settings.document_title_for_post(post)
  end

  test "effective_meta_description uses setting then tagline" do
    assert_equal "A quiet place.", @settings.effective_meta_description

    @settings.update!(meta_description: "Home SEO blurb")
    assert_equal "Home SEO blurb", @settings.effective_meta_description
  end
end
