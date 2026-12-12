require "test_helper"

class OmniauthCallbacksControllerTest < ActionDispatch::IntegrationTest
  setup do
    OmniAuth.config.test_mode = true
    @user = users(:one)
  end

  teardown do
    OmniAuth.config.mock_auth[:google_oauth2] = nil
    OmniAuth.config.test_mode = false
  end

  test "entra con Google si el correo ya tiene cuenta" do
    mock_google(email: @user.email)

    login_with_google

    assert_redirected_to music_url
    get albums_url
    assert_response :success
  end

  test "el correo de Google se compara sin distinguir mayúsculas" do
    mock_google(email: @user.email.upcase)

    login_with_google

    assert_redirected_to music_url
  end

  test "un correo sin cuenta no entra ni crea usuario" do
    mock_google(email: "stranger@example.com")

    assert_no_difference "User.count" do
      login_with_google
    end

    assert_redirected_to new_user_session_url
    get albums_url
    assert_redirected_to new_user_session_url
  end

  test "un correo no verificado por Google no entra" do
    mock_google(email: @user.email, verified: false)

    login_with_google

    assert_redirected_to new_user_session_url
  end

  test "si Google falla, regresa al login con aviso" do
    OmniAuth.config.mock_auth[:google_oauth2] = :invalid_credentials

    silence_omniauth { login_with_google }

    assert_redirected_to new_user_session_url
    assert_match "No se pudo iniciar sesión con Google", flash[:alert]
  end

  test "el botón de Google solo aparece si hay credenciales" do
    # Se fijan a mano: el .env local puede traer o no las credenciales reales
    with_google_credentials(nil, nil) do
      get new_user_session_url
      assert_no_match "Continuar con Google", response.body
    end

    with_google_credentials("id", "secret") do
      get new_user_session_url
      assert_match "Continuar con Google", response.body
    end
  end

  private

  def mock_google(email:, verified: true)
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: "google_oauth2",
      uid: "123456",
      info: { email: email, email_verified: verified }
    )
  end

  def login_with_google
    post user_google_oauth2_omniauth_authorize_url
    follow_redirect!
  end

  def silence_omniauth
    previous = OmniAuth.config.logger
    OmniAuth.config.logger = Logger.new(IO::NULL)
    yield
  ensure
    OmniAuth.config.logger = previous
  end

  def with_google_credentials(id, secret)
    previous = ENV.to_h.slice("GOOGLE_CLIENT_ID", "GOOGLE_CLIENT_SECRET")
    ENV["GOOGLE_CLIENT_ID"] = id
    ENV["GOOGLE_CLIENT_SECRET"] = secret
    yield
  ensure
    ENV["GOOGLE_CLIENT_ID"] = previous["GOOGLE_CLIENT_ID"]
    ENV["GOOGLE_CLIENT_SECRET"] = previous["GOOGLE_CLIENT_SECRET"]
  end
end
