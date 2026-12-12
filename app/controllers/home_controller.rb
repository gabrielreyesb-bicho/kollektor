class HomeController < ApplicationController
  skip_before_action :authenticate_user!, only: [:index]
  before_action :check_daily_mood
  include MusicSidebarData

  def index
    unless user_signed_in?
      redirect_to new_user_session_path and return
    end

    redirect_to music_path
  end

  def albums
    # Legacy route - redirect to music collection
    redirect_to music_path
  end

  def get_lucky
    @recommended_albums = if Genre.exists?
      # `ids` llega cuando el modal se restaura tras una recarga (p. ej. al
      # volver de otra app en el teléfono): se muestran las mismas sugerencias.
      # Si ya no queda ninguna, se hace una tirada nueva.
      remembered_recommendations.presence || get_random_recommendations
    else
      []
    end
    @random_selection = true
    @title = "Random Suggestions"
  end

  private

  def check_daily_mood
    @show_mood_prompt = false
    last_visit = cookies[:last_mood_check]
    
    if last_visit.nil? || Time.parse(last_visit).to_date != Time.current.to_date
      @show_mood_prompt = true
      cookies[:last_mood_check] = Time.current
    end
  end

  def remembered_recommendations
    ids = params[:ids].to_s.split(",").map(&:to_i).reject(&:zero?).first(8)
    return [] if ids.empty?

    current_user.albums.suggestable.where(id: ids)
                .includes(:author, :genre).with_attached_cover_image
                .sort_by { |album| ids.index(album.id) }
  end

  def get_random_recommendations
    # "Another suggestion" manda los autores que ya están en pantalla
    skip = params[:skip_authors].to_s.split(",")
    current_user.albums.random_suggestions(except_author_ids: skip)
  end

  def get_title
    return "Welcome" unless user_signed_in?
    
    if params[:album_id].present?
      current_user.albums.find(params[:album_id]).name
    elsif params[:author_id].present?
      author_name = current_user.authors.find(params[:author_id]).name
      genre_name = Genre.find(params[:genre_id]).name if params[:genre_id].present?
      genre_name ? "#{author_name}'s Albums (#{genre_name})" : "#{author_name}'s Albums"
    elsif params[:genre_id].present?
      "#{Genre.find(params[:genre_id]).name} Albums"
    else
      "Recently Added"
    end
  end
end 