require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @owner = users(:one)
    @album = albums(:one)
  end

  test "Get Lucky exige sesión" do
    get get_lucky_url

    assert_redirected_to new_user_session_url
  end

  test "Get Lucky solo sugiere álbumes tuyos" do
    sign_in @owner

    get get_lucky_url

    assert_response :success
    assert_equal [@album], assigns_recommended
  end

  test "Get Lucky no sugiere álbumes descartados" do
    other = create_album("Still Suggested")
    @album.dismiss!
    sign_in @owner

    get get_lucky_url

    assert_response :success
    assert_equal [other], assigns_recommended
    assert_no_match(/lucky_album_#{@album.id}"/, response.body)
  end

  test "Get Lucky sugiere como máximo 4 álbumes" do
    10.times { |i| create_album("Extra #{i}") }
    sign_in @owner

    get get_lucky_url

    assert_response :success
    assert_equal 4, response.body.scan(/id="lucky_album_\d+"/).size
  end

  test "cada sugerencia trae botón de descartar y de borrar" do
    sign_in @owner

    get get_lucky_url

    assert_response :success
    assert_match %r{action="#{Regexp.escape(dismiss_album_path(@album))}"}, response.body
    assert_match %r{action="#{Regexp.escape(album_path(@album))}"}, response.body
    assert_match "bi-trash", response.body
    # El borrado pide confirmación; descartar no, porque es reversible
    assert_match "data-turbo-confirm", response.body
  end

  test "el modal trae el botón de otra sugerencia junto al de cerrar" do
    sign_in @owner

    get music_url

    assert_response :success
    assert_match "click->get-lucky-modal#another", response.body
  end

  test "cada sugerencia expone su autor para poder evitarlo en la siguiente tirada" do
    sign_in @owner

    get get_lucky_url

    assert_response :success
    assert_match %r{id="lucky_album_#{@album.id}"[^>]*data-author-id="#{@album.author_id}"}, response.body
    assert_no_match "Another suggestion", response.body
  end

  test "otra sugerencia cambia de autor cuando hay más de uno" do
    other = Author.create!(name: "Author B", genre: genres(:one),
                           country: countries(:mexico), user: @owner)
    theirs = @owner.albums.create!(name: "B only", year: 1990, likes_count: 9,
                                   genre: genres(:one), author: other)
    sign_in @owner

    get get_lucky_url(skip_authors: @album.author_id)

    assert_response :success
    assert_equal [theirs], assigns_recommended
  end

  # --- restaurar el modal tras una recarga -----------------------------------

  test "con ids, Get Lucky muestra esas mismas sugerencias y en ese orden" do
    second = create_album("Second")
    third  = create_album("Third")
    sign_in @owner

    get get_lucky_url(ids: "#{third.id},#{@album.id}")

    assert_response :success
    assert_equal [third, @album], assigns_recommended
    assert_not_includes assigns_recommended, second
  end

  test "con ids, no muestra álbumes ajenos ni descartados" do
    dropped = create_album("Dropped")
    dropped.dismiss!
    sign_in @owner

    get get_lucky_url(ids: "#{albums(:two).id},#{dropped.id},#{@album.id}")

    assert_response :success
    assert_equal [@album], assigns_recommended
  end

  test "con ids que ya no existen, hace una tirada nueva" do
    sign_in @owner

    get get_lucky_url(ids: "999999,abc")

    assert_response :success
    assert_equal [@album], assigns_recommended
  end

  test "los enlaces a la ficha del álbum salen del turbo-frame" do
    sign_in @owner

    get get_lucky_url

    assert_response :success
    links = response.body.scan(%r{<a[^>]*href="#{Regexp.escape(album_path(@album))}"[^>]*>})
    assert_equal 2, links.size
    links.each { |link| assert_match 'data-turbo-frame="_top"', link }
  end

  test "si descartas todo, Get Lucky no sugiere nada" do
    @owner.albums.find_each(&:dismiss!)
    sign_in @owner

    get get_lucky_url

    assert_response :success
    assert_empty assigns_recommended
    assert_match "No albums found", response.body
  end

  private

  def assigns_recommended
    @controller.view_assigns["recommended_albums"]
  end

  def create_album(name)
    @owner.albums.create!(name: name, year: 1990,
                          genre: genres(:one), author: authors(:one))
  end
end
