class ErrorsController < ApplicationController
  include LiquidRendering

  allow_unauthenticated_access

  def not_found
    render_liquid_not_found
  end
end
