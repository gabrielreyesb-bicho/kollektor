import { Controller } from "@hotwired/stimulus"

// Modal de sugerencias "Get Lucky".
//
// En móvil, cambiar de app (p. ej. a Qobuz para buscar el álbum) y volver suele
// recargar la página, y con ella se perdía el modal. Por eso se recuerda qué
// álbumes estaban en pantalla y, al recargar, el modal se reabre con los mismos.
//
// Una versión anterior hacía esto guardando el HTML del modal y llegó a dejar
// la app atascada. Las reglas que lo evitan ahora:
//   - Solo se guardan los ids; el contenido se vuelve a pedir al servidor, así
//     que nunca se restaura HTML viejo (tokens CSRF vencidos, likes atrasados).
//   - La cabecera con la X viene del layout, no de lo guardado: aunque la carga
//     falle, el modal siempre se puede cerrar (X, Escape o clic en el fondo).
//   - El recuerdo se borra al cerrar, al navegar a otra página de la app y
//     cuando pasa MAX_AGE_MS, así que no reaparece por sorpresa.
const STORAGE_KEY = "getLuckySuggestions"
const MAX_AGE_MS = 3 * 60 * 60 * 1000

export default class extends Controller {
  static targets = ["modal", "frame", "suggestions", "emptyMessage"]

  connect() {
    this.onKeydown = this.closeOnEscape.bind(this)
    document.addEventListener("keydown", this.onKeydown)

    // Borrar o descartar un álbum llega por Turbo Stream, que no dispara
    // turbo:frame-load; sin esto el mensaje de "no quedan sugerencias" nunca
    // aparecería.
    this.onStreamRender = () => requestAnimationFrame(() => this.updateEmptyState())
    document.addEventListener("turbo:before-stream-render", this.onStreamRender)

    // Recordar lo que hay en pantalla cada vez que llega una tirada
    this.onFrameLoad = () => this.remember()
    this.frameTarget.addEventListener("turbo:frame-load", this.onFrameLoad)

    // Navegar a otra página de la app es salir a propósito: no reabrir después
    this.onVisit = () => this.forget()
    document.addEventListener("turbo:before-visit", this.onVisit)

    // Restos de la versión anterior: si quedó estado guardado de una sesión
    // previa, tirarlo para que nadie herede un modal atascado.
    this.clearLegacyState()

    this.restore()
  }

  disconnect() {
    document.removeEventListener("keydown", this.onKeydown)
    document.removeEventListener("turbo:before-stream-render", this.onStreamRender)
    document.removeEventListener("turbo:before-visit", this.onVisit)
    this.frameTarget.removeEventListener("turbo:frame-load", this.onFrameLoad)
    document.body.style.overflow = ""
  }

  open() {
    // Reset del src para forzar una tirada nueva en cada apertura
    this.frameTarget.src = this.frameTarget.dataset.src
    this.show()
  }

  // Otra tirada sin cerrar el modal, evitando los autores que ya se ven
  another() {
    const authors = Array.from(this.frameTarget.querySelectorAll(".lucky-suggestion"))
      .map((el) => el.dataset.authorId)
      .filter((id, i, all) => /^\d+$/.test(id || "") && all.indexOf(id) === i)

    const query = authors.length ? `?skip_authors=${authors.join(",")}` : ""
    this.frameTarget.src = `${this.frameTarget.dataset.src}${query}`
  }

  close() {
    this.modalTarget.classList.remove("show")
    document.body.style.overflow = ""
    this.frameTarget.src = ""
    this.forget()
  }

  show() {
    this.modalTarget.classList.add("show")
    document.body.style.overflow = "hidden"
  }

  get isOpen() {
    return this.modalTarget.classList.contains("show")
  }

  closeOnBackdrop(event) {
    if (event.target === this.modalTarget) {
      this.close()
    }
  }

  closeOnEscape(event) {
    if (event.key === "Escape" && this.modalTarget.classList.contains("show")) {
      this.close()
    }
  }

  // Quitar todas las sugerencias dejaría el modal en blanco
  updateEmptyState() {
    if (!this.hasEmptyMessageTarget || !this.hasSuggestionsTarget) return

    const empty = this.suggestionsTarget.querySelectorAll(".lucky-suggestion").length === 0
    this.emptyMessageTarget.classList.toggle("d-none", !empty)

    // Un álbum descartado o borrado tampoco debe volver al restaurar
    this.remember()
  }

  // --- recordar las sugerencias entre recargas -------------------------------

  shownAlbumIds() {
    return Array.from(this.frameTarget.querySelectorAll(".lucky-suggestion"))
      .map((el) => el.id.replace("lucky_album_", ""))
      .filter((id) => /^\d+$/.test(id))
  }

  remember() {
    if (!this.isOpen) return

    const ids = this.shownAlbumIds()
    if (ids.length === 0) return this.forget()

    try {
      sessionStorage.setItem(STORAGE_KEY, JSON.stringify({ ids, at: Date.now() }))
    } catch (e) {
      // sessionStorage puede no existir (modo privado); recordar es opcional
    }
  }

  forget() {
    try {
      sessionStorage.removeItem(STORAGE_KEY)
    } catch (e) {
      // da igual
    }
  }

  restore() {
    let saved
    try {
      saved = JSON.parse(sessionStorage.getItem(STORAGE_KEY))
    } catch (e) {
      return this.forget()
    }
    if (!saved) return

    const ids = Array.isArray(saved.ids) ? saved.ids.filter((id) => /^\d+$/.test(id)) : []
    const fresh = Date.now() - Number(saved.at) < MAX_AGE_MS
    if (ids.length === 0 || !fresh) return this.forget()

    this.frameTarget.src = `${this.frameTarget.dataset.src}?ids=${ids.join(",")}`
    this.show()
  }

  clearLegacyState() {
    try {
      sessionStorage.removeItem("getLuckyModalOpen")
    } catch (e) {
      // sessionStorage puede no existir (modo privado); da igual
    }
  }
}
