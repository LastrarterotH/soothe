// Las guías de respirar. Aquí se escribe la partitura de cada una (un archivo MIDI) y, después de que FluidSynth
// la toca con un vibráfono muestreado, se cortan los dos ciclos que la app necesita.
// Lo usa herramientas/sonidos/guias.sh. Las notas no están aquí: salen de `Guia`, en Fuentes/Nucleo.
import Foundation

/// Cómo se toca: el instrumento, cuánto dura cada nota y cómo se afina.
enum Vibrafono {
    /// El vibráfono de MuseScore General: banco 0, programa 11.
    static let banco = 0, programa = 11
    /// Cada tecla se suelta 2,4 segundos después de tocarla. Cuando la misma nota vuelve a sonar antes de eso
    /// (las que se repiten al sostener el aire en Caja, o el fa con que empieza la bajada), soltar la primera
    /// apaga también la que suena en ese momento: las repetidas quedan más cortas, como un toque seco.
    static let duracion = 2.4
    /// Cuánto de cada nota va a la reverberación, de 0 a 127.
    static let envio = 127

    /// Lo que desafina cada nota de ese vibráfono respecto de la afinación corriente (la = 440 Hz), en centésimas
    /// de semitono. Se midió tocando cada nota sola y sin reverberación, y buscando el pico de su fundamental y de
    /// sus tres armónicos siguientes. Las que comparten valor salen de una misma muestra del banco.
    static let desvio: [Int: Double] = [
        53: -0.10417741149970315, 55: -0.10441782490989421, 57: -0.1046829268922137,
        60: 0.9555724766228587, 62: 0.9038929347847057,
        65: -4.482588239424004,
        69: 5.677472264725587,
    ]

    /// Cuánto hay que correr una nota para que suene a `Guia.hercios`, en centésimas de semitono: lo que la separa
    /// la afinación del cuenco, menos lo que la muestra ya trae de desvío.
    static func correccion(_ nota: Int) -> Double {
        guard let medido = desvio[nota] else { fallar("No tengo medida la afinación de la nota \(nota) del vibráfono.") }
        let corriente = 440.0 * pow(2, Double(nota - 69) / 12)
        return 1200 * log2(Guia.hercios(nota) / corriente) - medido
    }
}

/// Un archivo MIDI mínimo (formato 0, una sola pista), con los tiempos en segundos.
struct Partitura {
    /// A 60 negras por minuto, una negra dura un segundo: 960 tics por segundo.
    static let ticsPorSegundo = 960
    /// El segundo en que suena la primera nota: antes van los ajustes de cada canal.
    static let inicio = 1.0
    /// Cuántas veces se escribe el ciclo. Con dos bastaría; las demás sirven para comprobar que se repite idéntico.
    static let vueltas = 6
    /// Segundos que se dejan después de la última vuelta, para que la cola se apague dentro del archivo.
    static let cola = 6.0
    /// Los canales que se usan, uno por nota distinta. El 9 queda fuera: es el de percusión.
    static let canales = [0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15]

    private var eventos: [(tic: Int, orden: Int, datos: [UInt8])] = []

    private mutating func poner(_ segundo: Double, _ orden: Int, _ datos: [Int]) {
        eventos.append((Int((max(0, segundo) * Double(Self.ticsPorSegundo)).rounded()), orden, datos.map { UInt8($0) }))
    }

    mutating func control(_ segundo: Double, canal: Int, _ numero: Int, _ valor: Int) {
        poner(segundo, 1, [0xB0 | canal, numero, max(0, min(127, valor))])
    }

    mutating func instrumento(_ segundo: Double, canal: Int, banco: Int, programa: Int) {
        poner(segundo, 0, [0xB0 | canal, 0, banco])
        poner(segundo, 0, [0xC0 | canal, programa])
    }

    /// Afinación fina de un canal, en centésimas de semitono (de −100 a +100). Es el parámetro registrado 1 de MIDI.
    mutating func afinar(_ segundo: Double, canal: Int, centesimas: Double) {
        let v = max(0, min(16_383, Int((8192 + centesimas / 100 * 8192).rounded())))
        for (numero, valor) in [(101, 0), (100, 1), (6, v >> 7), (38, v & 0x7F), (101, 127), (100, 127)] {
            poner(segundo, 0, [0xB0 | canal, numero, valor])
        }
    }

    mutating func nota(_ segundo: Double, canal: Int, _ nota: Int, fuerza: Int, dura: Double) {
        poner(segundo, 2, [0x90 | canal, nota, max(1, min(127, fuerza))])
        poner(segundo + dura, 3, [0x80 | canal, nota, 0])
    }

    /// El archivo entero. Un último evento en `hasta` fija cuánto dura.
    func archivo(hasta: Double) -> Data {
        var todos = eventos
        todos.append((Int((hasta * Double(Self.ticsPorSegundo)).rounded()), 9, [0xB0, 121, 0]))
        // Por tiempo; dentro del mismo tic, primero los ajustes, después las notas que empiezan y al final las que
        // terminan. Lo demás queda en el orden en que se escribió.
        let ordenados = todos.enumerated().sorted {
            ($0.element.tic, $0.element.orden, $0.offset) < ($1.element.tic, $1.element.orden, $1.offset)
        }.map(\.element)

        /// Un número en el formato de largo variable de MIDI: siete bits por byte, el más alto marca que sigue otro.
        func largoVariable(_ n: Int) -> [UInt8] {
            var trozos = [UInt8(n & 0x7F)]
            var resto = n >> 7
            while resto > 0 {
                trozos.append(UInt8(resto & 0x7F) | 0x80)
                resto >>= 7
            }
            return trozos.reversed()
        }
        func entero(_ n: Int, bytes: Int) -> [UInt8] { (0..<bytes).reversed().map { UInt8((n >> (8 * $0)) & 0xFF) } }

        var cuerpo: [UInt8] = [0x00, 0xFF, 0x51, 0x03] + entero(1_000_000, bytes: 3)      // un millón de microsegundos por negra
        var previo = 0
        for e in ordenados {
            cuerpo += largoVariable(e.tic - previo) + e.datos
            previo = e.tic
        }
        cuerpo += [0x00, 0xFF, 0x2F, 0x00]
        var salida = Data("MThd".utf8)
        salida.append(contentsOf: entero(6, bytes: 4) + entero(0, bytes: 2) + entero(1, bytes: 2) + entero(Self.ticsPorSegundo, bytes: 2))
        salida.append(contentsOf: Array("MTrk".utf8) + entero(cuerpo.count, bytes: 4) + cuerpo)
        return salida
    }

    /// La partitura de una guía: su ciclo, `vueltas` veces seguidas.
    init(_ guia: Guia) {
        // Cada nota distinta va en su propio canal, porque la afinación se corrige por canal.
        var canalDe: [Int: Int] = [:]
        for n in guia.notas where canalDe[n.nota] == nil {
            guard canalDe.count < Self.canales.count else { fallar("La guía usa más notas distintas que canales hay.") }
            let canal = Self.canales[canalDe.count]
            canalDe[n.nota] = canal
            instrumento(0, canal: canal, banco: Vibrafono.banco, programa: Vibrafono.programa)
            control(0, canal: canal, 7, 100)                    // volumen
            control(0, canal: canal, 10, 64)                    // al centro
            control(0, canal: canal, 91, Vibrafono.envio)       // reverberación
            control(0, canal: canal, 93, 0)                     // sin coro
            control(0, canal: canal, 11, 127)                   // expresión
            afinar(0, canal: canal, centesimas: Vibrafono.correccion(n.nota))
        }
        for vuelta in 0..<Self.vueltas {
            let base = Self.inicio + Double(vuelta) * guia.patron.ciclo
            for n in guia.notas {
                nota(base + n.segundo, canal: canalDe[n.nota] ?? 0, n.nota, fuerza: n.fuerza, dura: Vibrafono.duracion)
            }
        }
    }

    /// Cuánto dura el archivo de esa guía, en segundos.
    static func duracion(_ guia: Guia) -> Double { inicio + Double(vueltas) * guia.patron.ciclo + cola }
}

// MARK: Del render a la grabación

/// Cuadros que tarda FluidSynth en empezar a sonar desde el instante escrito en la partitura. Se midió en el render:
/// el golpe asoma a los 94 cuadros y a los 109 todavía no llega a medio paso de 16 bits. La grabación empieza ahí.
let retardoDelRender = 109

/// Lo más que pueden diferir dos ciclos seguidos del render para darlos por idénticos: dos pasos de 24 bits.
let toleranciaEntreCiclos: Float = 2.0 / 8_388_608

/// Los dos primeros ciclos de una guía, cortados de lo que tocó FluidSynth. El primero parte del silencio; el
/// segundo ya trae la cola del anterior y es el que la app repite. Para que esa repetición no tenga costura,
/// el segundo ciclo tiene que ser idéntico al tercero: si no lo es, esto falla en vez de entregar un bucle con salto.
func cortarGuia(_ guia: Guia, render: (izq: [Float], der: [Float]), nombre: String) -> (izq: [Float], der: [Float]) {
    let f = Double(frecuenciaEsperada)
    let n = Int((guia.patron.ciclo * f).rounded())
    let a = Int((Partitura.inicio * f).rounded()) + retardoDelRender
    guard render.izq.count >= a + 3 * n else {
        fallar("\(nombre): el render dura \(Double(render.izq.count) / f) s y hacen falta tres ciclos de \(guia.patron.ciclo) s.")
    }
    var mayor: Float = 0
    for i in (a + n)..<(a + 2 * n) {
        let izq: Float = abs(render.izq[i] - render.izq[i + n]), der: Float = abs(render.der[i] - render.der[i + n])
        mayor = max(mayor, max(izq, der))
    }
    guard mayor <= toleranciaEntreCiclos else {
        fallar("\(nombre): el segundo ciclo y el tercero difieren en \(mayor). El bucle tendría costura.")
    }
    // Antes de la primera nota no suena nada: si sonara, el corte estaría mal puesto.
    var antes: Float = 0
    for i in max(0, a - 2400)..<a { antes = max(antes, max(abs(render.izq[i]), abs(render.der[i]))) }
    guard antes < 1.0 / 32_768 else { fallar("\(nombre): hay sonido antes de la primera nota (\(antes)).") }
    return (Array(render.izq[a..<(a + 2 * n)]), Array(render.der[a..<(a + 2 * n)]))
}

/// Pasa a 16 bits con ruido de tramado: un ruido triangular de un paso de alto, sumado antes de redondear, que
/// convierte el error del redondeo en un soplo parejo y muy bajo en vez de distorsión sobre las colas.
/// La semilla es fija para que la grabación salga igual cada vez.
func tramar(_ izq: inout [Float], _ der: inout [Float], semilla: UInt32) {
    var azar = Azar(semilla: semilla)
    let paso: Float = 1.0 / 32_767
    for i in 0..<izq.count {
        izq[i] += (azar.unidad() - azar.unidad()) * paso
        der[i] += (azar.unidad() - azar.unidad()) * paso
    }
}

/// Escribe la partitura de cada guía en `carpeta`, con el nombre de su grabación.
func escribirPartituras(en carpeta: String) {
    for guia in Catalogo.guias {
        let ruta = "\(carpeta)/\(guia.archivo).mid"
        do { try Partitura(guia).archivo(hasta: Partitura.duracion(guia)).write(to: URL(fileURLWithPath: ruta)) }
        catch { fallar("\(ruta): \(error)") }
        print("  \(guia.archivo).mid: \(guia.notas.count) notas por ciclo de \(Int(guia.patron.ciclo)) s, \(Partitura.vueltas) vueltas")
    }
}

/// Lee de `carpeta` lo que FluidSynth tocó de cada guía (`<archivo>.render.wav`) y deja ahí mismo la grabación
/// lista para codificar (`<archivo>.wav`, 16 bits).
func prepararGuias(en carpeta: String) {
    var cortes: [(guia: Guia, izq: [Float], der: [Float])] = []
    for guia in Catalogo.guias {
        let ruta = "\(carpeta)/\(guia.archivo).render.wav"
        let corte = cortarGuia(guia, render: leer(ruta), nombre: guia.archivo)
        cortes.append((guia, corte.izq, corte.der))
    }
    // Una sola ganancia para las tres: es el mismo instrumento tocado con la misma fuerza. Sale de Marea, que queda
    // en la sonoridad objetivo medida sobre el ciclo que se repite; las otras quedan donde las dejan sus notas
    // (Caja, un poco más abajo: sus notas repetidas son más suaves).
    guard let marea = cortes.first(where: { $0.guia == Guia.marea }) else { fallar("Falta la guía de Marea para fijar el nivel.") }
    func repetido(_ c: (guia: Guia, izq: [Float], der: [Float])) -> (izq: [Float], der: [Float]) {
        let n = c.izq.count / 2
        return (Array(c.izq[n...]), Array(c.der[n...]))
    }
    let base = repetido(marea)
    let ganancia = Sonoridad.objetivo - Sonoridad.lufs(izq: base.izq, der: base.der)
    print(String(format: "  ganancia %+.2f dB para las tres", ganancia))
    for (i, c) in cortes.enumerated() {
        var izq = c.izq, der = c.der
        aplicar(lineal(ganancia), &izq, &der)
        let pico = Sonoridad.pico(izq: izq, der: der)
        // Con el volumen de su fila al máximo sube unos 6 dB: tiene que seguir bajo el techo del mezclador.
        guard pico < 0.45 else { fallar("\(c.guia.archivo): pico de \(pico), no deja margen.") }
        tramar(&izq, &der, semilla: 0x6A1A_0000 &+ UInt32(i))
        let n = izq.count / 2
        let bucle = (izq: Array(izq[n...]), der: Array(der[n...]))
        print(String(format: "  %@: %.0f s (dos ciclos de %.0f)   el ciclo que se repite: %.2f LUFS, momentánea máx %.2f   pico %.2f dBFS",
                     c.guia.archivo, Double(izq.count) / Double(frecuenciaEsperada), c.guia.patron.ciclo,
                     Sonoridad.lufs(izq: bucle.izq, der: bucle.der),
                     Sonoridad.momentaneaMaxima(izq: bucle.izq, der: bucle.der, frecuencia: Double(frecuenciaEsperada)),
                     db(Double(pico))))
        let ruta = "\(carpeta)/\(c.guia.archivo).wav"
        do { try ArchivoWAV.escribir(izq: izq, der: der, frecuencia: frecuenciaEsperada, en: URL(fileURLWithPath: ruta), bits: 16) }
        catch { fallar("\(ruta): \(error)") }
    }
}
