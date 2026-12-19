import AppKit
import SwiftUI
import os

/// El panel bajo el ícono de la barra. No activa la app, pero recibe teclas: Esc lo cierra y la barra espaciadora
/// empieza o para. Se abre y se cierra con un clic en el ícono (`alternar`); también se cierra con un clic fuera
/// (monitor global solo de mouse) o cuando una acción abre otra ventana.
final class VentanaPanel: NSPanel {
    /// Por qué se abre y se cierra el panel queda en el registro del sistema: si un día se cierra solo, ahí se lee
    /// qué pasó (`/usr/bin/log show --last 1h --predicate 'subsystem == "local.soothe"'`).
    private static let registro = Logger(subsystem: Marca.bundleID, category: "panel")
    private let modelo: ModeloApp
    private var hosting: NSHostingView<VistaPanel>!
    private var icono = CGRect.zero
    private var areaVisible = CGRect.zero
    private(set) var alto: CGFloat = 0
    private var monitor: Any?
    private var generacion = 0          // anima una sola apertura o cierre a la vez
    /// Cuándo se abrió por última vez y cuándo lo cerró un clic afuera: con eso `PuertaPanel` reconoce
    /// las dos copias de un mismo clic en el ícono.
    private var apertura = Date.distantPast
    private var cierrePorClicAfuera: Date?
    /// Cómo vive el panel. Los ensayos lo abren sin que tome el teclado ni escuche los clics de verdad:
    /// `invisible` además no se ve ni recibe el mouse; `aLaVista` se ve y recibe el mouse igual que el de verdad;
    /// `deControl` es como `aLaVista` pero sin el arreglo de los clics (ver `init`): con él, el ensayo de toque
    /// sabe si este macOS sigue perdiendo clics.
    enum Modo { case normal, invisible, aLaVista, deControl }
    private let modo: Modo

    private static let duracion = 0.15
    private static let desliz: CGFloat = 6

    /// `muestra` es lo que el panel enseña sin que nadie lo toque (un sonido con el cursor encima, un cable en la mano):
    /// solo lo usan los ensayos.
    init(modelo: ModeloApp, modo: Modo = .normal, muestra: MuestraPanel = MuestraPanel()) {
        self.modelo = modelo
        self.modo = modo
        super.init(contentRect: NSRect(x: 0, y: 0, width: Diseno.ancho, height: 300),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .statusBar
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        becomesKeyOnlyIfNeeded = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        // El panel no es opaco (tiene esquinas redondas), y con esas ventanas macOS decide punto por punto si un clic
        // les llega o pasa a la ventana de atrás. En macOS 27 esa cuenta sale mal con este panel: da por transparentes
        // piezas que sí están dibujadas (el resalte bajo el cursor, los filetes, la pista de los deslizadores), y un
        // clic ahí se iba a la app de atrás y cerraba el panel. Fijar este valor a mano apaga esa cuenta: el panel
        // recibe todos los clics de su marco. Lo comprueba `Soothe --toque`.
        if modo != .deControl { ignoresMouseEvents = modo == .invisible }
        let vista = VistaPanel(modelo: modelo, muestra: muestra) { [weak self] h in
            MainActor.assumeIsolated { self?.ajustar(alto: h) }
        }
        let h = NSHostingView(rootView: vista)
        h.sizingOptions = []
        h.autoresizingMask = [.width, .height]
        h.frame = NSRect(x: 0, y: 0, width: Diseno.ancho, height: 300)
        hosting = h
        contentView = h
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { cerrar(por: "la tecla Escape") }
    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53: cerrar(por: "la tecla Escape")     // Esc
        case 49: modelo.alternar()                  // barra espaciadora
        default: super.keyDown(with: event)
        }
    }

    private var sinMovimiento: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    /// La opacidad del panel abierto.
    private var plena: CGFloat { modo == .invisible ? 0 : 1 }

    /// Un clic en el ícono de la barra: abre el panel si estaba cerrado y lo cierra si estaba abierto.
    func alternar(bajo icono: CGRect) {
        let haceCierre = cierrePorClicAfuera.map { Date().timeIntervalSince($0) }
        cierrePorClicAfuera = nil
        switch PuertaPanel.clicEnIcono(abierto: modelo.panelAbierto, haceCierre: haceCierre) {
        case .abrir: mostrar(bajo: icono, por: "un clic en el ícono")
        case .cerrar: cerrar(por: "un clic en el ícono")
        case .nada: break
        }
    }

    /// Un clic que le llegó a otra ventana: otra app, el escritorio o la barra de menús. `punto` va en coordenadas
    /// de pantalla. Cierra el panel solo si de verdad cayó fuera de él.
    func clicAfuera(en punto: CGPoint) {
        guard modelo.panelAbierto else { return }
        let marco = frame
        guard PuertaPanel.cierraClicAfuera(en: punto, icono: icono, panel: marco,
                                           haceApertura: Date().timeIntervalSince(apertura)) else {
            if modo == .normal, marco.contains(punto) {
                // No debería pasar: el panel recibe todos los clics de su marco. Si pasa, queda anotado dónde.
                Self.registro.notice("Un clic sobre el panel le llegó a otra ventana, a \(Int(punto.x - marco.minX)) pt del borde izquierdo y \(Int(marco.maxY - punto.y)) pt del de arriba: no se cierra")
            }
            return
        }
        cierrePorClicAfuera = Date()
        cerrar(por: "un clic fuera del panel")
    }

    /// Abre el panel bajo el ícono (marco en coordenadas de pantalla). `motivo` va al registro.
    func mostrar(bajo icono: CGRect, por motivo: String = "lo pidió la app") {
        if modo == .normal { Self.registro.notice("Se abre: \(motivo, privacy: .public)") }
        generacion += 1
        self.icono = icono
        apertura = Date()
        cierrePorClicAfuera = nil
        let centro = CGPoint(x: icono.midX, y: icono.midY)
        let pantalla = NSScreen.screens.first { $0.frame.contains(centro) } ?? NSScreen.main ?? NSScreen.screens[0]
        areaVisible = pantalla.visibleFrame
        modelo.panelAbierto = true

        hosting.layoutSubtreeIfNeeded()
        if alto <= 0 { alto = hosting.fittingSize.height }
        if alto <= 0 { alto = 300 }            // el alto real llega enseguida por `ajustar`
        let destino = ubicarPanel(icono: icono, visible: areaVisible, tamano: CGSize(width: Diseno.ancho, height: alto))
        let plena = self.plena
        if sinMovimiento {
            alphaValue = plena
            setFrame(destino, display: true)
        } else {
            alphaValue = 0
            setFrame(destino.offsetBy(dx: 0, dy: Self.desliz), display: true)
        }
        orderFrontRegardless()
        if modo == .normal { makeKey() }
        invalidateShadow()
        if !sinMovimiento {
            let mia = generacion
            NSAnimationContext.runAnimationGroup({ c in
                c.duration = Self.duracion
                c.timingFunction = CAMediaTimingFunction(name: .easeOut)
                animator().alphaValue = plena
                animator().setFrame(destino, display: true)
            }, completionHandler: { [weak self] in
                // Un `ajustar` que llegó durante la animación quedó pisado por ella: se vuelve a aplicar el alto más reciente.
                MainActor.assumeIsolated {
                    guard let self, self.generacion == mia, self.modelo.panelAbierto else { return }
                    self.setFrame(ubicarPanel(icono: self.icono, visible: self.areaVisible,
                                              tamano: CGSize(width: Diseno.ancho, height: self.alto)), display: true)
                    self.invalidateShadow()
                }
            })
        }
        if monitor == nil, modo == .normal {
            monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
                MainActor.assumeIsolated { self?.clicAfuera(en: NSEvent.mouseLocation) }
            }
        }
    }

    /// Cierra el panel. `motivo` va al registro; `alTerminar` se llama cuando ya no está en pantalla
    /// (por ejemplo, antes de abrir otra ventana).
    func cerrar(por motivo: String = "lo pidió la app", alTerminar: (() -> Void)? = nil) {
        guard modelo.panelAbierto else { alTerminar?(); return }
        if modo == .normal { Self.registro.notice("Se cierra: \(motivo, privacy: .public)") }
        generacion += 1
        let mia = generacion
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
        modelo.panelAbierto = false
        if sinMovimiento { orderOut(nil); alTerminar?(); return }
        NSAnimationContext.runAnimationGroup({ c in
            c.duration = Self.duracion
            c.timingFunction = CAMediaTimingFunction(name: .easeIn)
            animator().alphaValue = 0
            animator().setFrame(frame.offsetBy(dx: 0, dy: Self.desliz), display: true)
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                if let self, self.generacion == mia {
                    self.orderOut(nil)
                    self.alphaValue = self.plena
                }
                alTerminar?()
            }
        })
    }

    /// El contenido cambió de alto: el panel crece o se achica manteniendo el borde de arriba bajo el ícono.
    private func ajustar(alto h: CGFloat) {
        guard h > 0, abs(h - alto) > 0.5 else { return }
        alto = h
        guard modelo.panelAbierto else { return }
        setFrame(ubicarPanel(icono: icono, visible: areaVisible, tamano: CGSize(width: Diseno.ancho, height: alto)), display: true)
        invalidateShadow()
    }
}
