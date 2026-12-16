module Admin
  class ExportsController < BaseController
    def show
      export = ContentExport.new
      buffer = export.call

      send_data buffer.string,
        filename: export.filename,
        type: "application/zip",
        disposition: "attachment"
    end
  end
end
