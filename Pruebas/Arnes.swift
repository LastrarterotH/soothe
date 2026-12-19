import Foundation

// Arnés mínimo de pruebas: sin dependencias, el mismo de Seer y Scour.

var fallos = 0, total = 0

struct Falla: Error, CustomStringConvertible {
    var description: String
}

func prueba(_ nombre: String, _ cuerpo: () throws -> Void) {
    total += 1
    do {
        try cuerpo()
        print("  ok    \(nombre)")
    } catch {
        fallos += 1
        print("  FALLA \(nombre): \(error)")
    }
    retenidas.removeAll()
}

// MARK: Vida de las voces

/// El mezclador no retiene las voces: en la app las mantiene vivas el motor mientras `usa(_:)` diga que sí.
/// En las pruebas se guardan aquí hasta que la prueba termina. Una variable local no alcanza:
/// Swift puede soltarla apenas deja de usarse, antes del final de su bloque.
private var retenidas: [AnyObject] = []

func viva<V: AnyObject>(_ objeto: V) -> V {
    retenidas.append(objeto)
    return objeto
}

/// Un valor que comparten dos hilos.
final class Compartido<T> {
    private var valor: T
    private let candado = NSLock()
    init(_ valor: T) { self.valor = valor }
    func leer() -> T {
        candado.lock(); defer { candado.unlock() }
        return valor
    }
    func cambiar(_ f: (inout T) -> Void) {
        candado.lock(); defer { candado.unlock() }
        f(&valor)
    }
}

func esperar(_ condicion: @autoclosure () -> Bool, _ mensaje: @autoclosure () -> String = "", linea: Int = #line) throws {
    if !condicion() {
        let m = mensaje()
        throw Falla(description: "línea \(linea)" + (m.isEmpty ? "" : ": " + m))
    }
}

func igual<T: Equatable>(_ a: T, _ b: T, linea: Int = #line) throws {
    if a != b { throw Falla(description: "línea \(linea): \(a) no es \(b)") }
}

func cerca(_ a: Double, _ b: Double, _ tolerancia: Double, linea: Int = #line) throws {
    if !(abs(a - b) <= tolerancia) { throw Falla(description: "línea \(linea): \(a) no está a \(tolerancia) de \(b)") }
}

// MARK: Ayudas de audio

let frecuenciaDePrueba = 48_000.0

/// Pide `segundos` de una voz, de a bloques, como lo hace el hilo de audio.
func generar(_ voz: Voz, segundos: Double, bloque: Int = 512) -> (izq: [Float], der: [Float]) {
    generar(voz, cuadros: Int(segundos * frecuenciaDePrueba), bloque: bloque)
}

func generar(_ voz: Voz, cuadros n: Int, bloque: Int = 512) -> (izq: [Float], der: [Float]) {
    var izq = [Float](repeating: 0, count: n), der = [Float](repeating: 0, count: n)
    izq.withUnsafeMutableBufferPointer { a in
        der.withUnsafeMutableBufferPointer { b in
            var hecho = 0
            while hecho < n {
                let m = min(bloque, n - hecho)
                voz.generar(izq: a.baseAddress! + hecho, der: b.baseAddress! + hecho, cuadros: m)
                hecho += m
            }
        }
    }
    return (izq, der)
}

/// Pide `cuadros` al mezclador, de a bloques.
func mezclar(_ m: Mezclador, cuadros n: Int, bloque: Int = 512) -> (izq: [Float], der: [Float]) {
    var izq = [Float](repeating: 0, count: n), der = [Float](repeating: 0, count: n)
    izq.withUnsafeMutableBufferPointer { a in
        der.withUnsafeMutableBufferPointer { b in
            var hecho = 0
            while hecho < n {
                let k = min(bloque, n - hecho)
                m.render(izq: a.baseAddress! + hecho, der: b.baseAddress! + hecho, cuadros: k)
                hecho += k
            }
        }
    }
    return (izq, der)
}

func mezclar(_ m: Mezclador, segundos: Double, bloque: Int = 512) -> (izq: [Float], der: [Float]) {
    mezclar(m, cuadros: Int(segundos * m.frecuencia), bloque: bloque)
}

/// Raíz de la energía media de un tramo, en decibeles.
func nivel(_ x: [Float], desde: Int = 0, hasta: Int? = nil) -> Double {
    let fin = min(x.count, hasta ?? x.count)
    guard fin > desde else { return -.infinity }
    var suma = 0.0
    for i in desde..<fin { suma += Double(x[i]) * Double(x[i]) }
    let media = suma / Double(fin - desde)
    return media > 0 ? 10 * log10(media) : -.infinity
}

/// Amplitud de la componente de `hercios` en la señal (un solo punto de la transformada de Fourier).
func amplitud(de x: [Float], en hercios: Double, frecuencia: Double = frecuenciaDePrueba) -> Double {
    var re = 0.0, im = 0.0
    let w = 2 * Double.pi * hercios / frecuencia
    for (n, v) in x.enumerated() {
        re += Double(v) * cos(w * Double(n))
        im -= Double(v) * sin(w * Double(n))
    }
    return 2 * (re * re + im * im).squareRoot() / Double(x.count)
}

/// Amplitud de la componente de `hercios` en un tramo de la señal, con ventana de Hann: lo que suena en otras
/// frecuencias casi no se cuela. Sirve para saber si una nota está sonando en ese momento.
func parcial(_ x: [Float], hercios: Double, desde: Int, cuadros n: Int, frecuencia: Double = frecuenciaDePrueba) -> Double {
    guard n > 1, desde >= 0, desde + n <= x.count else { return 0 }
    var re = 0.0, im = 0.0, peso = 0.0
    let w = 2 * Double.pi * hercios / frecuencia
    for k in 0..<n {
        let ventana = 0.5 - 0.5 * cos(2 * Double.pi * (Double(k) + 0.5) / Double(n))
        let v = Double(x[desde + k]) * ventana
        re += v * cos(w * Double(k))
        im -= v * sin(w * Double(k))
        peso += ventana
    }
    return 2 * (re * re + im * im).squareRoot() / peso
}

/// La frecuencia que más suena en un tramo, buscada alrededor de `cerca` (hasta `margen` hercios a cada lado):
/// primero a pasos de medio hercio y después, alrededor del mejor, de dos centésimas de hercio.
func frecuenciaMayor(_ x: [Float], cerca: Double, margen: Double, desde: Int, cuadros: Int) -> Double {
    func mejor(_ centro: Double, _ radio: Double, _ paso: Double) -> Double {
        var elegida = centro, mayor = -1.0
        var f = centro - radio
        while f <= centro + radio {
            let a = parcial(x, hercios: f, desde: desde, cuadros: cuadros)
            if a > mayor { mayor = a; elegida = f }
            f += paso
        }
        return elegida
    }
    return mejor(mejor(cerca, margen, 0.5), 0.5, 0.02)
}

/// Cuántas centésimas de semitono separan dos frecuencias.
func centesimas(_ a: Double, de b: Double) -> Double { 1200 * log2(a / b) }

/// Una voz que entrega siempre el mismo valor en cada lado. Cuenta cuántos cuadros le pidieron.
final class VozFija: Voz {
    let izquierda: Float, derecha: Float
    private let sola: Bool
    private(set) var pedidos = 0
    init(_ izquierda: Float, _ derecha: Float, entraSola: Bool = false) {
        self.izquierda = izquierda
        self.derecha = derecha
        sola = entraSola
    }
    convenience init(_ valor: Float) { self.init(valor, valor) }
    override var entraSola: Bool { sola }
    override func generar(izq: UnsafeMutablePointer<Float>, der: UnsafeMutablePointer<Float>, cuadros: Int) {
        for i in 0..<cuadros { izq[i] = izquierda; der[i] = derecha }
        pedidos += cuadros
    }
}

/// Una voz que anota si le piden cuadros después de que quien la creó la dio por soltada.
/// Sirve para comprobar el contrato del mezclador sin soltar memoria de verdad.
final class VozVigilada: Voz {
    let valor: Float
    private let estado = Compartido((soltada: false, pedidosDespues: 0, pedidos: 0))
    init(_ valor: Float) { self.valor = valor }

    /// Lo que haría el motor: dejar de guardarla.
    func soltar() { estado.cambiar { $0.soltada = true } }
    var soltada: Bool { estado.leer().soltada }
    var pedidosDespues: Int { estado.leer().pedidosDespues }
    var pedidos: Int { estado.leer().pedidos }

    override func generar(izq: UnsafeMutablePointer<Float>, der: UnsafeMutablePointer<Float>, cuadros: Int) {
        estado.cambiar {
            $0.pedidos += 1
            if $0.soltada { $0.pedidosDespues += 1 }
        }
        for i in 0..<cuadros { izq[i] = valor; der[i] = valor }
    }
}

/// Una grabación de prueba hecha con una función: `f(i)` da el valor del cuadro `i` entre −1 y 1.
func muestraDePrueba(cuadros: Int, _ f: (Int) -> Double) -> Muestra {
    let m = Muestra(cuadros: cuadros)
    for i in 0..<cuadros {
        let v = Int16(max(-32_768, min(32_767, (f(i) * 32_767).rounded())))
        m.izq[i] = v
        m.der[i] = v
    }
    return m
}
