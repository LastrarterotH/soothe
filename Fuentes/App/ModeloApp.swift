import AppKit
import Observation

/// Lo que el panel puede pedir fuera de sí mismo.
struct AccionesPanel {
    var abrirCiencia: (Calma?) -> Void = { _ in }
    /// La ventana con todas las macetas que florecieron.
    var abrirRepisa: () -> Void = {}
    /// La página de una versión nueva, en el navegador.
    var abrirPagina: (URL) -> Void = { NSWorkspace.shared.open($0) }
    var salir: () -> Void = {}
}

/// El estado que ven el panel y el ícono. Las reglas viven en `Conductor`; aquí se cumplen sus órdenes
/// sobre el sonido, corre el reloj de la pausa y se guardan las preferencias.
@MainActor @Observable
final class ModeloApp {
    private(set) var conductor: Conductor
    var panelAbierto = false
    /// La última pausa sumó una hoja que nadie vio salir: el panel estaba cerrado y la ventanita no la mostró.
    /// Mientras sea así, la maceta del panel espera como estaba antes de esa pausa, y la hoja sale cuando el panel se abre.
    private(set) var hojaPorVer = false
    /// La última versión publicada, según GitHub (`BuscadorVersiones`). El panel avisa si es más nueva que esta.
    var versionPublicada: VersionPublicada?

    @ObservationIgnored var acciones = AccionesPanel()
    @ObservationIgnored private let sonido: MotorSonido?
    @ObservationIgnored private let guardarEn: UserDefaults?
    @ObservationIgnored private var reloj: Timer?
    @ObservationIgnored private var actividad: NSObjectProtocol?
    @ObservationIgnored private var alDormir: NSObjectProtocol?
    @ObservationIgnored private let ahora: () -> Date

    /// Sin `sonido` ni `guardarEn` no suena ni guarda nada: así se arman las muestras dibujadas.
    /// `ahora` es el reloj de la pausa; el ensayo en vivo le pasa uno acelerado.
    init(conductor: Conductor, sonido: MotorSonido? = nil, guardarEn: UserDefaults? = nil,
         ahora: @escaping () -> Date = { Date() }) {
        self.conductor = conductor
        self.sonido = sonido
        self.guardarEn = guardarEn
        self.ahora = ahora
        // Una hoja que quedó sin verse antes de cerrar la app sigue esperando al abrirla de nuevo.
        hojaPorVer = conductor.pausas > 0 && guardarEn?.bool(forKey: Maceta.clavePorVer) == true
        guard let sonido else { return }
        sonido.alCambiarSalida = { [weak self] in
            self?.cambiar { $0.interrumpir("La salida de audio cambió.") }
        }
        // Al dormirse el Mac se corta todo, también el final de una pausa que ya terminó, y no se reanuda al despertar.
        alDormir = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willSleepNotification, object: nil,
                                                                     queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.cambiar { $0.interrumpir() } }
        }
    }

    // MARK: Lo que pide el panel

    /// Tocar un sonido del tablero: lo conecta o lo desconecta.
    func tocar(_ calma: Calma) { cambiar { $0.tocar(calma.id, en: ahora()) } }
    /// Un cable tirado de un sonido a otro: quedan conectados los dos.
    func conectar(_ calmas: [Calma]) { cambiar { $0.conectar(calmas.map(\.id), en: ahora()) } }
    func alternar() { cambiar { $0.alternar(en: ahora()) } }
    func fijarVolumen(_ v: Double) { cambiar { $0.fijarVolumen(v) } }
    /// El volumen propio de una fila del tablero.
    func fijarVolumen(de fila: Familia, _ v: Double) { cambiar { $0.fijarVolumen(de: fila, v) } }

    func fijarMinutos(_ m: Int) {
        cambiar { $0.fijarMinutos(m, en: ahora()); return [] }
    }

    /// Mostrar u ocultar la ventanita de la Onda.
    func fijarOnda(_ si: Bool) {
        cambiar { $0.fijarOnda(si); return [] }
    }

    /// La hoja de la última pausa ya se vio salir, en el panel o en la ventanita: deja de esperar.
    func vioLaHoja() {
        guard hojaPorVer else { return }
        hojaPorVer = false
        guardar()
    }

    // MARK: Lo que pide la Onda

    /// La hora de la pausa: la misma con que el conductor cuenta el ritmo de la guía.
    var hora: Date { ahora() }

    /// Copia en `destino` lo último que sonó de acompañamiento (`Mezclador.oido` cuadros). Dice si hay de dónde.
    func oir(en destino: UnsafeMutablePointer<Float>) -> Bool {
        guard let sonido, sonido.encendido else { return false }
        sonido.oir(en: destino)
        return true
    }

    /// Cuánto tarda el sonido en salir, en segundos (`MotorSonido.atraso`).
    var atrasoSonido: Double { sonido?.atraso ?? 0 }

    /// La app se cierra: el sonido se va en un cuarto de segundo. Dice si hay que esperarlo.
    func despedir() -> Bool {
        sonido?.despedir() ?? false
    }

    // MARK: Órdenes

    private func cambiar(_ regla: (inout Conductor) -> [Orden]) {
        var c = conductor
        let ordenes = regla(&c)
        // Una pausa que suma una hoja: queda por verse hasta que el panel o la ventanita la muestren salir.
        if c.pausas > conductor.pausas { hojaPorVer = true }
        if c != conductor { conductor = c }
        for o in ordenes { cumplir(o) }
        ajustarReloj()
        guardar()
    }

    private func cumplir(_ orden: Orden) {
        guard let sonido else { return }
        switch orden {
        case .volumen(let g): sonido.volumen = g
        case .prepararCampana: sonido.prepararCampana()
        case .callar(let fundido): sonido.callar(fundido: fundido)
        case .campana: sonido.campana()
        case .apagar: sonido.apagar()
        case .nivel(let familia, let nivel, let tiempo): sonido.fijarNivel(familia, nivel, en: tiempo)
        case .quitar(let familia, let fundido): sonido.quitar(familia, fundido: fundido)
        case .sonar(let id, let nivel, let fundido):
            guard let calma = Catalogo.calma(id) else { return }
            sonido.sonar(calma, nivel: nivel, fundido: fundido) { [weak self] falla in
                guard let self else { return }
                switch falla {
                case nil:
                    self.cambiar { $0.empezo(id, en: self.ahora()); return [] }
                case .motor?:
                    // No es culpa de ese sonido: la pausa se corta y la mezcla queda como estaba.
                    self.cambiar { $0.interrumpir(falla?.description) }
                case let falla?:
                    self.cambiar { $0.fallo(id, falla.description) }
                }
            }
        }
    }

    /// Mientras hay una pausa en curso, cuatro veces por segundo se mira si ya terminó, y el sistema no adormece la app.
    private func ajustarReloj() {
        let hace = conductor.sonando && sonido != nil
        if hace, reloj == nil {
            let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tic() }
            }
            t.tolerance = 0.05
            RunLoop.main.add(t, forMode: .common)
            reloj = t
            actividad = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep,
                                                              reason: "Una pausa con sonido está en curso")
        } else if !hace, let t = reloj {
            t.invalidate()
            reloj = nil
            if let a = actividad { ProcessInfo.processInfo.endActivity(a); actividad = nil }
        }
    }

    private func tic() {
        let fecha = ahora()
        guard conductor.sesion?.termino(en: fecha) == true else { return }
        cambiar { $0.tic(en: fecha) }
    }

    private func guardar() {
        guard let guardarEn else { return }
        let datos = conductor.preferencias.datos
        if guardarEn.data(forKey: Preferencias.clave) != datos { guardarEn.set(datos, forKey: Preferencias.clave) }
        // La cuenta de pausas va aparte y solo crece: nada de lo que pase aquí la hace retroceder.
        if conductor.pausas > guardarEn.integer(forKey: Maceta.clave) { guardarEn.set(conductor.pausas, forKey: Maceta.clave) }
        // Que la última hoja quedó sin verse también se guarda: así sale al abrir el panel aunque la app se haya cerrado.
        if guardarEn.bool(forKey: Maceta.clavePorVer) != hojaPorVer {
            if hojaPorVer { guardarEn.set(true, forKey: Maceta.clavePorVer) } else { guardarEn.removeObject(forKey: Maceta.clavePorVer) }
        }
    }
}
