import SwiftUI
import AppKit

/// La maceta en la cabecera del panel: la que crece, a la derecha, y a su izquierda las últimas que florecieron,
/// todas apoyadas en la línea de la cabecera. Si hay más de las que caben, un número dice cuántas.
struct GrupoMaceta: View {
    var pausas: Int
    /// Cuánto salió la hoja de la última pausa, de 0 a 1.
    var avance: Double = 1

    var body: some View {
        let e = Maceta.estado(pausas: pausas, avance: avance)
        Canvas { ctx, size in
            ctx.withCGContext { cg in
                DibujoMaceta.cabecera(en: cg, ancho: size.width, suelo: size.height, e, sube: -1)
            }
            if let rotulo = Maceta.Cabecera.rotuloDemas(e.repisa) {
                ctx.draw(Text(rotulo).font(Diseno.letra(11.5)).foregroundStyle(Diseno.gris),
                         at: CGPoint(x: Maceta.Cabecera.bordeDemas(ancho: size.width), y: size.height - 2), anchor: .bottomTrailing)
            }
        }
        .frame(width: Maceta.Cabecera.ancho(repisa: e.repisa), height: Maceta.Cabecera.alto)
    }
}

/// El contenido de la ventana "La repisa": todas las macetas que florecieron, seis por tabla, de la primera a la
/// última. No hace nada más: es para mirarlas.
struct VistaRepisa: View {
    let modelo: ModeloApp
    var alCambiarAlto: (CGFloat) -> Void = { _ in }

    static let ancho: CGFloat = 492
    private static let margen: CGFloat = 16
    /// Cuántas tablas se ven sin desplazarse.
    static let tablasALaVista = 6

    var body: some View {
        let macetas = Maceta.estado(pausas: modelo.conductor.pausas).repisa
        let alto = CGFloat(Maceta.Repisa.tablas(macetas)) * Maceta.Repisa.altoTabla
        VStack(alignment: .leading, spacing: 4) {
            Text(macetas == 0 ? Maceta.repisaVacia : Maceta.total(repisa: macetas))
                .font(Diseno.letra(12.5)).lineSpacing(12.5 * 0.3)
                .foregroundStyle(Diseno.gris)
                .fixedSize(horizontal: false, vertical: true)
            if Maceta.Repisa.tablas(macetas) > Self.tablasALaVista {
                // Las más nuevas quedan abajo: la ventana se abre mostrándolas.
                ScrollView(.vertical) { tablas(macetas, alto: alto) }
                    .defaultScrollAnchor(.bottom)
                    .frame(height: CGFloat(Self.tablasALaVista) * Maceta.Repisa.altoTabla)
            } else {
                tablas(macetas, alto: alto)
            }
        }
        .padding(EdgeInsets(top: 14, leading: Self.margen, bottom: 18, trailing: Self.margen))
        .frame(width: Self.ancho, alignment: .leading)
        .background(Color.white)
        .foregroundStyle(Diseno.tinta)
        .environment(\.colorScheme, .light)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { alCambiarAlto($0) }
    }

    private func tablas(_ macetas: Int, alto: CGFloat) -> some View {
        Canvas { ctx, size in
            ctx.withCGContext { cg in DibujoMaceta.repisa(en: cg, ancho: size.width, macetas: macetas) }
        }
        .frame(width: Self.ancho - 2 * Self.margen, height: alto)
        .accessibilityElement()
        .accessibilityLabel(macetas == 0 ? "La repisa está vacía" : Maceta.total(repisa: macetas))
    }
}

/// La ventana de la repisa. Esc y ⌘W la cierran: la app vive en la barra y no tiene un menú que lo haga por ella.
private final class MarcoRepisa: NSWindow {
    override func cancelOperation(_ sender: Any?) { performClose(sender) }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.type == .keyDown, event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           event.charactersIgnoringModifiers?.lowercased() == "w" {
            performClose(nil)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

/// "La repisa": una ventana chica con todas las macetas que florecieron. Se abre al tocar las de la cabecera del
/// panel. Una sola instancia; crece hacia abajo cuando llega una maceta más.
@MainActor
final class VentanaRepisa {
    private let modelo: ModeloApp
    private var ventana: NSWindow?

    init(modelo: ModeloApp) { self.modelo = modelo }

    var estaVisible: Bool { ventana?.isVisible == true }

    /// Abre la ventana, o la trae al frente. Quien llama cierra el panel antes.
    func mostrar() {
        let w = ventana ?? crear()
        ventana = w
        if !w.isVisible { w.center() }
        NSApp.activate()
        w.makeKeyAndOrderFront(nil)
        // La app vive en la barra y puede no estar activa: la ventana pasa al frente igual, para que no abra tapada.
        w.orderFrontRegardless()
    }

    /// Solo para los ensayos: la ventana armada como la de verdad, sin mostrarla ni activar la app.
    func ventanaDeEnsayo() -> NSWindow {
        let w = ventana ?? crear()
        ventana = w
        return w
    }

    private func crear() -> NSWindow {
        let w = MarcoRepisa(contentRect: NSRect(x: 0, y: 0, width: VistaRepisa.ancho, height: 160),
                            styleMask: [.titled, .closable], backing: .buffered, defer: false)
        let h = NSHostingView(rootView: VistaRepisa(modelo: modelo) { [weak w] alto in
            MainActor.assumeIsolated { if let w { Self.ajustar(w, alto: alto) } }
        })
        h.sizingOptions = []
        w.contentView = h
        w.title = "La repisa"
        // El contenido es claro siempre, y la barra de título lo acompaña aunque el Mac esté en modo oscuro.
        w.appearance = NSAppearance(named: .aqua)
        w.backgroundColor = .white
        w.isReleasedWhenClosed = false
        Self.ajustar(w, alto: h.fittingSize.height)
        return w
    }

    /// El contenido cambió de alto: la ventana lo sigue sin mover su borde de arriba.
    private static func ajustar(_ w: NSWindow, alto: CGFloat) {
        guard alto > 0, abs(w.contentLayoutRect.height - alto) > 0.5 else { return }
        let arriba = w.frame.maxY
        w.setContentSize(NSSize(width: VistaRepisa.ancho, height: alto))
        w.setFrameTopLeftPoint(NSPoint(x: w.frame.minX, y: arriba))
    }
}
