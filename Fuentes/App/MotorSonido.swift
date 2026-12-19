import AVFoundation

/// Lo que puede fallar al preparar un sonido.
enum FallaSonido: Error, CustomStringConvertible {
    case sinArchivo(String)
    case formato(String)
    case motor(String)

    var description: String {
        switch self {
        case .sinArchivo(let n): return "Falta la grabación \"\(n)\"."
        case .formato(let n): return "No pude leer la grabación \"\(n)\"."
        case .motor(let m): return "No pude encender el sonido: \(m)"
        }
    }
}

/// El sonido de la app: un `Mezclador` conectado a la salida del Mac. Todo se llama desde el hilo principal;
/// el hilo de audio solo le pide cuadros al mezclador.
@MainActor
final class MotorSonido {
    nonisolated static let frecuencia = 48_000.0

    /// El oído del mezclador deja fuera la guía de respirar: la Onda la sigue por su reloj, no por cómo suena.
    private let mezclador = Mezclador(frecuencia: MotorSonido.frecuencia, sinOido: Familia.respirar.pista)
    private let motor = AVAudioEngine()
    private var nodo: AVAudioSourceNode?
    /// Las voces que el mezclador puede estar leyendo: se sueltan cuando deja de usarlas.
    private var vivas: [Voz] = []
    private var grabaciones: [String: Muestra] = [:]
    /// La grabación que suena, o sonó por última vez, en cada pista: quedan en memoria para volver a ellas al instante.
    private var recientes: [Int: String] = [:]
    private var vigia: Timer?
    /// Por pista: descarta las cargas de grabaciones que llegan tarde.
    private var pedidos = [Int](repeating: 0, count: Mezclador.pistas)
    /// Por pista: el nivel al que debe sonar, aunque su grabación todavía se esté leyendo.
    private var niveles = [Double](repeating: 1, count: Mezclador.pistas)
    private var observador: NSObjectProtocol?
    private let carpeta: URL?
    private let mudo: Bool

    /// La salida de audio cambió (se desenchufaron los audífonos, por ejemplo): la app para.
    var alCambiarSalida: (() -> Void)?

    /// Ganancia general (0 a 1).
    var volumen: Double = 0 { didSet { mezclador.fijarVolumen(volumen) } }

    /// Con `mudo`, el sonido se genera igual pero no llega a la salida: así se ensaya el motor sin que se oiga
    /// (herramientas/ensayo.sh).
    init(carpeta: URL? = Bundle.main.resourceURL?.appendingPathComponent("Sonidos", isDirectory: true), mudo: Bool = false) {
        self.carpeta = carpeta
        self.mudo = mudo
        observador = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: motor,
                                                            queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.salidaCambio() }
        }
    }

    // MARK: Pedidos

    /// Hace sonar `calma` en la pista de su fila, a ese nivel; lo que sonaba en esa pista sale. Las demás siguen.
    /// `alEmpezar` avisa cuando la voz ya está en el mezclador (con nil) o con qué falló.
    func sonar(_ calma: Calma, nivel: Double, fundido: Double, alEmpezar: @escaping (FallaSonido?) -> Void) {
        let pista = calma.familia.pista
        guard pedidos.indices.contains(pista) else { return }
        pedidos[pista] += 1
        let mio = pedidos[pista]
        niveles[pista] = nivel
        recientes[pista] = calma.fuente.archivo
        let f = Self.frecuencia
        switch calma.fuente {
        case .respiracion(let guia):
            conGrabacion(guia.archivo, pista: pista, pedido: mio, alEmpezar) { [weak self] muestra in
                let ciclo = Int((guia.patron.ciclo * f).rounded())
                self?.arrancar(VozGuia(muestra: muestra, ciclo: ciclo, frecuencia: f), pista: pista, fundido: fundido, alEmpezar)
            }
        case .ruido(let color):
            arrancar(VozRuido(color: color, frecuencia: f, semilla: UInt32.random(in: 1...UInt32.max)),
                     pista: pista, fundido: fundido, alEmpezar)
        case .binaural(let izquierda, let derecha):
            arrancar(VozBinaural(izquierda: izquierda, derecha: derecha, frecuencia: f), pista: pista, fundido: fundido, alEmpezar)
        case .monoaural(let pulso, let desde, let hasta, let tramo):
            arrancar(VozMonoaural(pulso: pulso, desde: desde, hasta: hasta, tramo: tramo, frecuencia: f),
                     pista: pista, fundido: fundido, alEmpezar)
        case .grabacion(let archivo):
            conGrabacion(archivo, pista: pista, pedido: mio, alEmpezar) { [weak self] muestra in
                let cruce = Int(Fundido.empalme * f)
                // Cada pausa entra en un punto distinto de la grabación.
                let tope = max(cruce + 1, muestra.cuadros - cruce - Int(10 * f))
                let desde = Int.random(in: cruce..<tope)
                self?.arrancar(VozBucle(muestra: muestra, cruce: cruce, desde: desde), pista: pista, fundido: fundido, alEmpezar)
            }
        case .toques(let archivo, let minimo, let maximo):
            conGrabacion(archivo, pista: pista, pedido: mio, alEmpezar) { [weak self] muestra in
                self?.arrancar(VozGolpes(muestra: muestra, cadaMinimo: minimo, cadaMaximo: maximo, frecuencia: f,
                                         semilla: UInt32.random(in: 1...UInt32.max)), pista: pista, fundido: fundido, alEmpezar)
            }
        }
    }

    /// Cambia el nivel de lo que suena en una fila, sin saltos: llega en `tiempo` segundos.
    func fijarNivel(_ familia: Familia, _ nivel: Double, en tiempo: Double) {
        let pista = familia.pista
        guard niveles.indices.contains(pista) else { return }
        niveles[pista] = nivel
        mezclador.fijarNivel(pista: pista, nivel, en: tiempo)
    }

    /// Lleva una fila al silencio; las demás siguen sonando.
    func quitar(_ familia: Familia, fundido: Double) {
        let pista = familia.pista
        guard pedidos.indices.contains(pista) else { return }
        pedidos[pista] += 1
        recientes[pista] = nil
        mezclador.callar(pista: pista, fundido: fundido)
    }

    /// Lleva todo lo que suena al silencio.
    func callar(fundido: Double) {
        olvidarPedidos()
        mezclador.callar(fundido: fundido)
    }

    /// El toque de cuenco que cierra una pausa. Si el cuenco no está cargado, no suena (y nada más falla).
    func campana() {
        guard motor.isRunning, let cuenco = grabaciones[Catalogo.archivoCuenco] else { return }
        let voz = VozGolpe(muestra: cuenco, nivel: 0.8)
        vivas.append(voz)
        mezclador.tocar(voz)
    }

    /// Deja el cuenco en memoria para que la campana esté lista al terminar la pausa.
    func prepararCampana() {
        let archivo = Catalogo.archivoCuenco
        guard grabaciones[archivo] == nil, let url = url(de: archivo) else { return }
        DispatchQueue.global(qos: .utility).async {
            let muestra = try? Muestra.cargar(url, frecuencia: Self.frecuencia)
            DispatchQueue.main.async {
                MainActor.assumeIsolated { [weak self] in
                    if let muestra, self?.grabaciones[archivo] == nil { self?.grabaciones[archivo] = muestra }
                }
            }
        }
    }

    /// Corta todo ya, también el cuenco del final, y detiene el motor: el Mac se duerme o cambió la salida de audio.
    /// El sonido se va en cinco centésimas para que no chasquee, y aquí se espera a que termine de salir:
    /// al volver ya no queda nada por sonar, tampoco cuando el Mac despierte.
    func apagar() {
        olvidarPedidos()
        if motor.isRunning && !mezclador.callado {
            mezclador.apagar(fundido: Fundido.corte)
            let limite = Date().addingTimeInterval(Fundido.corte + 0.25)
            while !mezclador.callado && Date() < limite { Thread.sleep(forTimeInterval: 0.005) }
        }
        detener()
    }

    /// La app se cierra: todo se va en un cuarto de segundo. Dice si había algo sonando que esperar.
    func despedir() -> Bool {
        olvidarPedidos()
        guard motor.isRunning, !mezclador.callado else { return false }
        mezclador.apagar(fundido: Fundido.salida)
        return true
    }

    /// Cuánto ha mezclado el motor y el pico de su salida desde la última lectura. Para el ensayo en vivo.
    func medidas() -> (cuadros: UInt64, pico: Float) { mezclador.medidas() }

    /// Verdadero mientras el motor está pidiendo sonido.
    var encendido: Bool { motor.isRunning }

    /// Lo último que sonó de acompañamiento, para dibujarlo: `Mezclador.oido` cuadros (ver `Mezclador.oir`).
    func oir(en destino: UnsafeMutablePointer<Float>) { mezclador.oir(en: destino) }

    /// Cuánto tarda lo que se mezcla en salir por los parlantes o los audífonos, en segundos. Con audífonos
    /// inalámbricos pasa de una décima: lo que se dibuja al compás del sonido tiene que esperar lo mismo.
    private(set) var atraso = 0.0

    // MARK: Motor

    private func arrancar(_ voz: Voz, pista: Int, fundido: Double, _ alEmpezar: (FallaSonido?) -> Void) {
        do {
            try encender()
        } catch {
            alEmpezar(.motor(error.localizedDescription))
            return
        }
        vivas.append(voz)
        mezclador.fijarVolumen(volumen)
        mezclador.sonar(voz, pista: pista, nivel: niveles[pista], fundido: fundido)
        vigilar()
        alEmpezar(nil)
    }

    /// Lo que se estaba leyendo del disco ya no debe sonar cuando llegue.
    private func olvidarPedidos() {
        for p in pedidos.indices { pedidos[p] += 1 }
    }

    private func encender() throws {
        if nodo == nil {
            guard let formato = AVAudioFormat(standardFormatWithSampleRate: Self.frecuencia, channels: 2) else {
                throw FallaSonido.motor("formato de audio")
            }
            let mezclador = self.mezclador
            let nuevo = AVAudioSourceNode(format: formato) { _, _, cuadros, lista -> OSStatus in
                let b = UnsafeMutableAudioBufferListPointer(lista)
                guard b.count >= 2,
                      let izq = b[0].mData?.assumingMemoryBound(to: Float.self),
                      let der = b[1].mData?.assumingMemoryBound(to: Float.self)
                else {
                    for i in 0..<b.count { if let p = b[i].mData { memset(p, 0, Int(b[i].mDataByteSize)) } }
                    return noErr
                }
                mezclador.render(izq: izq, der: der, cuadros: Int(cuadros))
                return noErr
            }
            motor.attach(nuevo)
            motor.connect(nuevo, to: motor.mainMixerNode, format: formato)
            if mudo { motor.mainMixerNode.outputVolume = 0 }
            nodo = nuevo
        }
        if !motor.isRunning {
            motor.prepare()
            try motor.start()
            // Lo que informa la salida, más el bloque que el motor lleva de ventaja. Acotado: es solo para dibujar.
            let informado = motor.outputNode.presentationLatency
            atraso = (informado.isFinite ? max(0, min(0.4, informado)) : 0) + 0.01
        }
    }

    /// Para el motor y deja todo como al principio.
    private func detener() {
        vigia?.invalidate()
        vigia = nil
        if motor.isRunning { motor.stop() }
        if let n = nodo { motor.detach(n); nodo = nil }
        mezclador.reiniciar()
        vivas.removeAll()
    }

    /// El sistema ya detuvo el motor. Se avisa siempre: puede haber una pausa que todavía no suena
    /// porque su grabación se está leyendo, y no debe empezar por la salida nueva.
    private func salidaCambio() {
        olvidarPedidos()
        detener()
        alCambiarSalida?()
    }

    /// Mientras algo suena, revisa dos veces por segundo: suelta las voces que ya salieron y apaga el motor cuando todo calló.
    private func vigilar() {
        guard vigia == nil else { return }
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.revisar() }
        }
        RunLoop.main.add(t, forMode: .common)
        vigia = t
    }

    private func revisar() {
        vivas.removeAll { !mezclador.usa($0) }
        // En memoria quedan las grabaciones de la mezcla (volver a ellas es inmediato) y el cuenco de la campana.
        // Una voz que todavía sale conserva la suya por su cuenta.
        let guardar = Set(recientes.values).union([Catalogo.archivoCuenco])
        if grabaciones.keys.contains(where: { !guardar.contains($0) }) {
            grabaciones = grabaciones.filter { guardar.contains($0.key) }
        }
        if mezclador.callado && vivas.isEmpty {
            vigia?.invalidate()
            vigia = nil
            motor.pause()
        }
    }

    // MARK: Grabaciones

    private func url(de archivo: String) -> URL? {
        guard let u = carpeta?.appendingPathComponent(archivo + ".m4a"), FileManager.default.fileExists(atPath: u.path) else { return nil }
        return u
    }

    /// Entrega la grabación, de memoria o leyéndola del disco en segundo plano.
    private func conGrabacion(_ archivo: String, pista: Int, pedido mio: Int, _ alEmpezar: @escaping (FallaSonido?) -> Void,
                              _ usar: @escaping (Muestra) -> Void) {
        if let m = grabaciones[archivo] { usar(m); return }
        guard let url = url(de: archivo) else { alEmpezar(.sinArchivo(archivo)); return }
        DispatchQueue.global(qos: .userInitiated).async {
            let muestra = try? Muestra.cargar(url, frecuencia: Self.frecuencia)
            DispatchQueue.main.async {
                MainActor.assumeIsolated { [weak self] in
                    guard let self else { return }
                    guard let muestra else {
                        if mio == self.pedidos[pista] { alEmpezar(.formato(archivo)) }
                        return
                    }
                    self.grabaciones[archivo] = muestra
                    // Si mientras cargaba se pidió otra cosa para esa pista, no suena.
                    if mio == self.pedidos[pista] { usar(muestra) }
                }
            }
        }
    }
}
