import AppKit
import Observation

/// El tamaño de la imagen del ícono: el dibujo de 24 × 16 de la marca dentro de 20 × 13,3, como en Seer.
private let tamanoIcono = (alto: CGFloat(16), dibujo: NSSize(width: 20, height: 40.0 / 3))

/// Imagen fija del ícono de la barra. En silencio es una plantilla (el sistema la tiñe); con una pausa en curso
/// se enciende el punto rojo, así que deja de ser plantilla y la onda usa el color de texto de la barra.
/// Con una pausa en curso el ícono se mueve (`imagenIcono(_:)`); esta es la que queda si la persona pidió
/// reducir el movimiento.
@MainActor
func imagenIcono(sonando: Bool) -> NSImage {
    let alto = tamanoIcono.alto, dibujo = tamanoIcono.dibujo
    let k = dibujo.width / DibujoMarca.cajaBarra.width
    let imagen = NSImage(size: NSSize(width: dibujo.width, height: alto), flipped: false) { _ in
        guard let ctx = NSGraphicsContext.current?.cgContext else { return true }
        // La caja del dibujo tiene el origen arriba; la de la imagen, abajo.
        ctx.translateBy(x: 0, y: (alto + dibujo.height) / 2)
        ctx.scaleBy(x: k, y: -k)
        ctx.addPath(DibujoMarca.ondaBarra())
        ctx.setStrokeColor((sonando ? NSColor.textColor : NSColor.black).cgColor)
        ctx.setLineWidth(DibujoMarca.trazoBarra)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        let p = DibujoMarca.puntoBarra
        ctx.setFillColor((sonando ? Diseno.rojoAppKit : NSColor.black).cgColor)
        ctx.fillEllipse(in: CGRect(x: p.centro.x - p.radio, y: p.centro.y - p.radio, width: 2 * p.radio, height: 2 * p.radio))
        return true
    }
    imagen.isTemplate = !sonando
    return imagen
}

/// Imagen del ícono con la Onda de un instante: la onda se levanta y se aquieta con lo que suena, y el punto late.
/// Viva va en color, como la imagen fija de una pausa en curso; cuando ya paró y vuelve a su lugar, es plantilla.
@MainActor
func imagenIcono(_ senal: SenalOnda) -> NSImage {
    if senal.enReposo { return imagenIcono(sonando: false) }
    let alto = tamanoIcono.alto, dibujo = tamanoIcono.dibujo
    let viva = senal.viva
    let imagen = NSImage(size: NSSize(width: dibujo.width, height: alto), flipped: false) { _ in
        guard let ctx = NSGraphicsContext.current?.cgContext else { return true }
        DibujoOnda.dibujar(senal, en: ctx, caja: CGRect(x: 0, y: 0, width: dibujo.width, height: alto), icono: true,
                           tinta: (viva ? NSColor.textColor : NSColor.black).cgColor,
                           rojo: (viva ? Diseno.rojoAppKit : NSColor.black).cgColor)
        return true
    }
    imagen.isTemplate = !viva
    return imagen
}

/// El ícono de Soothe en la barra de menús. Se vuelve a dibujar cuando cambia el modelo y, mientras suena una pausa,
/// unas pocas veces por segundo: es la Onda en chico.
@MainActor
final class IconoBarra: NSObject {
    /// Cuántas veces por segundo mira la Onda mientras se mueve. Mirar no cuesta casi nada.
    static let miradasPorSegundo = 20.0
    /// Cuántas imágenes por segundo le manda a la barra, como mucho. Mandar una sí cuesta: en macOS 26 y 27 la barra
    /// la dibuja otro proceso, y por cada imagen nueva el sistema trabaja entre 10 y 20 ms dentro de esta app y otro
    /// tanto en el proceso que dibuja la pantalla (lo mide `Soothe --costo`; a 20 por segundo era la quinta parte
    /// de un núcleo). La onda del ícono avanza un punto de pantalla por segundo, así que con pocas imágenes se
    /// sigue viendo andar. El latido del punto no espera su turno: sale con su nota, y como las guías dan una nota
    /// por segundo, el ícono termina moviéndose al compás.
    static var imagenesPorSegundo = 3.0
    /// Lo menos que tiene que cambiar el dibujo para mandar otra imagen, en unidades de la caja de la marca:
    /// una décima de punto de pantalla. Con la onda aquietada del todo, el ícono descansa.
    static let cambioVisible = 0.12

    private let modelo: ModeloApp
    private var ente: EnteOnda?
    private let alClic: (CGRect) -> Void
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var sonando: Bool?
    private var reloj: Timer?
    /// Lo último que se dibujó en movimiento, para no mandar una imagen que se vería igual.
    private var dibujada: SenalOnda?
    /// Cuándo se mandó, en segundos desde que el Mac encendió.
    private var ultimaImagen: TimeInterval = 0
    /// Si lo que hay puesto es la imagen quieta, para cuál de los dos estados se puso (sonando o en silencio).
    private var quieta: Bool?
    /// Cuántas imágenes en movimiento se han puesto. Para `Soothe --costo`.
    private(set) var imagenesPuestas = 0

    /// Sin `ente`, el ícono no se mueve: muestra la marca, con el punto rojo mientras suena.
    init(modelo: ModeloApp, ente: EnteOnda? = nil, alClic: @escaping (CGRect) -> Void) {
        self.modelo = modelo
        self.ente = ente
        self.alClic = alClic
        super.init()
        if let b = item.button {
            b.target = self
            b.action = #selector(clic(_:))
            b.sendAction(on: [.leftMouseDown, .rightMouseDown])
            b.imagePosition = .imageOnly
            b.setAccessibilityLabel(Marca.nombre)
        }
        observar()
    }

    /// Marco del ícono en coordenadas de pantalla; nil si la barra aún no lo muestra.
    var marco: CGRect? {
        guard let b = item.button, let w = b.window else { return nil }
        return w.convertToScreen(b.convert(b.bounds, to: nil))
    }

    @objc private func clic(_ sender: NSStatusBarButton) {
        guard let m = marco else { return }
        alClic(m)
    }

    private var sinMovimiento: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    private func observar() {
        let (suena, abierto, nombres) = withObservationTracking {
            (modelo.conductor.sonando, modelo.panelAbierto, modelo.conductor.nombres)
        } onChange: { [weak self] in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.observar() } }
        }
        item.button?.highlight(abierto)
        let varios = modelo.conductor.conectadas.count > 1
        item.button?.setAccessibilityValue(suena ? "\(varios ? "Suenan" : "Suena") \(nombres)" : "En silencio")
        guard suena != sonando else { return }
        sonando = suena
        // Mientras el reloj corre, el ícono es cosa suya: al parar, la onda todavía tiene que volver a su lugar.
        if suena { mover() }
        if reloj == nil { fijar() }
    }

    /// Solo para `Soothe --costo`: le da o le quita la Onda al ícono que ya está en la barra.
    func usar(_ nuevo: EnteOnda?) {
        reloj?.invalidate()
        reloj = nil
        ente = nuevo
        fijar()
        if sonando == true { mover() }
    }

    /// La imagen quieta: la marca, con el punto rojo si suena.
    private func fijar() {
        let suena = sonando ?? false
        dibujada = nil
        quieta = suena
        item.button?.image = imagenIcono(sonando: suena)
    }

    /// Empieza a mover el ícono, si hay con qué.
    private func mover() {
        guard ente != nil, reloj == nil else { return }
        let t = Timer(timeInterval: 1 / Self.miradasPorSegundo, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.cuadro() }
        }
        t.tolerance = 0.005
        RunLoop.main.add(t, forMode: .common)
        reloj = t
        cuadro()
    }

    private func cuadro() {
        guard let ente else { return }
        // Con el movimiento reducido el ícono queda quieto; la señal se pide igual, para que la onda siga su curso.
        let quieto = sinMovimiento
        let senal = ente.senal(sinMovimiento: quieto)
        if quieto {
            if quieta != (sonando ?? false) { fijar() }
        } else if toca(senal) {
            dibujada = senal
            ultimaImagen = ProcessInfo.processInfo.systemUptime
            quieta = nil
            imagenesPuestas += 1
            item.button?.image = imagenIcono(senal)
        }
        if !ente.despierta {
            reloj?.invalidate()
            reloj = nil
            fijar()
        }
    }

    /// Si esta mirada merece una imagen nueva en la barra.
    private func toca(_ senal: SenalOnda) -> Bool {
        guard let antes = dibujada else { return true }
        // Sonó una nota, o la onda dejó de estar viva y cambia de color: eso no espera.
        if senal.golpe > antes.golpe + 0.3 || senal.viva != antes.viva { return true }
        let pasaron = ProcessInfo.processInfo.systemUptime - ultimaImagen
        guard pasaron >= 1 / Self.imagenesPorSegundo - 0.5 / Self.miradasPorSegundo else { return false }
        return DibujoOnda.cambioEnLaBarra(de: antes, a: senal) >= Self.cambioVisible
    }
}
