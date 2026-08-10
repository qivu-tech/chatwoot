class DashboardController < ActionController::Base
  include SwitchLocale

  GLOBAL_CONFIG_KEYS = %w[
    LOGO
    LOGO_DARK
    LOGO_THUMBNAIL
    INSTALLATION_NAME
    WIDGET_BRAND_URL
    TERMS_URL
    BRAND_URL
    BRAND_NAME
    PRIVACY_URL
    DISPLAY_MANIFEST
    CREATE_NEW_ACCOUNT_FROM_DASHBOARD
    CHATWOOT_INBOX_TOKEN
    API_CHANNEL_NAME
    API_CHANNEL_THUMBNAIL
    CLOUD_ANALYTICS_TOKEN
    DIRECT_UPLOADS_ENABLED
    MAXIMUM_FILE_UPLOAD_SIZE
    HCAPTCHA_SITE_KEY
    LOGOUT_REDIRECT_LINK
    DISABLE_USER_PROFILE_UPDATE
    DEPLOYMENT_ENV
    INSTALLATION_PRICING_PLAN
  ].freeze

  before_action :set_application_pack
  before_action :set_global_config
  before_action :set_dashboard_scripts
  around_action :switch_locale
  before_action :ensure_installation_onboarding, only: [:index]
  before_action :render_hc_if_custom_domain, only: [:index]
  before_action :ensure_html_format
  layout 'vueapp'

  def index; end

  private

  def ensure_html_format
    render json: { error: 'Please use API routes instead of dashboard routes for JSON requests' }, status: :not_acceptable if request.format.json?
  end

  def set_global_config
    @global_config = GlobalConfig.get(*GLOBAL_CONFIG_KEYS)
                                 .merge(qivu_branding_config)
                                 .merge(app_config)
  end

  # The upstream configuration loader gives database values precedence over
  # environment variables. That is useful for a regular self-hosted install,
  # but it makes a previously bootstrapped instance keep rendering Chatwoot's
  # name and assets even after the deployment is configured as white-label.
  #
  # The Qivu image opts into an infrastructure-owned global fallback. Account
  # branding still wins inside the authenticated dashboard; this only ensures
  # that login/bootstrap HTML never exposes the upstream product.
  def qivu_branding_config
    return {} unless qivu_white_label?

    {
      'INSTALLATION_NAME' => ENV.fetch('INSTALLATION_NAME', 'Qivu'),
      'BRAND_NAME' => ENV.fetch('BRAND_NAME', 'Qivu'),
      'BRAND_URL' => ENV.fetch('BRAND_URL', 'https://qivu.com.br'),
      'WIDGET_BRAND_URL' => ENV.fetch('WIDGET_BRAND_URL', 'https://qivu.com.br'),
      'TERMS_URL' => ENV.fetch('TERMS_URL', 'https://qivu.com.br'),
      'PRIVACY_URL' => ENV.fetch('PRIVACY_URL', 'https://qivu.com.br'),
      'LOGO' => ENV.fetch('LOGO', '/brand-assets/logo.svg'),
      'LOGO_DARK' => ENV.fetch('LOGO_DARK', '/brand-assets/logo_dark.svg'),
      'LOGO_THUMBNAIL' => ENV.fetch('LOGO_THUMBNAIL', '/brand-assets/logo_thumbnail.svg'),
      'QIVU_PARENT_ORIGIN' => ENV.fetch('QIVU_PARENT_ORIGIN', 'https://parceiro.qivu.com.br'),
      'DISPLAY_MANIFEST' => false
    }
  end

  def set_dashboard_scripts
    @dashboard_scripts = sensitive_path? ? nil : GlobalConfig.get_value('DASHBOARD_SCRIPTS')
  end

  def ensure_installation_onboarding
    redirect_to '/installation/onboarding' if ::Redis::Alfred.get(::Redis::Alfred::CHATWOOT_INSTALLATION_ONBOARDING)
  end

  def render_hc_if_custom_domain
    domain = request.host
    return if domain == URI.parse(ENV.fetch('FRONTEND_URL', '')).host

    @portal = Portal.find_by(custom_domain: domain)
    return unless @portal

    @locale = @portal.default_locale
    render 'public/api/v1/portals/show', layout: 'portal', portal: @portal and return
  end

  def app_config
    {
      APP_VERSION: Chatwoot.config[:version],
      VAPID_PUBLIC_KEY: VapidService.public_key,
      ENABLE_ACCOUNT_SIGNUP: GlobalConfigService.load('ENABLE_ACCOUNT_SIGNUP', 'false'),
      FB_APP_ID: GlobalConfigService.load('FB_APP_ID', ''),
      INSTAGRAM_APP_ID: GlobalConfigService.load('INSTAGRAM_APP_ID', ''),
      TIKTOK_APP_ID: GlobalConfigService.load('TIKTOK_APP_ID', ''),
      FACEBOOK_API_VERSION: GlobalConfigService.load('FACEBOOK_API_VERSION', 'v18.0'),
      WHATSAPP_APP_ID: GlobalConfigService.load('WHATSAPP_APP_ID', ''),
      WHATSAPP_CONFIGURATION_ID: GlobalConfigService.load('WHATSAPP_CONFIGURATION_ID', ''),
      # The upstream image includes the Enterprise code, which makes
      # ChatwootApp.enterprise? true even when no Enterprise plan is enabled.
      # In Qivu's embedded self-hosted mode that flag makes the dashboard call
      # Cloud-only endpoints (for example /enterprise/.../limits), producing a
      # stream of expected 404s in every client. Advertise the capabilities
      # actually available to white-label tenants instead.
      IS_ENTERPRISE: qivu_white_label? ? false : ChatwootApp.enterprise?,
      AZURE_APP_ID: GlobalConfigService.load('AZURE_APP_ID', ''),
      GIT_SHA: GIT_HASH,
      ALLOWED_LOGIN_METHODS: allowed_login_methods,
      ACTIVE_PLATFORM_BANNERS: active_platform_banners
    }
  end

  def active_platform_banners
    return [] unless ChatwootApp.chatwoot_cloud?

    PlatformBanner.active.order(created_at: :desc).as_json(only: %i[id banner_message banner_type updated_at])
  end

  def qivu_white_label?
    ENV['QIVU_WHITE_LABEL'] == 'true'
  end

  def allowed_login_methods
    methods = ['email']
    methods << 'google_oauth' if GlobalConfigService.load('ENABLE_GOOGLE_OAUTH_LOGIN', 'true').to_s != 'false'
    methods << 'saml' if ChatwootHub.pricing_plan != 'community' && GlobalConfigService.load('ENABLE_SAML_SSO_LOGIN', 'true').to_s != 'false'
    methods
  end

  def set_application_pack
    @application_pack = if request.path.include?('/auth') || request.path.include?('/login')
                          'v3app'
                        else
                          'dashboard'
                        end
  end

  def sensitive_path?
    # dont load dashboard scripts on sensitive paths like password reset
    sensitive_paths = [edit_user_password_path].freeze

    # remove app prefix
    current_path = request.path.gsub(%r{^/app}, '')

    sensitive_paths.include?(current_path)
  end
end
