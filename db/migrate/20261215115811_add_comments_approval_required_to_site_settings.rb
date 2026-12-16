class AddCommentsApprovalRequiredToSiteSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :site_settings, :comments_approval_required, :boolean, null: false, default: true
  end
end
