import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Recorta un PNG desde su esquina de arriba a la izquierda. Lo usa herramientas/imagenes.sh.
//   recortar <entrada.png> <salida.png> <ancho> <alto>

func salir(_ mensaje: String) -> Never {
    FileHandle.standardError.write(Data((mensaje + "\n").utf8))
    exit(1)
}

let argumentos = CommandLine.arguments
guard argumentos.count == 5, let ancho = Int(argumentos[3]), let alto = Int(argumentos[4]), ancho > 0, alto > 0 else {
    salir("Uso: recortar <entrada.png> <salida.png> <ancho> <alto>")
}
guard let fuente = CGImageSourceCreateWithURL(URL(fileURLWithPath: argumentos[1]) as CFURL, nil),
      let imagen = CGImageSourceCreateImageAtIndex(fuente, 0, nil) else {
    salir("No pude leer \(argumentos[1]).")
}
guard ancho <= imagen.width, alto <= imagen.height else {
    salir("\(argumentos[1]) mide \(imagen.width) por \(imagen.height): no alcanza para un recorte de \(ancho) por \(alto).")
}
// En una CGImage el origen está arriba a la izquierda: el recorte parte del borde superior.
guard let recorte = imagen.cropping(to: CGRect(x: 0, y: 0, width: ancho, height: alto)),
      let destino = CGImageDestinationCreateWithURL(URL(fileURLWithPath: argumentos[2]) as CFURL,
                                                    UTType.png.identifier as CFString, 1, nil) else {
    salir("No pude preparar \(argumentos[2]).")
}
CGImageDestinationAddImage(destino, recorte, nil)
guard CGImageDestinationFinalize(destino) else { salir("No pude escribir \(argumentos[2]).") }
