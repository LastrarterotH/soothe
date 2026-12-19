// Mide cada voz sintetizada: sonoridad, pico, correlación entre canales y pendiente del espectro.
// Sirve para ajustar `Calibracion`. Se compila junto con Fuentes/Nucleo (ver herramientas/medir.sh).
import Foundation

let frecuencia = 48_000.0

func generar(_ voz: Voz, segundos: Double) -> ([Float], [Float]) {
    let n = Int(segundos * frecuencia)
    var izq = [Float](repeating: 0, count: n), der = [Float](repeating: 0, count: n)
    izq.withUnsafeMutableBufferPointer { a in
        der.withUnsafeMutableBufferPointer { b in
            var hecho = 0
            while hecho < n {
                let m = min(512, n - hecho)
                voz.generar(izq: a.baseAddress! + hecho, der: b.baseAddress! + hecho, cuadros: m)
                hecho += m
            }
        }
    }
    return (izq, der)
}

func informe(_ nombre: String, _ voz: Voz, segundos: Double = 30, desde: Double = 125, hasta: Double = 8000) {
    let (a, b) = generar(voz, segundos: segundos)
    let l = Sonoridad.lufs(izq: a, der: b)
    let p = Sonoridad.pico(izq: a, der: b)
    let c = Sonoridad.correlacion(izq: a, der: b)
    let m = Sonoridad.pendiente(a, desde: desde, hasta: hasta, frecuencia: frecuencia)
    print(String(format: "%-12@ %7.2f LUFS   pico %.3f   correlación %5.2f   pendiente %6.2f dB/oct   (falta %+.2f dB)",
                 nombre as NSString, l, p, c, m, Sonoridad.objetivo - l))
    if CommandLine.arguments.count > 1 {
        let carpeta = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try? FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        try? ArchivoWAV.escribir(izq: a, der: b, frecuencia: Int(frecuencia), en: carpeta.appendingPathComponent("\(nombre).wav"))
    }
}

/// Niveles por banda de octava, relativos a la banda de 1 kHz.
func bandas(_ nombre: String, _ voz: Voz) {
    let (a, _) = generar(voz, segundos: 40)
    let e = Sonoridad.espectro(a)
    let base = Sonoridad.nivelOctava(e, centro: 1000, frecuencia: frecuencia)
    let texto = [63.0, 125, 250, 500, 1000, 2000, 4000, 8000, 16000].map {
        String(format: "%.0f Hz %+.1f", $0, Sonoridad.nivelOctava(e, centro: $0, frecuencia: frecuencia) - base)
    }.joined(separator: "  ")
    print("  bandas de \(nombre): \(texto)")
}

informe("blanco", VozRuido(color: .blanco, frecuencia: frecuencia))
informe("rosa", VozRuido(color: .rosa, frecuencia: frecuencia))
informe("manto", VozRuido(color: .manto, frecuencia: frecuencia))
bandas("manto", VozRuido(color: .manto, frecuencia: frecuencia))
bandas("rosa", VozRuido(color: .rosa, frecuencia: frecuencia))
informe("alfa", VozBinaural(izquierda: 200, derecha: 209.3, frecuencia: frecuencia))
informe("theta", VozBinaural(izquierda: 250, derecha: 256, frecuencia: frecuencia))
informe("pulso", VozMonoaural(pulso: 10, desde: 110, hasta: 220, tramo: 60, frecuencia: frecuencia), segundos: 120)
informe("pulso-grave", VozMonoaural(pulso: 10, desde: 110, hasta: 110, tramo: 60, frecuencia: frecuencia), segundos: 30)
informe("pulso-agudo", VozMonoaural(pulso: 10, desde: 220, hasta: 220, tramo: 60, frecuencia: frecuencia), segundos: 30)
