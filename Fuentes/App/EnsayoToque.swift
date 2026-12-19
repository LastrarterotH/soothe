import AppKit
import SwiftUI

/// `Soothe --toque [carpeta]`: comprueba que un clic en cualquier punto del panel le llegue al panel
/// (y lo mismo con la bienvenida, "La ciencia" y la ventanita de la Onda).
///
/// En macOS 27 pasó esto: con el cursor sobre un sonido aparece su resalte gris, y el sistema daba ese resalte por
/// transparente para los clics. Un clic dentro del aro del sonido, o junto a su nombre, se iba a la app de atrás y el
/// panel se cerraba como con un clic afuera. Lo mismo con los filetes y la pista de los deslizadores.
///
/// El ensayo abre las ventanas de verdad, a la vista, y le pregunta al sistema, punto por punto, qué ventana recibiría
/// un clic ahí: es la misma regla con que macOS reparte los clics. No mueve el mouse, no hace clic, no toma el teclado,
/// no se oye nada y no guarda nada. Con una carpeta, deja en ella un mapa en PNG de cada medición: en rojo, los puntos
/// que perderían el clic.
///
/// Si una pasada encuentra puntos perdidos, la repite: lo que falla en una y en otra no fue algo de un momento que
/// tapó la pantalla (Mission Control, un cambio de escritorio); lo que falla en todas es de la ventana. Al final mide
/// de control el mismo panel sin el arreglo, para saber si este macOS sigue perdiendo clics.
///   --fino            mide punto por punto (si no, cada 2 pt)
///   --icono x,y,a,h   dónde está el ícono de la barra, en coordenadas de pantalla (si no, arriba a la derecha de la
///                     pantalla donde está el cursor)
@MainActor
enum EnsayoToque {
    /// Lo que salió de medir una ventana una vez.
    private struct Medicion {
        var ancho: Int
        var alto: Int
        var paso: Int
        /// Por cada punto medido, de arriba abajo y de izquierda a derecha: si el clic le llega a la ventana,
        /// si el punto cuenta (está dentro de lo que la ventana dibuja) y qué ventana recibiría el clic.
        var llega: [Bool] = []
        var cuenta: [Bool] = []
        var adonde: [Int] = []
        var medidos = 0
        var perdidos = 0
        /// A qué ventanas se irían los clics perdidos.
        var destinos: [Int: Int] = [:]
        var caja = CGRect.null

        /// Saca las cuentas de lo anotado punto por punto.
        mutating func resumir() {
            medidos = 0; perdidos = 0; destinos = [:]; caja = .null
            var i = 0
            for y in stride(from: 0, to: alto, by: paso) {
                for x in stride(from: 0, to: ancho, by: paso) {
                    defer { i += 1 }
                    guard cuenta[i] else { continue }
                    medidos += 1
                    guard !llega[i] else { continue }
                    perdidos += 1
                    destinos[adonde[i], default: 0] += 1
                    caja = caja.union(CGRect(x: x, y: y, width: paso, height: paso))
                }
            }
        }
    }

    /// Lo que falló en todas las pasadas: un punto que llegó en alguna no cuenta como perdido.
    private static func enComun(_ pasadas: [Medicion]) -> Medicion {
        guard var m = pasadas.last else { return Medicion(ancho: 0, alto: 0, paso: 1) }
        for otra in pasadas.dropLast() where otra.llega.count == m.llega.count {
            for i in m.llega.indices where otra.llega[i] { m.llega[i] = true }
        }
        m.resumir()
        return m
    }

    static func correr(_ a: [String]) -> Bool {
        setvbuf(stdout, nil, _IOLBF, 0)
        var fallas = 0
        func pasar(_ segundos: Double) { RunLoop.main.run(until: Date().addingTimeInterval(segundos)) }

        var argumentos = a
        let fino = argumentos.contains("--fino")
        argumentos.removeAll { $0 == "--fino" }
        var icono: CGRect?
        if let i = argumentos.firstIndex(of: "--icono"), i + 1 < argumentos.count {
            let n = argumentos[i + 1].split(separator: ",").compactMap { Double($0) }
            if n.count == 4 { icono = CGRect(x: n[0], y: n[1], width: n[2], height: n[3]) }
            argumentos.removeSubrange(i...(i + 1))
        }
        let carpeta = argumentos.first.map { URL(fileURLWithPath: $0, isDirectory: true) }
        if let carpeta { try? FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true) }

        // Bajo la barra de menús, arriba a la derecha de la pantalla donde está el cursor: ahí vive el ícono.
        let raton = NSEvent.mouseLocation
        let pantalla = NSScreen.screens.first { $0.frame.contains(raton) } ?? NSScreen.main ?? NSScreen.screens[0]
        let barra = max(24, pantalla.frame.maxY - pantalla.visibleFrame.maxY)
        let marco = icono ?? CGRect(x: pantalla.frame.maxX - 260, y: pantalla.frame.maxY - barra, width: 30, height: barra)
        let paso = fino ? 1 : 2

        print("Ensayo de toque: ¿le llega a cada ventana un clic en cualquiera de sus puntos?")
        print("Las ventanas se abren a la vista unos segundos. No se mueve el mouse, no se hace clic y no se oye nada.")

        let sonido = MotorSonido(mudo: true)
        func modeloNuevo() -> ModeloApp {
            ModeloApp(conductor: Conductor(Preferencias(mezcla: ["marea", "theta"])), sonido: sonido)
        }
        func describir(_ m: Medicion) -> String {
            guard m.perdidos > 0 else { return "\(m.medidos) puntos" }
            let c = m.caja
            var texto = String(format: "%d de %d puntos pierden el clic, entre x %.0f y %.0f, y %.0f y %.0f desde la esquina de arriba",
                               m.perdidos, m.medidos, c.minX, c.maxX, c.minY, c.maxY)
            for (ventana, cuenta) in m.destinos.sorted(by: { $0.value > $1.value }).prefix(2) {
                texto += "; \(cuenta) se irían a \(duena(de: ventana))"
            }
            return texto
        }
        func guardar(_ m: Medicion, _ archivo: String) {
            guard let carpeta, let png = mapa(m) else { return }
            try? png.write(to: carpeta.appendingPathComponent(archivo + ".png"))
        }
        /// Mide una ventana hasta tres veces: para en cuanto una pasada sale limpia o dos seguidas fallan igual.
        func pasadas(_ ventana: NSWindow, vivo: Bool, cuenta: (CGFloat, CGFloat, CGSize) -> Bool) -> [Medicion] {
            var hechas = [medir(ventana, paso: paso, vivo: vivo, cuenta: cuenta)]
            while let ultima = hechas.last, ultima.perdidos > 0, hechas.count < 3 {
                if hechas.count == 2, hechas[0].llega == hechas[1].llega { break }
                pasar(1)
                hechas.append(medir(ventana, paso: paso, vivo: vivo, cuenta: cuenta))
            }
            return hechas
        }
        /// Mide una ventana y anota el resultado. `vivo`: entre fila y fila deja correr la app, para que lo que se mueve siga.
        func comprobar(_ ventana: NSWindow, _ texto: String, archivo: String, vivo: Bool = false,
                       cuenta: (CGFloat, CGFloat, CGSize) -> Bool) {
            let hechas = pasadas(ventana, vivo: vivo, cuenta: cuenta)
            guard let ultima = hechas.last else { return }
            if ultima.perdidos == 0 {
                print("  ok    " + texto + "   " + describir(ultima))
                for (n, antes) in hechas.dropLast().enumerated() {
                    print("        nota: en la pasada \(n + 1), \(describir(antes)). Al repetir llegaron todos: algo tapó la pantalla un momento.")
                }
                guardar(ultima, archivo)
                return
            }
            fallas += 1
            let firme = enComun(hechas)
            if firme.perdidos > 0 {
                print("  FALLA " + texto + "   " + describir(firme) + (hechas.count > 1 ? " (en las \(hechas.count) pasadas)" : ""))
                guardar(firme, archivo)
            } else {
                print("  FALLA " + texto + "   ninguna de las \(hechas.count) pasadas salió limpia, aunque no fallaron los mismos puntos:"
                      + " algo tapó la pantalla a ratos. Conviene repetir el ensayo sin tocar el equipo. En la última, \(describir(ultima))")
                guardar(ultima, archivo)
            }
        }

        print("\nEl panel recién abierto y en reposo")
        let modelo = modeloNuevo()
        let panel = VentanaPanel(modelo: modelo, modo: .aLaVista)
        panel.mostrar(bajo: marco)
        pasar(0.4)
        comprobar(panel, "Recién abierto, todo el panel recibe los clics", archivo: "toque-1-recien-abierto", cuenta: enElPanel)
        pasar(1.5)
        comprobar(panel, "Dos segundos después, también", archivo: "toque-2-en-reposo", cuenta: enElPanel)

        print("\nCon una pausa en curso")
        modelo.alternar()
        pasar(0.9)
        comprobar(panel, "Con los cables en movimiento, también", archivo: "toque-3-sonando", vivo: true, cuenta: enElPanel)
        if let lluvia = Catalogo.calma("lluvia") { modelo.tocar(lluvia) }
        pasar(0.6)
        comprobar(panel, "Al sumar un sonido, con su volumen recién aparecido, también", archivo: "toque-4-otro-sonido",
                  vivo: true, cuenta: enElPanel)

        print("\nCerrarlo y volver a abrirlo")
        panel.cerrar()
        pasar(0.4)
        panel.mostrar(bajo: marco)
        pasar(0.4)
        comprobar(panel, "Vuelto a abrir, también", archivo: "toque-5-reabierto", vivo: true, cuenta: enElPanel)
        modelo.alternar()
        panel.cerrar()
        pasar(0.4)

        print("\nCon el cursor sobre un sonido y con un cable en la mano")
        let mirando = VentanaPanel(modelo: modeloNuevo(), modo: .aLaVista, muestra: MuestraPanel(mirando: "arroyo"))
        mirando.mostrar(bajo: marco)
        pasar(0.4)
        comprobar(mirando, "Con un sonido resaltado bajo el cursor, también", archivo: "toque-6-cursor-encima", cuenta: enElPanel)
        mirando.cerrar()
        pasar(0.4)
        let punta = CGPoint(x: Tablero.centro(fila: 2, columna: 1).x + 20, y: Tablero.centro(fila: 2, columna: 1).y + 6)
        let conCable = VentanaPanel(modelo: modeloNuevo(), modo: .aLaVista,
                                    muestra: MuestraPanel(cable: CableVivo(desde: "marea", punto: punta)))
        conCable.mostrar(bajo: marco)
        pasar(0.4)
        comprobar(conCable, "Con un cable a medio tirar, también", archivo: "toque-7-cable", cuenta: enElPanel)
        conCable.cerrar()
        pasar(0.4)

        print("\nLa bienvenida y la ventana de la ciencia")
        let bienvenida = VentanaBienvenida()
        bienvenida.mostrar(fija: true)
        pasar(Bienvenida.entrada + 0.3)
        if let ventana = bienvenida.ventanaEnPantalla {
            comprobar(ventana, "Toda la bienvenida recibe los clics, con su margen: un clic ahí la cierra",
                      archivo: "toque-8-bienvenida", vivo: true) { _, _, _ in true }
        } else {
            print("  FALLA La bienvenida no llegó a la pantalla")
            fallas += 1
        }
        bienvenida.cerrar(alInstante: true)
        pasar(0.2)
        if let marea = Catalogo.calma("marea") {
            let duenaDeLaVentana = VentanaCiencia()
            let ciencia = duenaDeLaVentana.ventanaDeEnsayo(marea)
            // Es una ventana común: mientras se mide va por encima de las demás, para que ninguna de otra app la tape.
            ciencia.level = .floating
            let visible = pantalla.visibleFrame
            ciencia.setFrameTopLeftPoint(NSPoint(x: max(visible.minX + 20, min(marco.maxX - ciencia.frame.width, visible.maxX - ciencia.frame.width - 20)),
                                                 y: visible.maxY - 20))
            ciencia.orderFrontRegardless()
            pasar(0.8)
            // Se mide el contenido: sin la barra de título ni el borde, que dibuja el sistema.
            let titulo = ciencia.frame.height - ciencia.contentLayoutRect.height
            comprobar(ciencia, "Todo el contenido de \"La ciencia\" recibe los clics", archivo: "toque-9-ciencia") { x, y, t in
                x >= 16 && x <= t.width - 16 && y >= titulo + 8 && y <= t.height - 16
            }
            ciencia.orderOut(nil)
            pasar(0.2)
        }
        // La repisa: otra ventana común, chica, con tres macetas guardadas.
        do {
            let conMacetas = ModeloApp(conductor: Conductor(Preferencias(mezcla: ["marea"]), pausas: 3 * Maceta.hojas + 5),
                                       sonido: MotorSonido(mudo: true))
            let duenaDeLaRepisa = VentanaRepisa(modelo: conMacetas)
            let repisa = duenaDeLaRepisa.ventanaDeEnsayo()
            repisa.level = .floating
            let visible = pantalla.visibleFrame
            repisa.setFrameTopLeftPoint(NSPoint(x: max(visible.minX + 20, min(marco.maxX - repisa.frame.width, visible.maxX - repisa.frame.width - 20)),
                                                y: visible.maxY - 20))
            repisa.orderFrontRegardless()
            pasar(0.6)
            let titulo = repisa.frame.height - repisa.contentLayoutRect.height
            comprobar(repisa, "Todo el contenido de \"La repisa\" recibe los clics", archivo: "toque-11-repisa") { x, y, t in
                x >= 8 && x <= t.width - 8 && y >= titulo + 6 && y <= t.height - 8
            }
            repisa.orderOut(nil)
            pasar(0.2)
        }

        print("\nLa ventanita de la Onda")
        // Aparece sola, como en la app: al empezar una pausa, abajo a la derecha de la pantalla del ícono.
        let conOnda = modeloNuevo()
        let onda = VentanaOnda(modelo: conOnda, ente: EnteOnda(modelo: conOnda), modo: .deEnsayo) { marco }
        conOnda.alternar()
        pasar(0.9)
        if onda.aLaVista {
            comprobar(onda, "Con una pausa en curso y la onda en movimiento, toda la ventanita recibe los clics",
                      archivo: "toque-10-onda", vivo: true, cuenta: enLaVentanita)
        } else {
            print("  FALLA La ventanita de la Onda no llegó a la pantalla al empezar la pausa")
            fallas += 1
        }
        conOnda.alternar()
        onda.cerrar()
        pasar(0.4)

        // De control: el mismo panel, con un sonido resaltado, pero sin fijar que recibe todos los clics. Dice si este
        // macOS sigue perdiendo clics sobre lo dibujado. No cuenta como falla: es lo que el arreglo evita.
        print("\nDe control: el mismo panel sin el arreglo")
        let control = VentanaPanel(modelo: modeloNuevo(), modo: .deControl, muestra: MuestraPanel(mirando: "arroyo"))
        control.mostrar(bajo: marco)
        pasar(0.4)
        let deControl = pasadas(control, vivo: false, cuenta: enElPanel)
        let sinArreglo = deControl.last.map { $0.perdidos == 0 ? $0 : enComun(deControl) }
        control.cerrar()
        pasar(0.4)
        if let sinArreglo {
            guardar(sinArreglo, "toque-0-sin-arreglo")
            if sinArreglo.perdidos > 0 {
                print("  nota  Sin el arreglo, con un sonido resaltado, este macOS pierde clics dentro del panel   " + describir(sinArreglo))
            } else {
                print("  nota  Sin el arreglo, este macOS ya no pierde clics dentro del panel: el arreglo dejó de hacer falta, pero no estorba")
            }
        }

        if let carpeta { print("\nMapas en \(carpeta.path)") }
        print(fallas == 0 ? "\nTodas las ventanas reciben los clics en todos sus puntos."
                          : "\nFallaron \(fallas) comprobaciones: hay puntos que pierden el clic.")
        return fallas == 0
    }

    /// Le pregunta al servidor de ventanas, punto por punto, si un clic ahí le llegaría a esta ventana.
    /// `cuenta` dice si un punto (medido desde la esquina de arriba a la izquierda) está dentro de lo que se juzga.
    private static func medir(_ ventana: NSWindow, paso: Int, vivo: Bool, cuenta: (CGFloat, CGFloat, CGSize) -> Bool) -> Medicion {
        let marco = ventana.frame
        let ancho = Int(marco.width.rounded()), alto = Int(marco.height.rounded())
        var m = Medicion(ancho: ancho, alto: alto, paso: paso)
        let numero = ventana.windowNumber
        for y in stride(from: 0, to: alto, by: paso) {
            for x in stride(from: 0, to: ancho, by: paso) {
                // El centro del punto. La pantalla mide hacia arriba; la ventana, desde su borde de arriba.
                let p = NSPoint(x: marco.minX + CGFloat(x) + 0.5, y: marco.maxY - CGFloat(y) - 0.5)
                let destino = NSWindow.windowNumber(at: p, belowWindowWithWindowNumber: 0)
                m.llega.append(destino == numero)
                m.cuenta.append(cuenta(CGFloat(x) + 0.5, CGFloat(y) + 0.5, marco.size))
                m.adonde.append(destino)
            }
            if vivo { RunLoop.main.run(mode: .default, before: Date()) }
        }
        m.resumir()
        return m
    }

    /// Si el punto está dentro del dibujo del panel: su rectángulo de esquinas redondas, sin el borde.
    private static func enElPanel(_ x: CGFloat, _ y: CGFloat, _ tamano: CGSize) -> Bool {
        enLaCaja(x, y, tamano, radio: Diseno.radio)
    }

    /// Lo mismo para la ventanita de la Onda, que tiene las esquinas un poco más redondas.
    private static func enLaVentanita(_ x: CGFloat, _ y: CGFloat, _ tamano: CGSize) -> Bool {
        enLaCaja(x, y, tamano, radio: MedidasOnda.radio)
    }

    private static func enLaCaja(_ x: CGFloat, _ y: CGFloat, _ tamano: CGSize, radio r: CGFloat) -> Bool {
        let borde: CGFloat = 1.5
        guard x >= borde, x <= tamano.width - borde, y >= borde, y <= tamano.height - borde else { return false }
        let cx = min(max(x, r), tamano.width - r), cy = min(max(y, r), tamano.height - r)
        return hypot(x - cx, y - cy) <= r - borde
    }

    /// De quién es una ventana, para decir adónde se iría un clic perdido.
    private static func duena(de numero: Int) -> String {
        guard numero > 0 else { return "ninguna ventana" }
        guard let lista = CGWindowListCopyWindowInfo([.optionIncludingWindow], CGWindowID(numero)) as? [[String: Any]],
              let nombre = lista.first?[kCGWindowOwnerName as String] as? String else { return "una ventana sin dueño conocido (la \(numero))" }
        return "una ventana de \(nombre.trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters)))"
    }

    /// El mapa de una medición: blanco donde el clic llega, rojo donde se pierde dentro de lo que se juzga
    /// y gris donde se pierde fuera (las esquinas redondas, el borde).
    private static func mapa(_ m: Medicion) -> Data? {
        var pixeles = [UInt8](repeating: 255, count: m.ancho * m.alto * 4)
        var i = 0
        for y in stride(from: 0, to: m.alto, by: m.paso) {
            for x in stride(from: 0, to: m.ancho, by: m.paso) {
                defer { i += 1 }
                guard !m.llega[i] else { continue }
                let color: (UInt8, UInt8, UInt8) = m.cuenta[i] ? (229, 40, 31) : (170, 170, 175)
                for dy in 0..<m.paso where y + dy < m.alto {
                    for dx in 0..<m.paso where x + dx < m.ancho {
                        let k = ((y + dy) * m.ancho + x + dx) * 4
                        pixeles[k] = color.0; pixeles[k + 1] = color.1; pixeles[k + 2] = color.2
                    }
                }
            }
        }
        guard let proveedor = CGDataProvider(data: Data(pixeles) as CFData),
              let imagen = CGImage(width: m.ancho, height: m.alto, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: m.ancho * 4,
                                   space: CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                   provider: proveedor, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return nil }
        return NSBitmapImageRep(cgImage: imagen).representation(using: .png, properties: [:])
    }
}
