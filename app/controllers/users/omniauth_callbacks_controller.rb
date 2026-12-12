class Users::OmniauthCallbacksController < Devise::OmniauthCallbacksController
  include Devise::Controllers::Rememberable

  def google_oauth2
    user = User.from_google(request.env["omniauth.auth"])

    if user
      # Igual que marcar "Mantener sesión iniciada" en el login con contraseña
      remember_me(user)
      sign_in_and_redirect user, event: :authentication
    else
      redirect_to new_user_session_path,
                  alert: "Esa cuenta de Google no tiene acceso a Kollektor."
    end
  end

  def failure
    redirect_to new_user_session_path,
                alert: "No se pudo iniciar sesión con Google. Intenta de nuevo."
  end
end
