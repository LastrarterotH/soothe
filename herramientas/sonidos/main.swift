// Deja una grabación lista para la app: nivel parejo con las voces sintetizadas y picos bajo el tope.
// La usan herramientas/sonidos/preparar.sh (las grabaciones de otras personas) y herramientas/sonidos/guias.sh
// (las guías de respirar, que se tocan aquí: ver guias.swift). Se compila junto con Fuentes/Nucleo.
//
//   sonidos bucle <entrada.wav> <salida.wav> [LUFS] [tope]   grabación larga que suena en bucle (por defecto, Sonoridad.objetivo
//                                                           y tope de pico de -1 dBFS)
//   sonidos golpe <entrada.wav> <salida.wav> [LUFS]          un golpe con su cola (objetivo de sonoridad momentánea, por defecto -20)
//   sonidos medir <archivo.wav> ...                           solo informa
//   sonidos partituras <carpeta>                              escribe la partitura (MIDI) de cada guía de respirar
//   sonidos guias <carpeta>                                   corta y nivela lo que FluidSynth tocó de cada partitura
import Foundation

let frecuenciaEsperada = 48_000
/// Ningún pico pasa de aquí (dBFS), salvo que se pida otro tope: deja margen para lo que el codificador sube los picos.
let topePorDefecto = -1.0

func fallar(_ mensaje: String) -> Never {
    FileHandle.standardError.write(Data((mensaje + "\n").utf8))
    exit(1)
}

func db(_ lineal: Double) -> Double { lineal > 0 ? 20 * log10(lineal) : -.infinity }
func lineal(_ decibeles: Double) -> Double { pow(10, decibeles / 20) }

func leer(_ ruta: String) -> (izq: [Float], der: [Float]) {
    do {
        let w = try ArchivoWAV.leer(URL(fileURLWithPath: ruta))
        guard w.frecuencia == frecuenciaEsperada else { fallar("\(ruta): viene a \(w.frecuencia) Hz y la app usa \(frecuenciaEsperada).") }
        return (w.izq, w.der)
    } catch { fallar("\(ruta): \(error)") }
}

/// Limitador con anticipación: baja la ganancia solo alrededor de los picos que pasarían el tope, con rampas de `ventana` cuadros.
/// La ganancia de cada cuadro es el promedio de los mínimos de las ventanas que lo contienen, así ninguna muestra pasa el tope.
func limitar(_ izq: inout [Float], _ der: inout [Float], tope: Float, ventana: Int = 96) -> (tocados: Int, mayor: Double) {
    let n = izq.count
    var pedida = [Float](repeating: 1, count: n)
    var tocados = 0
    var menor: Float = 1
    for i in 0..<n {
        let a = max(abs(izq[i]), abs(der[i]))
        if a > tope { pedida[i] = tope / a; tocados += 1; menor = min(menor, pedida[i]) }
    }
    guard tocados > 0 else { return (0, 0) }
    // Mínimo de cada ventana [i, i + ventana], calculado solo cerca de los picos.
    var minimo = [Float](repeating: 1, count: n)
    for i in 0..<n where pedida[i] < 1 {
        for k in max(0, i - ventana)...i { minimo[k] = min(minimo[k], pedida[i]) }
    }
    // Promedio de los últimos `ventana + 1` mínimos.
    var suma = 0.0
    var cola = [Float](repeating: 1, count: ventana + 1)
    for k in 0...ventana { suma += Double(cola[k]) }
    var p = 0
    for i in 0..<n {
        suma += Double(minimo[i]) - Double(cola[p])
        cola[p] = minimo[i]
        p = (p + 1) % (ventana + 1)
        let g = Float(suma / Double(ventana + 1))
        if g < 1 { izq[i] *= g; der[i] *= g }
    }
    return (tocados, -db(Double(menor)))
}

func aplicar(_ ganancia: Double, _ izq: inout [Float], _ der: inout [Float]) {
    let g = Float(ganancia)
    for i in 0..<izq.count { izq[i] *= g; der[i] *= g }
}

func informe(_ nombre: String, _ izq: [Float], _ der: [Float]) {
    let f = Double(frecuenciaEsperada)
    let tramos = Sonoridad.energiaPorBloques(izq: izq, der: der, bloque: frecuenciaEsperada * 5)
        .map { $0 > 0 ? -0.691 + 10 * log10($0) : -99 }
    let rango = tramos.isEmpty ? "" : String(format: "   tramos de 5 s: %.1f a %.1f", tramos.min()!, tramos.max()!)
    print(String(format: "%@: %.1f s   %.2f LUFS   momentánea máx %.2f   pico %.2f dBFS   correlación %.2f%@",
                 nombre, Double(izq.count) / f, Sonoridad.lufs(izq: izq, der: der),
                 Sonoridad.momentaneaMaxima(izq: izq, der: der, frecuencia: f),
                 db(Double(Sonoridad.pico(izq: izq, der: der))), Sonoridad.correlacion(izq: izq, der: der), rango))
}

let a = Array(CommandLine.arguments.dropFirst())
guard let modo = a.first else {
    fallar("uso: sonidos bucle|golpe <entrada.wav> <salida.wav> [LUFS]  |  sonidos medir <archivo.wav> ...  |  sonidos partituras|guias <carpeta>")
}

switch modo {
case "medir":
    for ruta in a.dropFirst() {
        let (izq, der) = leer(ruta)
        informe((ruta as NSString).lastPathComponent, izq, der)
    }

case "bucle":
    guard (3...5).contains(a.count) else { fallar("uso: sonidos bucle <entrada.wav> <salida.wav> [LUFS] [tope]") }
    var (izq, der) = leer(a[1])
    let objetivo = a.count >= 4 ? (Double(a[3]) ?? Sonoridad.objetivo) : Sonoridad.objetivo
    let tope = a.count >= 5 ? (Double(a[4]) ?? topePorDefecto) : topePorDefecto
    let medido = Sonoridad.lufs(izq: izq, der: der)
    aplicar(lineal(objetivo - medido), &izq, &der)
    let (tocados, mayor) = limitar(&izq, &der, tope: Float(lineal(tope)))
    print(String(format: "  ganancia %+.2f dB; el limitador tocó %d muestras (hasta %.1f dB)", objetivo - medido, tocados, mayor))
    informe("  " + (a[2] as NSString).lastPathComponent, izq, der)
    do { try ArchivoWAV.escribir(izq: izq, der: der, frecuencia: frecuenciaEsperada, en: URL(fileURLWithPath: a[2]), bits: 24) }
    catch { fallar("\(a[2]): \(error)") }

case "golpe":
    guard a.count == 3 || a.count == 4 else { fallar("uso: sonidos golpe <entrada.wav> <salida.wav> [LUFS]") }
    var (izq, der) = leer(a[1])
    let objetivo = a.count == 4 ? (Double(a[3]) ?? -20) : -20
    // El golpe empieza de inmediato: se corta lo que hay antes, dejando 5 ms. El comienzo del golpe es el primer
    // cuadro que llega a 30 dB bajo el pico: un umbral fijo confunde el golpe con el aire de la sala donde se grabó.
    let umbral = Sonoridad.pico(izq: izq, der: der) * Float(lineal(-30))
    let primero = (0..<izq.count).first { abs(izq[$0]) > umbral || abs(der[$0]) > umbral } ?? 0
    let desde = max(0, primero - frecuenciaEsperada * 5 / 1000)
    izq.removeFirst(desde); der.removeFirst(desde)
    // Entrada de 2 ms y salida de 1,5 s, para que ni el comienzo ni el corte del final hagan clic.
    let entrada = min(izq.count, frecuenciaEsperada * 2 / 1000), salida = min(izq.count, frecuenciaEsperada * 3 / 2)
    for i in 0..<entrada {
        let g = Float(i) / Float(entrada)
        izq[i] *= g; der[i] *= g
    }
    for i in 0..<salida {
        let u = Float(i) / Float(salida)
        let g = 0.5 + 0.5 * cos(Float.pi * u)             // de 1 a 0, sin esquinas
        izq[izq.count - salida + i] *= g; der[der.count - salida + i] *= g
    }
    let medido = Sonoridad.momentaneaMaxima(izq: izq, der: der, frecuencia: Double(frecuenciaEsperada))
    let pico = db(Double(Sonoridad.pico(izq: izq, der: der)))
    // Un golpe no se limita: si el pico no deja llegar al objetivo, queda más abajo.
    let ganancia = min(objetivo - medido, -3 - pico)
    aplicar(lineal(ganancia), &izq, &der)
    print(String(format: "  recorté %.1f ms antes del golpe; ganancia %+.2f dB", Double(desde) * 1000 / Double(frecuenciaEsperada), ganancia))
    informe("  " + (a[2] as NSString).lastPathComponent, izq, der)
    do { try ArchivoWAV.escribir(izq: izq, der: der, frecuencia: frecuenciaEsperada, en: URL(fileURLWithPath: a[2]), bits: 24) }
    catch { fallar("\(a[2]): \(error)") }

case "partituras":
    guard a.count == 2 else { fallar("uso: sonidos partituras <carpeta>") }
    escribirPartituras(en: a[1])

case "guias":
    guard a.count == 2 else { fallar("uso: sonidos guias <carpeta>") }
    prepararGuias(en: a[1])

default:
    fallar("no conozco \"\(modo)\"")
}
