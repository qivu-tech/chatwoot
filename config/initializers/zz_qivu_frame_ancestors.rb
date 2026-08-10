# frozen_string_literal: true

# Allows the Qivu partner portal to embed the agent dashboard. Website widget
# responses remain untouched because they are intentionally embedded by third
# party sites.
module Qivu
  class FrameAncestors
    WIDGET_PATH = %r{\A/(widget|api/v\d+/widget|packs/js/sdk)}

    def initialize(app)
      @app = app
    end

    def call(env)
      status, headers, body = @app.call(env)
      unless env['PATH_INFO'].to_s.match?(WIDGET_PATH)
        headers.delete_if { |key, _| key.casecmp?('x-frame-options') }
        parent_origin = ENV.fetch('QIVU_PARENT_ORIGIN', 'https://parceiro.qivu.com.br')
        headers['Content-Security-Policy'] = "frame-ancestors 'self' #{parent_origin}"
      end
      [status, headers, body]
    end
  end
end

Rails.application.config.middleware.insert_before(0, Qivu::FrameAncestors)
