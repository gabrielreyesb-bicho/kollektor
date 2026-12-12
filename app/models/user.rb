class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable,
         :omniauthable, omniauth_providers: [:google_oauth2]

  # Relationships
  has_many :albums, dependent: :destroy
  has_many :authors, dependent: :destroy
  has_many :genres, dependent: :destroy
  has_many :series, dependent: :destroy
  has_many :notifications, dependent: :destroy

  # ¿Hay credenciales de Google configuradas en este entorno?
  def self.google_login_enabled?
    ENV['GOOGLE_CLIENT_ID'].present? && ENV['GOOGLE_CLIENT_SECRET'].present?
  end

  # Busca la cuenta de Kollektor que corresponde a un login de Google.
  # Solo entra quien YA tiene cuenta: no se crean usuarios nuevos, para que
  # cualquier persona con una cuenta de Google no pueda abrirse una aquí.
  # Se exige que Google haya verificado el correo.
  def self.from_google(auth)
    email = auth&.info&.email.to_s.strip.downcase
    return nil if email.blank? || !auth.info.email_verified

    find_by(email: email)
  end
end
