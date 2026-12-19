import Foundation

/// Una voz: algo que suena. El hilo de audio le pide cuadros, así que `generar` no reserva memoria, no espera
/// y no llama al sistema. Cada voz se usa en una sola capa del mezclador.
class Voz {
    /// Escribe `cuadros` muestras en `izq` y `der`.
    func generar(izq: UnsafeMutablePointer<Float>, der: UnsafeMutablePointer<Float>, cuadros: Int) {
        for i in 0..<cuadros { izq[i] = 0; der[i] = 0 }
    }

    /// Verdadero cuando una voz de una sola pasada ya terminó.
    var terminada: Bool { false }

    /// Verdadero si la voz parte del silencio y trae su propio comienzo (un golpe). El mezclador la deja entrar
    /// de inmediato: con un fundido de entrada, el primer golpe sonaría apagado.
    var entraSola: Bool { false }

    /// Si la voz necesita su pista despejada para empezar: en cuántos segundos, a lo más, tiene que salir lo que
    /// sonaba ahí. Con `nil` le da igual, y lo que sale se cruza con ella durante el fundido que se pida.
    var despeje: Double? { nil }
}

/// Ganancias que dejan cada voz cerca de `Sonoridad.objetivo`. Se midieron con `Soothe --medir` y las vigilan las pruebas.
enum Calibracion {
    static let blanco: Float = 0.0538
    static let rosa: Float = 0.0311
    static let manto: Float = 0.00099
    static let binauralTono: Float = 0.0702
    static let binauralFondo: Float = 0.0062
    static let monoauralTono: Float = 0.0496
}

// MARK: Ruido

enum ColorRuido: String, CaseIterable { case manto, rosa, blanco }

/// Ruido de banda ancha. Los dos lados comparten una parte del ruido (correlación 0,3): envuelve sin sonar "dentro de la cabeza".
/// - blanco: la misma energía en cada hercio.
/// - rosa: cae 3 dB por octava (la misma energía en cada octava).
/// - manto: sus niveles por banda de octava caen 5 dB por octava entre 125 y 8000 Hz. Es el espectro de referencia
///   del enmascaramiento de voces en oficinas (Hongisto y cols., 2017). Más grave y más suave que el rosa.
final class VozRuido: Voz {
    static let comun: Float = 0.5477226      // √0,3
    static let propia: Float = 0.8366600     // √0,7

    private var azarComun: Azar, azarIzq: Azar, azarDer: Azar
    private let pendienteIzq: Pendiente?, pendienteDer: Pendiente?
    private var altosIzq: Bicuadrado, altosDer: Bicuadrado
    private var continuaIzq: QuitaContinua, continuaDer: QuitaContinua
    private let conBanda: Bool
    private let ganancia: Float

    init(color: ColorRuido, frecuencia: Double, semilla: UInt32 = 0x5007_4E01) {
        azarComun = Azar(semilla: semilla)
        azarIzq = Azar(semilla: semilla &* 2_654_435_761 &+ 1)
        azarDer = Azar(semilla: semilla &* 40_503 &+ 977)
        continuaIzq = QuitaContinua(corte: 12, frecuencia: frecuencia)
        continuaDer = QuitaContinua(corte: 12, frecuencia: frecuencia)
        // Solo el manto lleva corte de graves: bajo 125 Hz el espectro de referencia ya no pide energía.
        altosIzq = .pasaAltos(corte: 80, q: 0.85, frecuencia: frecuencia)
        altosDer = altosIzq
        switch color {
        case .blanco:
            pendienteIzq = nil; pendienteDer = nil
            conBanda = false
            ganancia = Calibracion.blanco
        case .rosa:
            pendienteIzq = Pendiente(dbPorOctava: 3.0103, desde: 15, hasta: 15_360, frecuencia: frecuencia)
            pendienteDer = Pendiente(dbPorOctava: 3.0103, desde: 15, hasta: 15_360, frecuencia: frecuencia)
            conBanda = false
            ganancia = Calibracion.rosa
        case .manto:
            pendienteIzq = Pendiente(dbPorOctava: 8.0103, desde: 31, hasta: 15_872, frecuencia: frecuencia)
            pendienteDer = Pendiente(dbPorOctava: 8.0103, desde: 31, hasta: 15_872, frecuencia: frecuencia)
            conBanda = true
            ganancia = Calibracion.manto
        }
    }

    override func generar(izq: UnsafeMutablePointer<Float>, der: UnsafeMutablePointer<Float>, cuadros: Int) {
        for i in 0..<cuadros {
            let c = azarComun.ruido() * Self.comun
            var a = c + azarIzq.ruido() * Self.propia
            var b = c + azarDer.ruido() * Self.propia
            if let p = pendienteIzq, let q = pendienteDer {
                a = continuaIzq.paso(p.paso(a))
                b = continuaDer.paso(q.paso(b))
            }
            if conBanda {
                a = altosIzq.paso(a)
                b = altosDer.paso(b)
            }
            izq[i] = a * ganancia
            der[i] = b * ganancia
        }
    }
}

// MARK: Pulsos binaurales

/// Dos tonos puros, uno por oído, de frecuencias cercanas: el cerebro percibe un latido a la diferencia entre las dos.
/// Necesita audífonos. Debajo va un fondo rosa muy tenue.
final class VozBinaural: Voz {
    private var faseIzq: Double = 0, faseDer: Double = 0
    private let pasoIzq: Double, pasoDer: Double
    private let fondo: VozRuido
    private let tono: Float

    init(izquierda: Double, derecha: Double, frecuencia: Double) {
        pasoIzq = 2 * Double.pi * izquierda / frecuencia
        pasoDer = 2 * Double.pi * derecha / frecuencia
        fondo = VozRuido(color: .rosa, frecuencia: frecuencia, semilla: 0xB1AA_0021)
        tono = Calibracion.binauralTono
    }

    override func generar(izq: UnsafeMutablePointer<Float>, der: UnsafeMutablePointer<Float>, cuadros: Int) {
        fondo.generar(izq: izq, der: der, cuadros: cuadros)
        let escalaFondo = Calibracion.binauralFondo / Calibracion.rosa
        for i in 0..<cuadros {
            izq[i] = izq[i] * escalaFondo + Float(sin(faseIzq)) * tono
            der[i] = der[i] * escalaFondo + Float(sin(faseDer)) * tono
            faseIzq += pasoIzq
            faseDer += pasoDer
            if faseIzq > 2 * Double.pi { faseIzq -= 2 * Double.pi }
            if faseDer > 2 * Double.pi { faseDer -= 2 * Double.pi }
        }
    }
}

// MARK: Pulsos monoaurales

/// Dos tonos puros mezclados en los dos oídos y separados por unos pocos hercios: al sumarse, el volumen late a la
/// diferencia entre los dos. El latido existe en el aire, así que se oye sin audífonos.
/// El centro de los dos tonos sube despacio de una frecuencia a otra y vuelve a bajar, como el estímulo de
/// Chaieb y cols. (2017). Debajo va el mismo fondo rosa tenue del binaural.
final class VozMonoaural: Voz {
    private let pulso: Double, desde: Double, hasta: Double, tramo: Double
    private let frecuencia: Double
    private var tiempo: Double = 0
    private var faseGrave: Double = 0, faseAguda: Double = 0
    private let fondo: VozRuido
    private let tono: Float

    init(pulso: Double, desde: Double, hasta: Double, tramo: Double, frecuencia: Double) {
        self.pulso = pulso
        self.desde = desde
        self.hasta = hasta
        self.tramo = max(0.001, tramo)
        self.frecuencia = frecuencia
        fondo = VozRuido(color: .rosa, frecuencia: frecuencia, semilla: 0x3040_0A17)
        tono = Calibracion.monoauralTono
    }

    /// El centro de los dos tonos a los `t` segundos: sube en línea recta de `desde` a `hasta` durante `tramo`
    /// segundos y baja igual en los siguientes.
    static func centro(en t: Double, desde: Double, hasta: Double, tramo: Double) -> Double {
        let vuelta = 2 * tramo
        guard vuelta > 0 else { return desde }
        var u = t.truncatingRemainder(dividingBy: vuelta)
        if u < 0 { u += vuelta }
        let avance = u <= tramo ? u / tramo : 2 - u / tramo
        return desde + (hasta - desde) * avance
    }

    override func generar(izq: UnsafeMutablePointer<Float>, der: UnsafeMutablePointer<Float>, cuadros: Int) {
        fondo.generar(izq: izq, der: der, cuadros: cuadros)
        let escalaFondo = Calibracion.binauralFondo / Calibracion.rosa
        let dosPi = 2 * Double.pi
        let porCuadro = dosPi / frecuencia
        for i in 0..<cuadros {
            let centro = Self.centro(en: tiempo, desde: desde, hasta: hasta, tramo: tramo)
            let s = Float(sin(faseGrave) + sin(faseAguda)) * tono
            izq[i] = izq[i] * escalaFondo + s
            der[i] = der[i] * escalaFondo + s
            faseGrave += (centro - pulso / 2) * porCuadro
            faseAguda += (centro + pulso / 2) * porCuadro
            if faseGrave > dosPi { faseGrave -= dosPi }
            if faseAguda > dosPi { faseAguda -= dosPi }
            tiempo += 1 / frecuencia
        }
        // El tiempo solo importa dentro de una ida y vuelta: así no pierde precisión en pausas largas.
        if tiempo >= 2 * tramo { tiempo -= 2 * tramo }
    }
}

// MARK: Grabaciones

/// Una grabación en memoria: dos canales de 16 bits a la frecuencia del mezclador. No cambia después de creada,
/// así que varias voces pueden leerla a la vez.
final class Muestra {
    private(set) var cuadros: Int
    let izq: UnsafeMutablePointer<Int16>
    let der: UnsafeMutablePointer<Int16>
    /// Lleva la grabación a la sonoridad objetivo (incluye el paso de 16 bits a ±1).
    var ganancia: Float = 1.0 / 32_768.0

    init(cuadros: Int) {
        self.cuadros = max(0, cuadros)
        izq = .allocate(capacity: max(1, cuadros))
        der = .allocate(capacity: max(1, cuadros))
        izq.initialize(repeating: 0, count: max(1, cuadros))
        der.initialize(repeating: 0, count: max(1, cuadros))
    }

    deinit {
        izq.deallocate()
        der.deallocate()
    }

    /// Acorta la grabación. Solo al armarla, antes de que alguna voz la lea
    /// (si el archivo trajo menos cuadros de los que anunciaba, no queda silencio al final).
    func recortar(a total: Int) {
        cuadros = max(0, min(cuadros, total))
    }
}

/// Una grabación en bucle. La cola se funde con el comienzo durante `cruce` cuadros (fundido de igual potencia),
/// así el empalme no se oye.
final class VozBucle: Voz {
    private let muestra: Muestra
    private let cruce: Int
    private var posicion: Int

    init(muestra: Muestra, cruce: Int, desde: Int = 0) {
        self.muestra = muestra
        self.cruce = max(0, min(cruce, muestra.cuadros / 2))
        self.posicion = max(0, min(desde, max(0, muestra.cuadros - 1)))
    }

    /// Cada cuánto se repite el bucle, en cuadros.
    var periodo: Int { muestra.cuadros - cruce }

    override func generar(izq: UnsafeMutablePointer<Float>, der: UnsafeMutablePointer<Float>, cuadros: Int) {
        let total = muestra.cuadros
        guard total > 1 else { super.generar(izq: izq, der: der, cuadros: cuadros); return }
        let inicioCruce = total - cruce
        let g = muestra.ganancia
        for i in 0..<cuadros {
            if posicion < inicioCruce {
                izq[i] = Float(muestra.izq[posicion]) * g
                der[i] = Float(muestra.der[posicion]) * g
            } else {
                let k = posicion - inicioCruce
                let u = (Float(k) + 0.5) / Float(cruce) * (Float.pi / 2)
                let sale = cos(u), entra = sin(u)
                izq[i] = (Float(muestra.izq[posicion]) * sale + Float(muestra.izq[k]) * entra) * g
                der[i] = (Float(muestra.der[posicion]) * sale + Float(muestra.der[k]) * entra) * g
            }
            posicion += 1
            if posicion >= total { posicion = cruce }
        }
    }
}

/// La guía de respirar: la grabación de las notas de vibráfono que marcan un patrón, dos ciclos seguidos.
/// El primero parte del silencio, como quien empieza a tocar. El segundo ya trae la cola de las notas anteriores
/// y es el que se repite: su final sigue en su propio comienzo sin que haga falta fundir nada, porque así viene
/// preparada la grabación (`herramientas/sonidos/guias.sh` lo comprueba cuadro por cuadro).
final class VozGuia: Voz {
    /// Segundos de silencio antes de la primera nota. Cuando una pausa parte del silencio, el volumen general
    /// tarda unas décimas en abrirse: sin esta espera, la primera nota sonaría apagada. Es la del primer toque del cuenco.
    static let espera = 0.25

    private let muestra: Muestra
    private let vuelta: Int      // el cuadro donde empieza el ciclo que se repite
    private var falta: Int       // cuadros de silencio que quedan antes de la primera nota
    private var posicion = 0

    /// `ciclo` es lo que dura un ciclo del patrón, en cuadros.
    init(muestra: Muestra, ciclo: Int, frecuencia: Double) {
        self.muestra = muestra
        // Una grabación más corta que un ciclo se repite entera.
        vuelta = max(0, muestra.cuadros - max(1, ciclo))
        falta = max(0, Int(Self.espera * frecuencia))
    }

    override var entraSola: Bool { true }

    /// Una guía marca un ritmo con notas: si otra guía siguiera sonando en su fila (la que reemplaza, o una que
    /// todavía se está yendo), se cruzarían dos ritmos. La anterior sale antes de la primera nota de esta.
    override var despeje: Double? { Fundido.relevoGuia }

    /// Cada cuánto se repite, en cuadros.
    var periodo: Int { muestra.cuadros - vuelta }

    override func generar(izq: UnsafeMutablePointer<Float>, der: UnsafeMutablePointer<Float>, cuadros: Int) {
        let total = muestra.cuadros
        guard total > 0 else { super.generar(izq: izq, der: der, cuadros: cuadros); return }
        let g = muestra.ganancia
        for i in 0..<cuadros {
            if falta > 0 {
                falta -= 1
                izq[i] = 0
                der[i] = 0
            } else {
                izq[i] = Float(muestra.izq[posicion]) * g
                der[i] = Float(muestra.der[posicion]) * g
                posicion += 1
                if posicion >= total { posicion = vuelta }
            }
        }
    }
}

/// Una grabación corta tocada una vez (la campana del final).
final class VozGolpe: Voz {
    private let muestra: Muestra
    private let nivel: Float
    private var posicion = 0

    init(muestra: Muestra, nivel: Float = 1) {
        self.muestra = muestra
        self.nivel = nivel
    }

    override var terminada: Bool { posicion >= muestra.cuadros }
    override var entraSola: Bool { true }

    override func generar(izq: UnsafeMutablePointer<Float>, der: UnsafeMutablePointer<Float>, cuadros: Int) {
        let g = muestra.ganancia * nivel
        for i in 0..<cuadros {
            if posicion < muestra.cuadros {
                izq[i] = Float(muestra.izq[posicion]) * g
                der[i] = Float(muestra.der[posicion]) * g
                posicion += 1
            } else {
                izq[i] = 0
                der[i] = 0
            }
        }
    }
}

/// La misma grabación tocada cada tanto, con las colas superpuestas: un cuenco que alguien hace sonar sin apuro.
/// El tiempo entre un toque y otro y su fuerza varían un poco, para que no suene a máquina.
final class VozGolpes: Voz {
    private static let simultaneos = 4

    private let muestra: Muestra
    private let minimo: Int, maximo: Int          // cuadros entre toques
    private var azar: Azar
    private var espera: Int
    private let posiciones: UnsafeMutablePointer<Int>
    private let niveles: UnsafeMutablePointer<Float>

    init(muestra: Muestra, cadaMinimo: Double, cadaMaximo: Double, frecuencia: Double, semilla: UInt32 = 0xC0E_2C05) {
        self.muestra = muestra
        minimo = max(1, Int(cadaMinimo * frecuencia))
        maximo = max(minimo, Int(cadaMaximo * frecuencia))
        azar = Azar(semilla: semilla)
        espera = Int(0.25 * frecuencia)
        posiciones = .allocate(capacity: Self.simultaneos)
        niveles = .allocate(capacity: Self.simultaneos)
        posiciones.initialize(repeating: -1, count: Self.simultaneos)
        niveles.initialize(repeating: 0, count: Self.simultaneos)
    }

    deinit {
        posiciones.deallocate()
        niveles.deallocate()
    }

    override var entraSola: Bool { true }

    private func tocar() {
        // Ocupa un lugar libre; si no hay, el del toque más viejo (el que va más avanzado).
        var lugar = 0, masAvanzado = -1
        for j in 0..<Self.simultaneos {
            if posiciones[j] < 0 { lugar = j; masAvanzado = Int.max; break }
            if posiciones[j] > masAvanzado { masAvanzado = posiciones[j]; lugar = j }
        }
        posiciones[lugar] = 0
        let sorteo = Self.sortear(&azar, minimo: minimo, maximo: maximo)
        niveles[lugar] = sorteo.nivel
        espera = sorteo.espera
    }

    /// Lo que se decide en cada toque: su fuerza y cuántos cuadros faltan para el siguiente.
    private static func sortear(_ azar: inout Azar, minimo: Int, maximo: Int) -> (nivel: Float, espera: Int) {
        let nivel = 0.62 + 0.38 * azar.unidad()
        let espera = minimo + Int(Float(maximo - minimo) * azar.unidad())
        return (nivel, espera)
    }

    /// Cuándo cae cada toque (en segundos) y con qué fuerza, tal como los da la voz con esa semilla.
    /// Lo usa la figura del cuenco en "La ciencia": dibuja los mismos toques que suenan.
    static func toques(cadaMinimo: Double, cadaMaximo: Double, frecuencia: Double, hasta segundos: Double,
                       semilla: UInt32 = 0xC0E_2C05) -> [(segundo: Double, nivel: Double)] {
        let minimo = max(1, Int(cadaMinimo * frecuencia))
        let maximo = max(minimo, Int(cadaMaximo * frecuencia))
        var azar = Azar(semilla: semilla)
        var cuadro = Int(0.25 * frecuencia)
        var salida: [(segundo: Double, nivel: Double)] = []
        while Double(cuadro) / frecuencia < segundos {
            let sorteo = sortear(&azar, minimo: minimo, maximo: maximo)
            salida.append((Double(cuadro) / frecuencia, Double(sorteo.nivel)))
            cuadro += sorteo.espera
        }
        return salida
    }

    override func generar(izq: UnsafeMutablePointer<Float>, der: UnsafeMutablePointer<Float>, cuadros: Int) {
        let g = muestra.ganancia
        for i in 0..<cuadros {
            if espera <= 0 { tocar() }
            espera -= 1
            var a: Float = 0, b: Float = 0
            for j in 0..<Self.simultaneos {
                let p = posiciones[j]
                if p >= 0 {
                    a += Float(muestra.izq[p]) * niveles[j]
                    b += Float(muestra.der[p]) * niveles[j]
                    posiciones[j] = p + 1 < muestra.cuadros ? p + 1 : -1
                }
            }
            izq[i] = a * g
            der[i] = b * g
        }
    }
}
