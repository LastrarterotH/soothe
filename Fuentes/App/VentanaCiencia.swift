import SwiftUI
import AppKit
import Observation

/// Las pestañas de la ventana: una guía general y una por familia de calma (las filas del tablero).
enum PestanaCiencia: Hashable, Identifiable {
    case guia
    case familia(Familia)

    static let todas: [PestanaCiencia] = [.guia] + Familia.allCases.map { .familia($0) }

    var id: String {
        switch self {
        case .guia: return "guia"
        case .familia(let f): return f.rawValue
        }
    }

    var titulo: String {
        switch self {
        case .guia: return "Guía"
        case .familia(let f): return f.titulo
        }
    }
}

/// Qué se está leyendo.
@MainActor @Observable
final class EstadoCiencia {
    var pestana: PestanaCiencia = .guia
    /// La calma desplegada; una a la vez.
    var abierta: String?
    /// Sube cada vez que la ventana se abre en una calma: la lista se desplaza hasta ella.
    var pedido = 0
    /// Lo que tiene desplegado el texto completo: el id de una calma, o "mezclar".
    var conDetalle: Set<String> = []
    /// Lo descartado que se está leyendo en la guía.
    var descartado: String?
    /// La lista de estudios de la guía, a la vista.
    var estudiosGuia = false
    /// Falso mientras la ventana está cerrada o guardada en el Dock: las figuras que se mueven descansan.
    var enPantalla = true

    func alternarDetalle(_ id: String) {
        if conDetalle.contains(id) { conDetalle.remove(id) } else { conDetalle.insert(id) }
    }
}

/// La ventana "La ciencia": qué dice la investigación de cada sonido, mostrado con figuras, cifras y marcas;
/// el texto completo y las citas quedan a un toque. Una sola instancia.
/// Mientras está abierta la app pasa a `.regular` (con menú principal, ⌘W incluido); al cerrarla vuelve a vivir solo en la barra.
@MainActor
final class VentanaCiencia: NSObject, NSWindowDelegate {
    private let estado = EstadoCiencia()
    private var ventana: NSWindow?

    static let tamano = NSSize(width: 600, height: 720)
    static let tamanoMinimo = NSSize(width: 540, height: 420)

    var estaVisible: Bool { ventana?.isVisible == true }

    /// Abre la ventana (o la trae al frente) en la ficha de una calma. Quien llama cierra el panel antes.
    func mostrar(_ calma: Calma?) {
        if let calma {
            estado.pestana = .familia(calma.familia)
            estado.abierta = calma.id
            estado.pedido += 1
        }
        estado.enPantalla = true
        NSApp.setActivationPolicy(.regular)
        NSApp.mainMenu = MenuPrincipal.construir()
        let w = ventana ?? crear()
        ventana = w
        if !w.isVisible { w.center() }
        NSApp.activate()
        w.makeKeyAndOrderFront(nil)
    }

    /// Solo para el ensayo de toque: la ventana armada como la de verdad, en la ficha de una calma,
    /// sin mostrarla ni activar la app.
    func ventanaDeEnsayo(_ calma: Calma) -> NSWindow {
        estado.pestana = .familia(calma.familia)
        estado.abierta = calma.id
        estado.pedido += 1
        let w = ventana ?? crear()
        ventana = w
        return w
    }

    private func crear() -> NSWindow {
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: Self.tamano),
                         styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        let h = NSHostingView(rootView: VistaCiencia(estado: estado))
        h.sizingOptions = []
        w.contentView = h
        w.title = "La ciencia"
        // El contenido es claro siempre: la barra de título y las barras de desplazamiento lo acompañan aunque el Mac esté en modo oscuro.
        w.appearance = NSAppearance(named: .aqua)
        w.contentMinSize = Self.tamanoMinimo
        w.setContentSize(Self.tamano)
        w.isReleasedWhenClosed = false
        w.delegate = self
        return w
    }

    func windowDidMiniaturize(_ notification: Notification) { estado.enPantalla = false }
    func windowDidDeminiaturize(_ notification: Notification) { estado.enPantalla = true }

    func windowWillClose(_ notification: Notification) {
        estado.enPantalla = false
        DispatchQueue.main.async {
            MainActor.assumeIsolated { _ = NSApp.setActivationPolicy(.accessory) }
        }
    }
}

/// El menú principal que acompaña a la ventana: lo justo para que ⌘W, ⌘M, ⌘C y ⌘Q hagan lo de siempre.
enum MenuPrincipal {
    @MainActor static func construir() -> NSMenu {
        let barra = NSMenu()
        func tema(_ titulo: String, _ items: [NSMenuItem]) -> NSMenuItem {
            let m = NSMenu(title: titulo)
            items.forEach(m.addItem)
            let i = NSMenuItem(title: titulo, action: nil, keyEquivalent: "")
            i.submenu = m
            return i
        }
        func item(_ titulo: String, _ accion: Selector?, _ tecla: String = "", destino: AnyObject? = nil) -> NSMenuItem {
            let i = NSMenuItem(title: titulo, action: accion, keyEquivalent: tecla)
            i.keyEquivalentModifierMask = .command
            i.target = destino
            return i
        }
        barra.addItem(tema(Marca.nombre, [
            item("Salir de \(Marca.nombre)", #selector(NSApplication.terminate(_:)), "q", destino: NSApp),
        ]))
        barra.addItem(tema("Edición", [
            item("Copiar", #selector(NSText.copy(_:)), "c"),
            item("Seleccionar todo", #selector(NSText.selectAll(_:)), "a"),
        ]))
        barra.addItem(tema("Ventana", [
            item("Minimizar", #selector(NSWindow.performMiniaturize(_:)), "m"),
            item("Cerrar", #selector(NSWindow.performClose(_:)), "w"),
        ]))
        return barra
    }
}

// MARK: Contenido

struct VistaCiencia: View {
    let estado: EstadoCiencia
    /// `ImageRenderer` no dibuja el contenido de un `ScrollView`: las muestras ponen todo a la vista, sin desplazamiento.
    var sinDesplazamiento = false

    static let margen: CGFloat = 28

    var body: some View {
        VStack(spacing: 0) {
            pestanas
            if sinDesplazamiento {
                VStack(spacing: 0) { contenido; Spacer(minLength: 0) }
            } else {
                ScrollViewReader { lector in
                    ScrollView(.vertical) { contenido }
                        .onAppear { irALaAbierta(lector) }
                        .onChange(of: estado.pedido) { irALaAbierta(lector) }
                }
                .id(estado.pestana)          // cada pestaña parte arriba
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.white)
        .foregroundStyle(Diseno.tinta)
        .environment(\.colorScheme, .light)
        .environment(\.figurasEnPausa, !estado.enPantalla)
    }

    private func irALaAbierta(_ lector: ScrollViewProxy) {
        guard let id = estado.abierta, case .familia(let f) = estado.pestana, Catalogo.calma(id)?.familia == f else { return }
        // La ficha se arma en esta misma pasada: se va a ella en la siguiente.
        DispatchQueue.main.async { lector.scrollTo(id, anchor: .top) }
    }

    private var pestanas: some View {
        HStack(alignment: .bottom, spacing: 22) {
            ForEach(PestanaCiencia.todas) { p in
                let si = estado.pestana == p
                Button { estado.pestana = p } label: {
                    Text(p.titulo)
                        .font(Diseno.letra(15, .medium)).lineaCSS(15)
                        .foregroundStyle(si ? Diseno.tinta : Diseno.gris)
                        .padding(.bottom, 11)
                        .overlay(alignment: .bottom) {
                            if si { Rectangle().fill(Diseno.tinta).frame(height: 3).offset(y: 1) }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(si ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 16)
        .padding(.horizontal, Self.margen)
        .filete(.bottom, Diseno.tinta)
    }

    @ViewBuilder private var contenido: some View {
        switch estado.pestana {
        case .guia: guia
        case .familia(let f): familia(f)
        }
    }

    // MARK: Una familia

    private func familia(_ f: Familia) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 7) {
                Text(f.titular)
                    .font(Diseno.letra(20, .bold)).tracking(Diseno.espaciado(-0.02, 20))
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Parrafo(texto: f.bajada, tamano: 14, color: Diseno.gris)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Capas(resaltada: f).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
                    (Text("En una mezcla: ").foregroundStyle(Diseno.gris)
                     + Text(f.papel.prefix(1).lowercased() + f.papel.dropFirst() + ". ").fontWeight(.semibold)
                     + Text(f.unoSolo).foregroundStyle(Diseno.gris))
                        .font(Diseno.letra(13)).lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 7)
            }
            .padding(EdgeInsets(top: 22, leading: Self.margen, bottom: 20, trailing: Self.margen))
            ForEach(Catalogo.de(f)) { calma in
                FichaCalma(calma: calma, abierta: estado.abierta == calma.id, conDetalle: estado.conDetalle.contains(calma.id),
                           alTocar: { estado.abierta = estado.abierta == calma.id ? nil : calma.id },
                           alDetalle: { estado.alternarDetalle(calma.id) })
                .id(calma.id)
            }
            Rectangle().fill(Diseno.linea).frame(height: 1)
        }
        .padding(.bottom, 24)
    }

    // MARK: La guía

    private var guia: some View {
        VStack(alignment: .leading, spacing: 0) {
            Parrafo(texto: Catalogo.introduccion, tamano: 15)
                .padding(.top, 22)

            Seccion(titulo: "Cómo leerla") { comoLeerla }
            Seccion(titulo: "Mezclar") { mezclar }
            Seccion(titulo: "La onda") { laOnda }
            Seccion(titulo: "La maceta") { laMaceta }
            Seccion(titulo: "Para usarlo bien") { paraUsarlo }
            Seccion(titulo: "Lo que quedó fuera") { loQueQuedoFuera }

            Seccion(titulo: "Estudios de esta guía") {
                BotonDetalle(abierto: estado.estudiosGuia, cerrado: "Ver los \(Catalogo.estudiosGenerales.count) estudios",
                             abiertoTexto: "Ocultar los estudios") { estado.estudiosGuia.toggle() }
                if estado.estudiosGuia {
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach(Catalogo.estudiosGenerales) { FilaEstudio(estudio: $0) }
                    }
                    .padding(.top, 8)
                }
            }

            Seccion(titulo: "Aviso") {
                HStack(alignment: .top, spacing: 10) {
                    Icono(glifo: .alerta, tamano: 17, trazo: 1.5).padding(.top, 1)
                    Parrafo(texto: Catalogo.aviso)
                }
                .padding(EdgeInsets(top: 12, leading: 14, bottom: 13, trailing: 14))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Diseno.linea, lineWidth: 1))
            }

            Seccion(titulo: "Grabaciones") { grabaciones }
            Seccion(titulo: "El nombre") { elNombre }

            Text("\(Marca.nombre) \(Marca.version) · \(Creditos.direccion) · \(Creditos.desarrollo)")
                .font(Diseno.letra(12)).foregroundStyle(Diseno.gris2)
                .padding(.top, 26)
        }
        .padding(.horizontal, Self.margen)
        .padding(.bottom, 26)
    }

    @ViewBuilder private var comoLeerla: some View {
        HStack(alignment: .top, spacing: 22) {
            VStack(alignment: .leading, spacing: 11) {
                Subtitulo(texto: "Las barras: el respaldo de un sonido")
                ForEach(Respaldo.allCases.reversed(), id: \.rawValue) { r in
                    Leyenda(nombre: r.nombre, explicacion: r.explicacion) {
                        Medidor(respaldo: r).frame(width: 18, height: 16, alignment: .bottom)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 11) {
                Subtitulo(texto: "Las marcas: qué encontró cada estudio")
                ForEach(Veredicto.allCases, id: \.rawValue) { v in
                    Leyenda(nombre: v.nombre, explicacion: v.explicacion) {
                        MarcaVeredicto(veredicto: v, tamano: 16).frame(width: 18, height: 16)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        Parrafo(texto: Catalogo.notaRespaldo, tamano: 13, color: Diseno.gris).padding(.top, 16)
    }

    @ViewBuilder private var mezclar: some View {
        Lamina(titulo: "Cada fila del tablero es una capa. Conecta un sonido de cada fila que quieras y suenan juntos.") {
            FiguraCapas()
        }

        Subtitulo(texto: "Dos mezclas salen de estudios").padding(.top, 20).padding(.bottom, 10)
        HStack(alignment: .top, spacing: 10) {
            ForEach(Catalogo.mezclasEstudiadas) { TarjetaMezcla(mezcla: $0) }
        }
        .fixedSize(horizontal: false, vertical: true)

        VStack(alignment: .leading, spacing: 14) {
            Subtitulo(texto: "Qué se sabe de mezclar")
            ForEach(Catalogo.hallazgosMezclar) { FilaHallazgo(hallazgo: $0) }
        }
        .padding(.top, 20)

        Lamina(titulo: Catalogo.mezclarNivel) {
            VStack(alignment: .leading, spacing: 10) {
                FiguraReparto()
                Text("El alto de cada barra es el volumen de un sonido. Además, cada fila tiene su propio volumen en el tablero.")
                    .font(Diseno.letra(10.5)).foregroundStyle(Diseno.gris2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 20)

        VStack(alignment: .leading, spacing: 12) {
            BotonDetalle(abierto: estado.conDetalle.contains("mezclar")) { estado.alternarDetalle("mezclar") }
            if estado.conDetalle.contains("mezclar") {
                VStack(alignment: .leading, spacing: 12) {
                    Parrafo(texto: Catalogo.mezclar)
                    Parrafo(texto: Catalogo.mezclarSaber)
                }
                .comoDetalle()
            }
        }
        .padding(.top, 12)
    }

    @ViewBuilder private var laMaceta: some View {
        Lamina(titulo: Catalogo.maceta) { FiguraMaceta() }
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Catalogo.hallazgosMaceta) { FilaHallazgo(hallazgo: $0) }
        }
        .padding(.top, 16)
        Parrafo(texto: Catalogo.notaMaceta, tamano: 13, color: Diseno.gris).padding(.top, 14)
        VStack(alignment: .leading, spacing: 12) {
            BotonDetalle(abierto: estado.conDetalle.contains("maceta")) { estado.alternarDetalle("maceta") }
            if estado.conDetalle.contains("maceta") {
                Parrafo(texto: Catalogo.macetaDetalle).comoDetalle()
            }
        }
        .padding(.top, 12)
    }

    @ViewBuilder private var laOnda: some View {
        Lamina(titulo: Catalogo.onda) { FiguraOnda() }
        FilaHallazgo(hallazgo: Catalogo.hallazgoOnda).padding(.top, 16)
        Parrafo(texto: Catalogo.notaOnda, tamano: 13, color: Diseno.gris).padding(.top, 14)
    }

    @ViewBuilder private var paraUsarlo: some View {
        VStack(alignment: .leading, spacing: 26) {
            ForEach(Array(Catalogo.consejos.enumerated()), id: \.element.id) { i, consejo in
                VStack(alignment: .leading, spacing: 12) {
                    Lamina(titulo: consejo.titulo) { figuraDeUso(i) }
                    if i < Catalogo.hallazgosUso.count { FilaHallazgo(hallazgo: Catalogo.hallazgosUso[i], conMarca: false) }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(consejo.titulo + ". " + consejo.texto)
            }
        }
    }

    @ViewBuilder private func figuraDeUso(_ i: Int) -> some View {
        switch i {
        case 0:
            Regla(rango: 30...90, tramo: Uso.decibeles, interior: (Uso.decibelesTonos, "los de tonos"), unidad: "decibeles")
        case 1:
            Regla(rango: 0...30, tramo: Uso.minutos,
                  senas: [Regla.Sena(valor: Uso.minutosPausaCorta, texto: "pausa corta: hasta \(Figuras.numero(Uso.minutosPausaCorta))"),
                          Regla.Sena(valor: Uso.minutosTheta, texto: "pulsos theta: \(Figuras.numero(Uso.minutosTheta)) o más")],
                  unidad: "minutos")
        default:
            FiguraPausa()
        }
    }

    @ViewBuilder private var loQueQuedoFuera: some View {
        let fuera = Catalogo.fuera
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(stride(from: 0, to: fuera.count, by: 2)), id: \.self) { i in
                HStack(alignment: .top, spacing: 10) {
                    ForEach(fuera[i..<min(i + 2, fuera.count)]) { d in
                        TarjetaDescartado(descartado: d, elegido: estado.descartado == d.id) {
                            estado.descartado = estado.descartado == d.id ? nil : d.id
                        }
                    }
                    // La última fila, si queda impar, conserva el ancho de media columna.
                    if i + 1 >= fuera.count { Color.clear.frame(maxWidth: .infinity).frame(height: 1) }
                }
                .fixedSize(horizontal: false, vertical: true)
                // El motivo completo se abre justo debajo de la fila de su tarjeta.
                if let elegido = fuera[i..<min(i + 2, fuera.count)].first(where: { $0.id == estado.descartado }) {
                    Parrafo(texto: elegido.motivo)
                        .padding(EdgeInsets(top: 2, leading: 2, bottom: 6, trailing: 2))
                }
            }
        }
        Text("Toca una para leer el motivo completo.")
            .font(Diseno.letra(12)).foregroundStyle(Diseno.gris2)
            .padding(.top, 10)
    }

    @ViewBuilder private var grabaciones: some View {
        let vibrafono = Catalogo.vibrafono
        VStack(alignment: .leading, spacing: 9) {
            ForEach(Catalogo.grabaciones) { g in
                credito(calma: Catalogo.calmas.first { $0.fuente.archivo == g.archivo }, nombre: g.nombre,
                        autor: g.autor, enlace: g.enlace, licencia: g.licencia, enlaceLicencia: g.enlaceLicencia)
            }
            // El vibráfono de las guías de respirar: un instrumento, no una grabación entera. Lleva la figura de la primera guía.
            credito(calma: Catalogo.de(.respirar).first, nombre: vibrafono.nombre, autor: vibrafono.autores,
                    enlace: vibrafono.enlace, licencia: vibrafono.licencia, enlaceLicencia: vibrafono.enlaceLicencia)
        }
        Parrafo(texto: Catalogo.notaGrabaciones + " " + Catalogo.notaVibrafono, tamano: 13, color: Diseno.gris).padding(.top, 12)
    }

    /// Los nombres de un crédito, unidos por dentro con espacios que no se cortan: si la línea no alcanza,
    /// baja un nombre entero y no medio apellido.
    private static func sinPartirNombres(_ autores: String) -> String {
        autores.components(separatedBy: ", ").map { parte in
            parte.components(separatedBy: " y ").map { $0.replacingOccurrences(of: " ", with: "\u{00A0}") }
                .joined(separator: " y ")
        }.joined(separator: ", ")
    }

    /// Una fila de crédito: la figura del sonido, su nombre, quién lo hizo y con qué licencia lo publicó.
    private func credito(calma: Calma?, nombre: String, autor: String, enlace: String, licencia: String,
                         enlaceLicencia: String?) -> some View {
        HStack(alignment: .center, spacing: 12) {
            if let calma { MiniFigura(calma: calma, color: Diseno.gris, ancho: 44, alto: 18) }
            Text(nombre).font(Diseno.letra(13.5, .semibold)).frame(width: 70, alignment: .leading)
            Enlace(texto: Self.sinPartirNombres(autor), direccion: enlace, lineas: 2)
            Spacer(minLength: 8)
            if let l = enlaceLicencia {
                Enlace(texto: licencia, direccion: l)
            } else {
                Text(licencia).font(Diseno.letra(12)).foregroundStyle(Diseno.gris)
            }
        }
    }

    @ViewBuilder private var elNombre: some View {
        HStack(alignment: .center, spacing: 14) {
            Palabra(palabra: "sōðian", cuando: "inglés antiguo", significa: "probar que algo es verdad")
            Text("→").font(Diseno.letra(18)).foregroundStyle(Diseno.gris2)
            Palabra(palabra: "soothe", cuando: "hoy", significa: "calmar")
            Spacer(minLength: 0)
        }
        .accessibilityHidden(true)
        Parrafo(texto: Catalogo.nombre, tamano: 13, color: Diseno.gris).padding(.top, 14)
    }
}

// MARK: Piezas de esta ventana

/// Una fila de una leyenda: el signo, su nombre y qué quiere decir.
private struct Leyenda<Signo: View>: View {
    var nombre: String
    var explicacion: String
    @ViewBuilder var signo: Signo

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            signo.padding(.top, 1)
            VStack(alignment: .leading, spacing: 1) {
                Text(nombre).font(Diseno.letra(13, .semibold))
                Text(explicacion)
                    .font(Diseno.letra(12.5)).foregroundStyle(Diseno.gris).lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Las cinco filas del tablero como capas de una mezcla, unidas por el cable: de cada una suena un sonido.
private struct FiguraCapas: View {
    private static let alto: CGFloat = 44

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Familia.allCases) { f in
                HStack(alignment: .center, spacing: 12) {
                    Circle()
                        .fill(Diseno.suave)
                        .overlay(Circle().strokeBorder(Diseno.tinta, lineWidth: 3.5))
                        .frame(width: 13, height: 13)
                    MiniFigura(calma: Catalogo.primera(de: f), ancho: 46, alto: 20)
                    VStack(alignment: .leading, spacing: 2) {
                        (Text(f.titulo).fontWeight(.semibold) + Text("  " + f.papel).foregroundStyle(Diseno.gris))
                            .font(Diseno.letra(13))
                        Text(f.unoSolo)
                            .font(Diseno.letra(11.5)).foregroundStyle(Diseno.gris)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .frame(height: Self.alto)
            }
        }
        .background(alignment: .topLeading) {
            // El cable que las junta, de la primera fila a la última.
            Rectangle().fill(Diseno.tinta)
                .frame(width: 2, height: Self.alto * CGFloat(Familia.allCases.count - 1))
                .offset(x: 5.5, y: Self.alto / 2)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Una mezcla que sonó en un estudio.
private struct TarjetaMezcla: View {
    var mezcla: MezclaEstudiada

    var body: some View {
        let calmas = mezcla.sonidos.compactMap(Catalogo.calma)
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .center, spacing: 8) {
                ForEach(Array(calmas.enumerated()), id: \.element.id) { i, calma in
                    if i > 0 { Text("+").font(Diseno.letra(14, .medium)).foregroundStyle(Diseno.gris2) }
                    MiniFigura(calma: calma, ancho: 44, alto: 20)
                }
            }
            Text(calmas.map(\.nombre).joined(separator: " + ")).font(Diseno.letra(14, .semibold))
            Text(mezcla.nota)
                .font(Diseno.letra(12.5)).foregroundStyle(Diseno.gris).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Enlace(texto: mezcla.estudio.corta, direccion: mezcla.estudio.enlace.absoluteString, ayuda: mezcla.estudio.cita)
        }
        .padding(EdgeInsets(top: 13, leading: 14, bottom: 12, trailing: 14))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Diseno.linea, lineWidth: 1))
    }
}

/// Una idea popular que quedó fuera: su marca, su nombre y el motivo en una línea. Al tocarla se lee el motivo completo.
private struct TarjetaDescartado: View {
    var descartado: Descartado
    var elegido: Bool
    var alTocar: () -> Void
    @State private var encima = false

    var body: some View {
        Button(action: alTocar) {
            HStack(alignment: .top, spacing: 10) {
                MarcaVeredicto(veredicto: descartado.veredicto, tamano: 16).padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text(descartado.nombre)
                        .font(Diseno.letra(13.5, .semibold))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(descartado.corto)
                        .font(Diseno.letra(12.5)).foregroundStyle(Diseno.gris).lineSpacing(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(EdgeInsets(top: 12, leading: 13, bottom: 13, trailing: 12))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(elegido || encima ? Diseno.suave : Color.white))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(elegido ? Diseno.tinta : Diseno.linea, lineWidth: elegido ? 1.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { encima = $0 }
        .accessibilityHint(elegido ? "Cierra el motivo completo" : "Abre el motivo completo")
    }
}

/// Una palabra con su época y lo que quiere decir.
private struct Palabra: View {
    var palabra: String
    var cuando: String
    var significa: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(cuando).font(Diseno.letra(11)).foregroundStyle(Diseno.gris2)
            Text(palabra).font(Diseno.letra(22, .bold)).tracking(Diseno.espaciado(-0.02, 22))
            Text(significa).font(Diseno.letra(12.5)).foregroundStyle(Diseno.gris)
        }
    }
}

/// La ficha de una calma. Cerrada: su figura en chico, su nombre, para qué sirve y cuánto respaldo tiene.
/// Abierta: la figura, lo que encontraron los estudios y las advertencias; el texto completo, a un toque más.
private struct FichaCalma: View {
    var calma: Calma
    var abierta: Bool
    var conDetalle: Bool
    var alTocar: () -> Void
    var alDetalle: () -> Void
    @State private var encima = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: alTocar) { cabecera }
                .buttonStyle(.plain)
                .onHover { encima = $0 }
                .accessibilityHint(abierta ? "Cierra la ficha" : "Abre la ficha")
            if abierta { cuerpo }
        }
        .filete(.top, Diseno.linea)
    }

    private var cabecera: some View {
        HStack(alignment: .center, spacing: 14) {
            MiniFigura(calma: calma, color: abierta || encima ? Diseno.tinta : Diseno.gris)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .center, spacing: 6) {
                    Text(calma.nombre)
                        .font(Diseno.letra(17, .semibold)).tracking(Diseno.espaciado(-0.015, 17)).lineaCSS(17)
                    if calma.pideAudifonos {
                        Icono(glifo: .audifonos, tamano: 14, trazo: 1.5).foregroundStyle(Diseno.gris)
                            .accessibilityLabel("Con audífonos")
                    }
                }
                // Con la ventana angosta pasa a dos líneas en vez de cortarse.
                Text(calma.paraQue).font(Diseno.letra(12.5)).foregroundStyle(Diseno.gris)
                    .lineLimit(2).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: Diseno.altoLinea(12.5), alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .center, spacing: 7) {
                Medidor(respaldo: calma.respaldo)
                Text(calma.respaldo.nombre).font(Diseno.letra(12)).foregroundStyle(Diseno.gris).fixedSize()
            }
            .frame(width: 110, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(calma.respaldo.nombre)
            Icono(glifo: .chev, tamano: 14, trazo: 1.5)
                .rotationEffect(.degrees(abierta ? 180 : 0))
                .foregroundStyle(Diseno.gris2)
        }
        .padding(.vertical, 13)
        .padding(.horizontal, VistaCiencia.margen)
        .background(encima && !abierta ? Diseno.suave : Color.clear)
        .contentShape(Rectangle())
    }

    private var cuerpo: some View {
        VStack(alignment: .leading, spacing: 22) {
            FiguraCalma(calma: calma)
            VStack(alignment: .leading, spacing: 15) {
                Subtitulo(texto: calma.hallazgos.count == 1 ? "Qué encontró el estudio" : "Qué encontraron los estudios")
                ForEach(calma.hallazgos) { FilaHallazgo(hallazgo: $0) }
            }
            if !calma.ojo.isEmpty { ListaOjo(lineas: calma.ojo) }
            VStack(alignment: .leading, spacing: 12) {
                BotonDetalle(abierto: conDetalle, alTocar: alDetalle)
                if conDetalle { detalle.comoDetalle() }
            }
            .padding(.top, -6)
        }
        .padding(EdgeInsets(top: 4, leading: VistaCiencia.margen, bottom: 20, trailing: VistaCiencia.margen))
    }

    private var detalle: some View {
        VStack(alignment: .leading, spacing: 15) {
            Apartado(titulo: "Qué es", texto: calma.queEs)
            Apartado(titulo: "Qué se sabe", texto: calma.queSeSabe)
            Apartado(titulo: "Límites", texto: calma.limites)
            VStack(alignment: .leading, spacing: 0) {
                Rotulo(texto: calma.estudios.count == 1 ? "Estudio" : "Estudios")
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(calma.estudios) { FilaEstudio(estudio: $0) }
                }
            }
        }
    }
}
