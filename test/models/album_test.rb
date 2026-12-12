require "test_helper"

class AlbumTest < ActiveSupport::TestCase
  setup do
    @user  = users(:one)
    @album = albums(:one)
  end

  # --- descartar / restaurar -------------------------------------------------

  test "un álbum recién creado es sugerible" do
    assert_not @album.dismissed?
    assert_includes Album.suggestable, @album
  end

  test "dismiss! saca el álbum de las sugerencias pero lo deja en la colección" do
    @album.dismiss!

    assert @album.dismissed?
    assert_not_nil @album.dismissed_at
    assert Album.exists?(@album.id), "descartar no debe borrar el álbum"
    assert_includes @user.albums, @album, "debe seguir en la colección del usuario"
    assert_not_includes Album.suggestable, @album
  end

  test "restore! devuelve el álbum a las sugerencias" do
    @album.dismiss!
    @album.restore!

    assert_not @album.dismissed?
    assert_nil @album.dismissed_at
    assert_includes Album.suggestable, @album
  end

  test "suggestable solo excluye los descartados" do
    keeper = create_album(name: "Keeper", likes: 0)
    dropped = create_album(name: "Dropped", likes: 0)
    dropped.dismiss!

    suggestable = @user.albums.suggestable

    assert_includes suggestable, keeper
    assert_not_includes suggestable, dropped
  end

  # --- orden de sugerencias --------------------------------------------------

  test "suggestions_order prioriza los álbumes con menos likes" do
    listened_a_lot = create_album(name: "Heard Often", likes: 12)
    listened_once  = create_album(name: "Heard Once",  likes: 1)
    never_heard    = create_album(name: "Never Heard", likes: 0)

    order = @user.albums.where(id: [listened_a_lot.id, listened_once.id, never_heard.id])
                 .suggestions_order.to_a

    assert_equal [never_heard, listened_once, listened_a_lot], order
  end

  test "suggestions_order no repite siempre el mismo álbum a igualdad de likes" do
    20.times { |i| create_album(name: "Tied #{i}", likes: 0) }
    scope = @user.albums.suggestable.suggestions_order.limit(1)

    # Sin `uncached` esto siempre devolvería el mismo id: el RANDOM() viaja
    # dentro del SQL, así que el query cache lo trata como la misma consulta.
    # En producción no pasa — cada request estrena cache y Get Lucky consulta
    # una sola vez.
    firsts = Album.uncached { 15.times.map { scope.reload.first.id }.uniq }

    assert_operator firsts.size, :>, 1,
      "con 20 álbumes empatados en likes, 15 tiradas no deberían dar siempre el mismo"
  end

  # --- sugerencias por autor -------------------------------------------------

  test "random_suggestions da 4 álbumes de un solo autor cuando le alcanzan" do
    5.times { |i| create_album(name: "One #{i}", likes: 0) }
    other = create_author("Author B")
    5.times { |i| create_album(name: "B #{i}", likes: 0, author: other) }

    Album.uncached do
      10.times do
        picks = @user.albums.random_suggestions
        assert_equal 4, picks.size
        assert_equal 1, picks.map(&:author_id).uniq.size
      end
    end
  end

  test "random_suggestions completa con otro autor del mismo género" do
    @album.dismiss!
    short = create_author("Short Catalog")
    2.times { |i| create_album(name: "Short #{i}", likes: 0, author: short) }
    filler = create_author("Filler")
    5.times { |i| create_album(name: "Filler #{i}", likes: 5, author: filler) }

    picks = @user.albums.random_suggestions

    assert_equal 4, picks.size
    assert_equal [short.id, short.id, filler.id, filler.id], picks.map(&:author_id)
  end

  test "random_suggestions no completa con autores de otro género" do
    @album.dismiss!
    short = create_author("Short Catalog")
    2.times { |i| create_album(name: "Short #{i}", likes: 0, author: short) }
    metal = Genre.create!(name: "Metal", user: @user, collection_type: collection_types(:music))
    outsider = create_author("Outsider", genre: metal)
    5.times { |i| create_album(name: "Metal #{i}", likes: 5, author: outsider, genre: metal) }

    picks = @user.albums.random_suggestions

    assert_equal 2, picks.size
    assert_equal [short.id], picks.map(&:author_id).uniq
  end

  test "random_suggestions no incluye álbumes descartados ni de otro usuario" do
    dropped = create_album(name: "Dropped", likes: 0)
    dropped.dismiss!

    picks = @user.albums.random_suggestions

    assert_equal [@album], picks
  end

  test "random_suggestions puede evitar los autores que ya se mostraron" do
    other = create_author("Author B")
    create_album(name: "B only", likes: 9, author: other)

    picks = @user.albums.random_suggestions(except_author_ids: [authors(:one).id])

    assert_equal [other.id], picks.map(&:author_id)
  end

  test "random_suggestions ignora la exclusión si dejaría la tirada vacía" do
    picks = @user.albums.random_suggestions(except_author_ids: [authors(:one).id])

    assert_equal [@album], picks
  end

  private

  def create_album(name:, likes:, author: authors(:one), genre: genres(:one))
    @user.albums.create!(name: name, year: 1990, likes_count: likes,
                         genre: genre, author: author)
  end

  def create_author(name, genre: genres(:one))
    Author.create!(name: name, genre: genre, country: countries(:mexico), user: @user)
  end
end
