// Mide lo que dibujan las figuras de "La ciencia" y lo deja escrito en Fuentes/Nucleo/FigurasMedidas.swift:
// la silueta de cada grabación y el espectro por octavas de cada ruido. Se corre desde la carpeta del proyecto
// (lo hace herramientas/figuras.sh) cada vez que cambia una grabación o un ruido.
import Foundation

let frecuencia = 48_000.0

func fallar(_ mensaje: String) -> Never {
    FileHandle.standardError.write(Data((mensaje + "\n").utf8))
    exit(1)
}

var lineas: [String] = [
    "// Archivo generado por herramientas/figuras.sh: no se edita a mano.",
    "// Son medidas de lo que suena. Las pruebas comprueban que sigan coincidiendo.",
    "",
    "enum FigurasMedidas {",
    "    /// El pico de cada tramo de los primeros \(Int(Figuras.segundosSilueta)) segundos de cada grabación, de 0 a 255.",
    "    static let siluetas: [String: [UInt8]] = [",
]

for grabacion in Catalogo.grabaciones {
    let url = URL(fileURLWithPath: "Recursos/Sonidos/\(grabacion.archivo).m4a")
    let muestra: Muestra
    do { muestra = try Muestra.cargar(url, frecuencia: frecuencia) } catch { fallar("\(url.path): \(error)") }
    let silueta = Figuras.silueta(de: muestra, frecuencia: frecuencia)
    lineas.append("        \"\(grabacion.archivo)\": [\(silueta.map(String.init).joined(separator: ", "))],")
    let media = silueta.reduce(0) { $0 + Int($1) } / max(1, silueta.count)
    print(String(format: "%-8@ %6.1f s   media de la silueta %3d de 255", grabacion.archivo as NSString,
                 Double(muestra.cuadros) / frecuencia, media))
}
lineas.append("    ]")
lineas.append("")
lineas.append("    /// El nivel de cada banda de una octava (\(Figuras.octavas.map { String(Int($0)) }.joined(separator: ", ")) Hz) frente a la de 1000 Hz, en dB.")
lineas.append("    static let bandas: [String: [Double]] = [")
for color in ColorRuido.allCases {
    let bandas = Figuras.bandas(de: color, frecuencia: frecuencia)
    lineas.append("        \"\(color.rawValue)\": [\(bandas.map { String(format: "%.2f", $0) }.joined(separator: ", "))],")
    print(String(format: "%-8@ %@   pendiente %+.2f dB por octava", color.rawValue as NSString,
                 bandas.map { String(format: "%+6.2f", $0) }.joined(separator: " "), Figuras.pendiente(bandas)))
}
lineas.append("    ]")
lineas.append("}")
lineas.append("")

let destino = URL(fileURLWithPath: "Fuentes/Nucleo/FigurasMedidas.swift")
do { try lineas.joined(separator: "\n").write(to: destino, atomically: true, encoding: .utf8) } catch { fallar("\(destino.path): \(error)") }
print("Escrito \(destino.path)")
