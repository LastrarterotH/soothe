import AppKit
import Observation
import QuartzCore

/// Las medidas de la ventanita de la Onda. Todo va con el origen abajo a la izquierda.
enum MedidasOnda {
    static let lado: CGFloat = 176
    static let radio: CGFloat = 14
    /// Dónde va el dibujo y, debajo, la palabra.
    static let lienzo = CGRect(x: 14, y: 32, width: 148, height: 132)
    static let palabra = CGRect(x: 8, y: 12, width: 160, height: 18)
    /// El botón que la oculta: arriba a la derecha, y solo con el cursor sobre la ventanita.
    static let cierre = CGRect(x: lado - 26, y: lado - 26, width: 18, height: 18)
    /// Lo que se puede tocar de ese botón: un poco más de lo que se ve.
    static var zonaCierre: CGRect { cierre.insetBy(dx: -5, dy: -5) }

    /// Un color de la suite por su número (0xRRGGBB), como en `Diseno`.
    static func color(_ rgb: Int, alfa: CGFloat = 1) -> CGColor {
        CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                components: [CGFloat((rgb >> 16) & 0xFF) / 255, CGFloat((rgb >> 8) & 0xFF) / 255, CGFloat(rgb & 0xFF) / 255, alfa])!
    }
}

/// Un cuadro del final de una pausa que sumó una hoja: cuántas pausas van y cuánto hace que la onda quedó quieta.
struct EscenaMaceta: Equatable {
    var pausas: Int
    var t: Double
    var sinMovimiento = false
}

/// La Onda sola, sobre fondo transparente. Es lo único de la ventanita que se redibuja en cada cuadro: el fondo,
/// la palabra y el botón van en la vista de atrás y se dibujan solo cuando cambian.
private final class VistaTrazo: NSView {
    var senal = SenalOnda.quieta { didSet { if senal != oldValue { needsDisplay = true } } }
    /// Con una escena, en vez de la onda se dibuja el final de la pausa: su línea hecha suelo y la maceta.
    var maceta: EscenaMaceta? { didSet { if maceta != oldValue { needsDisplay = true } } }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("VistaTrazo no se arma desde un archivo") }

    override var isOpaque: Bool { false }
    /// No recibe el mouse: los clics y el arrastre son de la vista de atrás.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        if let maceta {
            DibujoMaceta.final(en: ctx, caja: bounds, pausas: maceta.pausas, a: maceta.t, sinMovimiento: maceta.sinMovimiento)
        } else {
            DibujoOnda.dibujar(senal, en: ctx, caja: bounds, icono: false, tinta: DibujoMarca.tinta, rojo: DibujoMarca.rojo)
        }
    }
}

/// Lo que se ve en la ventanita: la Onda, la palabra que guía y, con el cursor encima, el botón para ocultarla.
/// Arrastrándola de cualquier parte se mueve.
final class VistaOnda: NSView {
    enum Cierre: Equatable { case oculto, aLaVista, apretado }

    var senal: SenalOnda {
        get { trazo.senal }
        set { trazo.senal = newValue }
    }
    /// El final de una pausa que sumó una hoja. Mientras haya uno, reemplaza a la onda.
    var maceta: EscenaMaceta? {
        get { trazo.maceta }
        set { trazo.maceta = newValue }
    }
    private let trazo = VistaTrazo(frame: MedidasOnda.lienzo)
    var palabra = "" {
        didSet {
            guard palabra != oldValue else { return }
            needsDisplay = true
            setAccessibilityValue(palabra.isEmpty ? "En silencio" : palabra)
        }
    }
    private(set) var cierre = Cierre.oculto { didSet { if cierre != oldValue { needsDisplay = true } } }
    /// La persona tocó el botón de ocultar.
    var alOcultar: () -> Void = {}

    private var cursorDentro = false
    private var siguiendoCierre = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        addSubview(trazo)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("Onda de \(Marca.nombre)")
        setAccessibilityValue("En silencio")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("VistaOnda no se arma desde un archivo") }

    override var isOpaque: Bool { false }
    /// El arrastre lo empieza la vista (`mouseDown`), no la ventana: así el botón de ocultar recibe su clic.
    override var mouseDownCanMoveWindow: Bool { false }
    /// La ventanita nunca es la ventana activa: el primer clic ya cuenta.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) {
        cursorDentro = true
        if cierre == .oculto { cierre = .aLaVista }
    }

    override func mouseExited(with event: NSEvent) {
        cursorDentro = false
        if !siguiendoCierre { cierre = .oculto }
    }

    private func sobreElCierre(_ event: NSEvent) -> Bool {
        MedidasOnda.zonaCierre.contains(convert(event.locationInWindow, from: nil))
    }

    override func mouseDown(with event: NSEvent) {
        if sobreElCierre(event) {
            siguiendoCierre = true
            cierre = .apretado
        } else {
            window?.performDrag(with: event)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard siguiendoCierre else { return }
        cierre = sobreElCierre(event) ? .apretado : .aLaVista
    }

    override func mouseUp(with event: NSEvent) {
        guard siguiendoCierre else { return }
        siguiendoCierre = false
        let dentro = sobreElCierre(event)
        cierre = cursorDentro ? .aLaVista : .oculto
        if dentro { alOcultar() }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        Self.dibujarFondo(en: ctx, palabra: palabra, cierre: cierre)
    }

    /// La ventanita entera en un contexto de `MedidasOnda.lado` de lado, que tiene que ser el contexto gráfico en
    /// curso (la palabra la escribe AppKit). Es lo que dibujan, por partes, la vista y su trazo; entera la usan las
    /// muestras.
    static func dibujar(en ctx: CGContext, senal: SenalOnda, palabra: String, cierre: Cierre, maceta: EscenaMaceta? = nil) {
        dibujarFondo(en: ctx, palabra: palabra, cierre: cierre)
        if let maceta {
            DibujoMaceta.final(en: ctx, caja: MedidasOnda.lienzo, pausas: maceta.pausas, a: maceta.t, sinMovimiento: maceta.sinMovimiento)
        } else {
            DibujoOnda.dibujar(senal, en: ctx, caja: MedidasOnda.lienzo, icono: false, tinta: DibujoMarca.tinta, rojo: DibujoMarca.rojo)
        }
    }

    /// Todo menos la Onda: el fondo con su filo, la palabra y el botón de ocultar.
    static func dibujarFondo(en ctx: CGContext, palabra: String, cierre: Cierre) {
        let caja = CGRect(x: 0, y: 0, width: MedidasOnda.lado, height: MedidasOnda.lado)
        let radio = MedidasOnda.radio
        ctx.addPath(CGPath(roundedRect: caja, cornerWidth: radio, cornerHeight: radio, transform: nil))
        ctx.setFillColor(MedidasOnda.color(0xFFFFFF))
        ctx.fillPath()
        // El filo va por dentro, como el del panel.
        let filo = Diseno.filo
        ctx.addPath(CGPath(roundedRect: caja.insetBy(dx: filo / 2, dy: filo / 2), cornerWidth: radio - filo / 2,
                           cornerHeight: radio - filo / 2, transform: nil))
        ctx.setStrokeColor(MedidasOnda.color(0x000000, alfa: 0.2))
        ctx.setLineWidth(filo)
        ctx.strokePath()

        if !palabra.isEmpty {
            let texto = NSAttributedString(string: palabra, attributes: [
                .font: NSFont.systemFont(ofSize: 12.5),
                .foregroundColor: NSColor(cgColor: MedidasOnda.color(0x6E6E73)) ?? .gray,
            ])
            let medida = texto.size()
            let lugar = MedidasOnda.palabra
            // En un píxel entero: en una pantalla corriente la letra queda nítida.
            texto.draw(at: CGPoint(x: (lugar.midX - medida.width / 2).rounded(), y: (lugar.midY - medida.height / 2).rounded()))
        }

        if cierre != .oculto {
            let c = MedidasOnda.cierre
            // El gris de lo que tiene el cursor encima y, apretado, el de las líneas.
            ctx.setFillColor(MedidasOnda.color(cierre == .apretado ? 0xE5E5EA : 0xEFEFF2))
            ctx.fillEllipse(in: c)
            let brazo: CGFloat = 3.2
            ctx.move(to: CGPoint(x: c.midX - brazo, y: c.midY - brazo))
            ctx.addLine(to: CGPoint(x: c.midX + brazo, y: c.midY + brazo))
            ctx.move(to: CGPoint(x: c.midX - brazo, y: c.midY + brazo))
            ctx.addLine(to: CGPoint(x: c.midX + brazo, y: c.midY - brazo))
            ctx.setStrokeColor(MedidasOnda.color(0x6E6E73))
            ctx.setLineWidth(1.5)
            ctx.setLineCap(.round)
            ctx.strokePath()
        }
    }
}

/// La ventanita de la Onda: una ventana chica que flota sobre las demás y muestra lo que suena con el panel cerrado.
/// Aparece cuando empieza una pausa y se va cuando termina. No activa la app ni toma el teclado. Se mueve
/// arrastrándola y recuerda dónde quedó. Se oculta con su botón o desde el pie del panel ("Ocultar la onda").
/// Cuando la pausa que termina suma una hoja, antes de irse muestra la maceta: la onda quieta baja a ser el suelo
/// y de esa línea sale la planta, con la hoja nueva (`DibujoMaceta.final`).
final class VentanaOnda: NSPanel {
    /// Cómo vive. `deEnsayo`: no lee ni guarda dónde quedó, para no tocar lo que la persona eligió.
    /// `invisible`: además no se ve ni recibe el mouse de verdad; hace todo lo demás igual.
    enum Modo { case normal, deEnsayo, invisible }

    static let claveLugar = "ondaLugar"
    /// Lo que se deja ver cuando la vuelven a pedir sin que suene nada: así se ve dónde vive.
    static let vistazo = 2.5
    /// Lo que sigue a la vista cuando el sonido para: la onda alcanza a aquietarse.
    static let despedida = 1.6
    /// Cuántas veces por segundo se redibuja la Onda. Va lenta (unos 10 puntos de pantalla por segundo, como mucho):
    /// con 30 se ve seguida. Un reloj común gasta menos que el de la pantalla, que en macOS 27 consulta el estado
    /// del monitor en cada cuadro (lo mide `Soothe --costo`).
    static let cuadrosPorSegundo = 30.0
    private static let entrada = 0.25
    private static let salida = 0.35

    private let modelo: ModeloApp
    private let ente: EnteOnda
    private let modo: Modo
    private let iconoDeLaBarra: () -> CGRect?
    private let guardarEn: UserDefaults
    let vista = VistaOnda(frame: NSRect(x: 0, y: 0, width: MedidasOnda.lado, height: MedidasOnda.lado))

    private var reloj: Timer?
    private var alMoverse: NSObjectProtocol?
    private var generacion = 0
    /// Está en pantalla, aunque se esté yendo.
    private(set) var aLaVista = false
    private var sonaba = false
    private var queria = true
    /// Las pausas que llevaba la cuenta la última vez que se miró: si al parar hay más, esa pausa sumó una hoja.
    private var contadas = 0
    /// El final que se está mostrando: con cuántas pausas, desde cuándo se espera a que la onda se aquiete y desde
    /// cuándo quedó quieta (en segundos desde que el Mac encendió).
    private var final: (pausas: Int, pedido: TimeInterval, quieta: TimeInterval?)?
    /// Dónde la puso la app la última vez: moverse de ahí es cosa de la persona, y eso es lo que se guarda.
    private var puesta: CGPoint?

    /// `iconoDeLaBarra` dice dónde está el ícono de Soothe, en coordenadas de pantalla: la ventanita parte en esa pantalla.
    init(modelo: ModeloApp, ente: EnteOnda, modo: Modo = .normal, guardarEn: UserDefaults = .standard,
         iconoDeLaBarra: @escaping () -> CGRect? = { nil }) {
        self.modelo = modelo
        self.ente = ente
        self.modo = modo
        self.guardarEn = guardarEn
        self.iconoDeLaBarra = iconoDeLaBarra
        super.init(contentRect: NSRect(x: 0, y: 0, width: MedidasOnda.lado, height: MedidasOnda.lado),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .floating
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        // Un panel se esconde solo cuando su app deja de ser la activa, y esta casi nunca lo es.
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        // Como el panel: sin esto, macOS 27 decide punto por punto si un clic le llega a una ventana no opaca,
        // y se equivoca con lo dibujado (ver `VentanaPanel`).
        ignoresMouseEvents = modo == .invisible
        contentView = vista
        vista.alOcultar = { [weak self] in
            MainActor.assumeIsolated { self?.modelo.fijarOnda(false) }
        }
        queria = modelo.conductor.onda
        contadas = modelo.conductor.pausas
        alMoverse = NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification, object: self,
                                                           queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.guardarLugar() }
        }
        observar()
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    private var sinMovimiento: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    /// Lo opaca que queda una vez que entró.
    private var plena: CGFloat { modo == .invisible ? 0 : 1 }

    // MARK: Cuándo se ve

    private func observar() {
        let (suena, quiere, pausas) = withObservationTracking {
            (modelo.conductor.sonando, modelo.conductor.onda, modelo.conductor.pausas)
        } onChange: { [weak self] in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.observar() } }
        }
        defer { sonaba = suena; queria = quiere; contadas = pausas }
        if !quiere {
            final = nil
            irse(en: 0)
        } else if suena {
            // Una pausa nueva: si quedaba un final a la vista, le deja el lugar a la onda.
            final = nil
            aparecer()
        } else if !queria {
            // La acaban de volver a pedir y no suena nada: se asoma un momento.
            aparecer()
            irse(en: Self.vistazo)
        } else if sonaba {
            if pausas > contadas, aLaVista {
                final = (pausas, ProcessInfo.processInfo.systemUptime, nil)
                irse(en: sinMovimiento ? Maceta.Final.despedidaQuieta : Maceta.Final.despedida)
            } else {
                irse(en: Self.despedida)
            }
        }
    }

    private func aparecer() {
        generacion += 1
        if !aLaVista {
            guard ubicar() else { return }
            aLaVista = true
            pintar()
            alphaValue = sinMovimiento ? plena : 0
            orderFrontRegardless()
            vista.display()
            invalidateShadow()
            // En los modos comunes: sigue corriendo mientras la arrastran.
            let nuevo = Timer(timeInterval: 1 / Self.cuadrosPorSegundo, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.pintar() }
            }
            nuevo.tolerance = 0.003
            RunLoop.main.add(nuevo, forMode: .common)
            reloj = nuevo
        }
        guard alphaValue < plena else { return }
        NSAnimationContext.runAnimationGroup { c in
            c.duration = Self.entrada
            c.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = plena
        }
    }

    private func irse(en segundos: Double) {
        guard aLaVista else { return }
        generacion += 1
        let mia = generacion
        guard segundos > 0 else { desvanecer(mia); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + segundos) { [weak self] in
            MainActor.assumeIsolated { self?.desvanecer(mia) }
        }
    }

    private func desvanecer(_ mia: Int) {
        guard generacion == mia, aLaVista else { return }
        if sinMovimiento { retirar(); return }
        NSAnimationContext.runAnimationGroup({ c in
            c.duration = Self.salida
            c.timingFunction = CAMediaTimingFunction(name: .easeIn)
            animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.generacion == mia else { return }
                self.retirar()
            }
        })
    }

    private func retirar() {
        orderOut(nil)
        aLaVista = false
        reloj?.invalidate()
        reloj = nil
        alphaValue = 1
        final = nil
        vista.maceta = nil
    }

    // MARK: Lo que muestra

    private func pintar() {
        let quieto = sinMovimiento
        let senal = ente.senal(sinMovimiento: quieto)
        if var f = final {
            let ahora = ProcessInfo.processInfo.systemUptime
            // La maceta espera a que la onda sea una línea; si algo la demora, no espera más de un segundo.
            if f.quieta == nil, quieto || !senal.viva || ahora - f.pedido > 1 {
                f.quieta = ahora
                final = f
            }
            if let quieta = f.quieta {
                // Pasado el movimiento el cuadro no cambia, y la vista no se vuelve a dibujar.
                let t = min(ahora - quieta, Maceta.Final.movimiento)
                vista.maceta = EscenaMaceta(pausas: f.pausas, t: t, sinMovimiento: quieto)
                vista.palabra = Maceta.cuenta(f.pausas)
                // La hoja terminó de salir aquí, a la vista: el panel ya no tiene que mostrarla cuando se abra.
                if quieto || t >= Maceta.Final.movimiento { modelo.vioLaHoja() }
                return
            }
        }
        vista.maceta = nil
        vista.senal = senal
        vista.palabra = ente.palabra
    }

    // MARK: Dónde va

    /// La pone donde la dejó la persona, o abajo a la derecha de la pantalla del ícono. Sin pantallas no hay dónde.
    private func ubicar() -> Bool {
        let pantallas = NSScreen.screens
        let icono = iconoDeLaBarra().map { CGPoint(x: $0.midX, y: $0.midY) }
        guard let principal = icono.flatMap({ p in pantallas.first { $0.frame.contains(p) } }) ?? NSScreen.main ?? pantallas.first
        else { return false }
        let origen = ubicarOnda(guardado: modo == .normal ? lugarGuardado : nil, pantallas: pantallas.map(\.visibleFrame),
                                principal: principal.visibleFrame, tamano: frame.size)
        puesta = origen
        setFrameOrigin(origen)
        return true
    }

    /// Solo para los ensayos: la abre en un lugar dado, sin esperar a que suene nada.
    func mostrar(en origen: CGPoint) {
        generacion += 1
        puesta = origen
        setFrameOrigin(origen)
        aLaVista = true
        pintar()
        alphaValue = plena
        orderFrontRegardless()
        vista.display()
        invalidateShadow()
    }

    /// Solo para los ensayos: la saca de la pantalla al instante.
    func cerrar() {
        generacion += 1
        retirar()
    }

    private var lugarGuardado: CGPoint? {
        guard let n = guardarEn.array(forKey: Self.claveLugar) as? [Double], n.count == 2 else { return nil }
        return CGPoint(x: n[0], y: n[1])
    }

    private func guardarLugar() {
        guard modo == .normal, aLaVista, frame.origin != puesta else { return }
        puesta = frame.origin
        guardarEn.set([Double(frame.origin.x), Double(frame.origin.y)], forKey: Self.claveLugar)
    }
}
