import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// `Soothe --dibujar <carpeta>`: cada pantalla de la app dibujada a PNG, sin abrir ventanas ni sonar.
/// Sirve para mirar el diseño estado por estado y para las imágenes del README.
@MainActor
enum Muestras {
    enum Falla: Error, CustomStringConvertible {
        case dibujo(String)
        var description: String {
            switch self { case .dibujo(let que): return "no pude dibujar \(que)" }
        }
    }

    /// Un momento fijo: las muestras salen iguales cada vez.
    private static let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)

    static func dibujar(en carpeta: URL) throws -> [URL] {
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        var escritos: [URL] = []
        func escribir(_ img: CGImage, _ nombre: String) throws {
            escritos.append(try guardar(img, en: carpeta.appendingPathComponent(nombre + ".png")))
        }

        // El panel recién abierto: en silencio, con Marea conectada.
        try escribir(panel(conductor(), en: t0), "panel-silencio")
        // Con una versión más nueva publicada: la línea sobre el pie. A 1x, como en una pantalla sin Retina.
        let nueva = VersionPublicada(numero: "2.6", pagina: URL(string: "https://github.com/LastrarterotH/soothe/releases/tag/v2.6")!)
        try escribir(panel(conductor(), en: t0, escala: 1, version: nueva), "panel-version-nueva-1x")
        // Sin nada conectado: el botón queda gris.
        try escribir(panel(conductor(mezcla: []), en: t0), "panel-vacio")

        // Una mezcla sonando, a los 48 segundos de una pausa de 5 minutos: una guía, un agua y las aves.
        let mezcla = conductor(mezcla: ["marea", "arroyo", "aves"], sonando: true)
        try escribir(panel(mezcla, en: t0.addingTimeInterval(48)), "panel-sonando")
        // La portada del README: la misma pausa, con la maceta a medio crecer y dos ya florecidas en la repisa.
        let conMaceta = conductor(mezcla: ["marea", "arroyo", "aves"], sonando: true, pausas: 2 * Maceta.hojas + 9)
        try escribir(panel(conMaceta, en: t0.addingTimeInterval(48), portada: true), "portada")
        // A mitad de una inhalación y a mitad de una exhalación: el halo del botón crece y se recoge.
        try escribir(panel(mezcla, en: t0.addingTimeInterval(12.4)), "panel-inhala")
        try escribir(panel(mezcla, en: t0.addingTimeInterval(17)), "panel-exhala")
        // Las cinco filas a la vez, sin fin, y un solo sonido sin guía.
        let todas = conductor(mezcla: ["caja", "lluvia", "fogata", "manto", "cuenco"], sonando: true, minutos: 0)
        try escribir(panel(todas, en: t0.addingTimeInterval(72.5)), "panel-cinco-sin-fin")
        try escribir(panel(conductor(mezcla: ["pulso"], sonando: true), en: t0.addingTimeInterval(48)), "panel-uno")

        // El cursor sobre un sonido: la franja dice qué es y cuánto respaldo tiene.
        try escribir(panel(conductor(mezcla: ["marea", "arroyo"]), en: t0, muestra: MuestraPanel(mirando: "theta")), "panel-mirando")
        // Recién conectado Alfa: la franja dice qué es y avisa que pide audífonos.
        try escribir(panel(conductor(mezcla: ["marea", "alfa"]), en: t0, muestra: MuestraPanel(reciente: "alfa")), "panel-reciente")
        // Cada fila con su volumen: una arriba de la marca, otra abajo y otra en silencio; el cursor sobre una.
        let conVolumen = conductor(mezcla: ["marea", "mar", "aves", "cuenco"], sonando: true,
                                   filas: ["agua": 1, "bosque": 0.3, "tonos": 0])
        try escribir(panel(conVolumen, en: t0.addingTimeInterval(48), muestra: MuestraPanel(volumen: .agua)), "panel-volumenes")
        try escribir(panel(conVolumen, en: t0.addingTimeInterval(48), muestra: MuestraPanel(volumen: .tonos)), "panel-volumen-cero")
        // Las dos mezclas que salen de estudios.
        try escribir(panel(conductor(mezcla: ["arroyo", "aves"]), en: t0), "panel-estudio")

        // Tirando un cable desde Marea: a medio camino, sobre un sonido de otra fila y sobre uno de la suya.
        let base = conductor(mezcla: ["marea"])
        func punta(_ id: String, dx: CGFloat = 30, dy: CGFloat = 4) -> CGPoint {
            let lugar = Tablero.lugar(de: id) ?? (0, 0)
            let centro = Tablero.centro(fila: lugar.fila, columna: lugar.columna)
            return CGPoint(x: centro.x + dx, y: centro.y + dy)
        }
        try escribir(panel(base, en: t0, muestra: MuestraPanel(cable: CableVivo(desde: "marea", punto: CGPoint(x: 336, y: 112)))),
                     "panel-cable")
        try escribir(panel(base, en: t0, muestra: MuestraPanel(cable: CableVivo(desde: "marea", punto: punta("aves")))),
                     "panel-cable-destino")
        try escribir(panel(base, en: t0, muestra: MuestraPanel(cable: CableVivo(desde: "marea", punto: punta("caja")))),
                     "panel-cable-misma-fila")
        // Y un cable en diagonal, desde un sonido que todavía no estaba conectado.
        try escribir(panel(base, en: t0, muestra: MuestraPanel(cable: CableVivo(desde: "lluvia", punto: punta("pulso")))),
                     "panel-cable-diagonal")

        // El sonido se cortó solo.
        var cortado = conductor(mezcla: ["alfa", "rosa"], sonando: true)
        _ = cortado.interrumpir("La salida de audio cambió.")
        try escribir(panel(cortado, en: t0), "panel-aviso")

        // La ciencia: la guía entera (con una tarjeta de lo descartado abierta) y cada sonido con su ficha abierta.
        try escribir(ciencia(.guia, abierta: nil) { $0.descartado = Catalogo.fuera[1].id }, "ciencia-guia")
        try escribir(ciencia(.guia, abierta: nil) { $0.conDetalle = ["mezclar", "maceta"]; $0.estudiosGuia = true }, "ciencia-guia-detalle")
        for calma in Catalogo.calmas {
            try escribir(ciencia(.familia(calma.familia), abierta: calma.id), "ciencia-\(calma.id)")
        }
        // Una ficha con el texto completo desplegado, y la ventana a su tamaño, recién abierta en una familia.
        try escribir(ciencia(.familia(.tonos), abierta: "theta") { $0.conDetalle = ["theta"] }, "ciencia-theta-detalle")
        try escribir(ciencia(.familia(.agua), abierta: nil, alto: VentanaCiencia.tamano.height), "ciencia-ventana")
        try escribir(ciencia(.familia(.respirar), abierta: "marea", alto: VentanaCiencia.tamano.height), "ciencia-ventana-marea")
        // Con la ventana en su ancho mínimo nada se corta ni se monta.
        try escribir(ciencia(.familia(.tonos), abierta: "alfa", ancho: VentanaCiencia.tamanoMinimo.width), "ciencia-angosta-alfa")
        try escribir(ciencia(.familia(.ruido), abierta: "blanco", ancho: VentanaCiencia.tamanoMinimo.width), "ciencia-angosta-blanco")
        try escribir(ciencia(.guia, abierta: nil, ancho: VentanaCiencia.tamanoMinimo.width), "ciencia-angosta-guia")
        try escribir(ciencia(.familia(.respirar), abierta: "marea", ancho: VentanaCiencia.tamanoMinimo.width), "ciencia-angosta-marea")
        // La onda en "La ciencia", con el detalle abierto y tal como se ve en una pantalla que no es Retina.
        try escribir(ciencia(.familia(.respirar), abierta: "marea") { $0.conDetalle = ["marea"] }, "ciencia-marea-detalle")
        try escribir(ciencia(.familia(.respirar), abierta: "marea", escala: 1), "ciencia-marea-1x")
        try escribir(ciencia(.guia, abierta: nil, escala: 1), "ciencia-guia-1x")

        // La bienvenida, sin brillo y con la banda a mitad del recorrido.
        for (nombre, brillo) in [("bienvenida", nil), ("bienvenida-brillo", Optional(0.5))] as [(String, Double?)] {
            let r = ImageRenderer(content: VistaBienvenida(brillo: brillo))
            r.scale = 2
            guard let img = r.cgImage else { throw Falla.dibujo("la bienvenida") }
            try escribir(img, nombre)
        }

        // Los íconos. El de la barra, ampliado ocho veces y a su tamaño de verdad, en una pantalla corriente y en una Retina.
        guard let app = DibujoMarca.iconoApp(lado: 512) else { throw Falla.dibujo("el ícono de la app") }
        try escribir(app, "icono-app")
        try escribir(iconosDeBarra(escala: 8), "icono-barra")
        try escribir(iconosDeBarra(escala: 1), "icono-barra-1x")
        try escribir(iconosDeBarra(escala: 2), "icono-barra-2x")

        // La ventanita de la Onda, momento a momento, como se ve en una pantalla corriente y en una Retina.
        try escribir(ventanitas(escala: 1), "onda-ventanita-1x")
        try escribir(ventanitas(escala: 2), "onda-ventanita-2x")
        // La vista de verdad, con sus dos capas (el fondo y el trazo), para comparar con las de arriba.
        try escribir(ventanitaViva(), "onda-ventanita-viva")

        // La maceta. En el panel: la semilla, a medio crecer, florecida y con la repisa, sonando y en silencio.
        try escribir(panel(conductor(pausas: 9), en: t0), "maceta-panel")
        try escribir(panel(conductor(pausas: 37), en: t0, escala: 1), "maceta-panel-1x")
        // La cabecera sola, pausa a pausa, y el final de una pausa en la ventanita, momento a momento.
        for escala in [CGFloat(1), 2] {
            let sufijo = escala == 1 ? "-1x" : "-2x"
            try escribir(cabeceras(escala: escala), "maceta-cabecera" + sufijo)
            try escribir(finales(escala: escala), "maceta-ventanita" + sufijo)
            try escribir(repisas(escala: escala), "maceta-repisa" + sufijo)
        }
        return escritos
    }

    // MARK: La maceta

    /// La cabecera del panel con distintas cuentas de pausas, una bajo la otra: lo que cambia es la maceta.
    private static func cabeceras(escala: CGFloat) throws -> CGImage {
        let casos: [(pausas: Int, avance: Double, mezcla: [String], sonando: Bool)] = [
            (0, 1, ["marea"], false), (1, 1, ["marea"], false), (5, 1, ["marea"], false), (9, 0.5, ["marea"], false),
            (13, 1, ["marea"], false), (14, 0.75, ["marea"], false), (14, 1, ["marea"], false), (15, 0.2, ["marea"], false),
            (15, 0.6, ["marea"], false), (15, 1, ["marea"], false), (37, 1, ["marea"], true), (84, 1, ["fogata", "cuenco"], true),
            (98, 1, ["fogata", "cuenco"], true), (120, 1, ["arroyo", "fogata"], true), (1500, 1, ["fogata", "cuenco"], true),
            (1500, 1, ["lluvia", "aves", "alfa"], true),
        ]
        let alto: CGFloat = 74, aire: CGFloat = 6
        let imagenes = try casos.map { caso in
            try panel(conductor(mezcla: caso.mezcla, sonando: caso.sonando, pausas: caso.pausas), en: t0.addingTimeInterval(2.4),
                      muestra: MuestraPanel(avanceMaceta: caso.avance), escala: escala)
        }
        return try lienzo(ancho: Diseno.ancho + 150, alto: CGFloat(casos.count) * (alto + aire), escala: escala, que: "las cabeceras") { ctx in
            ctx.setFillColor(MedidasOnda.color(0xE4E5EA))
            ctx.fill(CGRect(x: 0, y: 0, width: Diseno.ancho + 150, height: CGFloat(casos.count) * (alto + aire)))
            for (n, img) in imagenes.enumerated() {
                let y = CGFloat(casos.count - 1 - n) * (alto + aire) + aire / 2
                // De cada panel, solo su franja de arriba.
                guard let franja = img.cropping(to: CGRect(x: 0, y: 0, width: CGFloat(img.width), height: alto * escala)) else { continue }
                ctx.setFillColor(MedidasOnda.color(0xFFFFFF))
                ctx.fill(CGRect(x: 0, y: y, width: Diseno.ancho, height: alto))
                ctx.draw(franja, in: CGRect(x: 0, y: y, width: Diseno.ancho, height: alto))
                let caso = casos[n]
                let rotulo = NSAttributedString(string: Maceta.cuenta(caso.pausas) + (caso.avance < 1 ? String(format: ", hoja al %.0f %%", caso.avance * 100) : ""),
                                                attributes: [.font: NSFont.systemFont(ofSize: 11),
                                                             .foregroundColor: NSColor(cgColor: MedidasOnda.color(0x6E6E73)) ?? .gray])
                rotulo.draw(at: CGPoint(x: Diseno.ancho + 10, y: y + alto / 2 - 6))
            }
        }
    }

    /// El final de una pausa en la ventanita, cuadro a cuadro: una hoja cualquiera, la que trae la flor, la primera de
    /// una maceta nueva y la primera de todas; al final, cómo queda con el movimiento reducido.
    private static func finales(escala: CGFloat) throws -> CGImage {
        let fin = Maceta.Final.movimiento
        var cuadros: [Cuadro] = [Cuadro(rotulo: "Termina la pausa: la onda se aquieta", senal: SenalOnda(viva: false, amplitud: 0))]
        func final(_ rotulo: String, _ pausas: Int, _ t: Double, quieto: Bool = false) {
            cuadros.append(Cuadro(rotulo: rotulo, palabra: Maceta.cuenta(pausas),
                                  maceta: EscenaMaceta(pausas: pausas, t: t, sinMovimiento: quieto)))
        }
        // La primera hilera cuenta el final entero: es la imagen del README.
        final("La línea baja y de ella sale la maceta", 9, 0.38)
        final("Llega como estaba", 9, 0.7)
        final("Le brota la hoja de esta pausa", 9, 1.75)
        final("Así queda, y la ventana se va", 9, fin)
        for t in [0.15, 0.55, 1.5, 2.4] { final(String(format: "Pausa 9, a los %.2f s", t), 9, t) }
        final("Movimiento reducido", 9, 0, quieto: true)
        for t in [0.7, 2.2, 2.7, fin] { final(String(format: "Pausa 14, a los %.1f s", t), 14, t) }
        for t in [0.35, 0.7, 1.2, 1.7, fin] { final(String(format: "Pausa 15, a los %.2f s", t), 15, t) }
        for t in [0.7, 1.9, fin] { final(String(format: "Pausa 1, a los %.1f s", t), 1, t) }
        final("Pausa 43, al final", 43, fin)
        final("Pausa 30, al final", 30, fin)
        return try hoja(cuadros, escala: escala, que: "el final con la maceta")
    }

    /// La repisa con distintas cantidades de macetas, lado a lado: con catorce (la del README), vacía y con dos.
    private static func repisas(escala: CGFloat) throws -> CGImage {
        // Con más de seis tablas la ventana se desplaza, y eso no se puede dibujar aquí: lo mira el ensayo de gestos.
        let imagenes = try [206, 9, 37].map { pausas -> CGImage in
            let r = ImageRenderer(content: VistaRepisa(modelo: ModeloApp(conductor: conductor(pausas: pausas))))
            r.scale = escala
            guard let img = r.cgImage else { throw Falla.dibujo("la repisa") }
            return img
        }
        let aire: CGFloat = 24
        let alto = (imagenes.map { CGFloat($0.height) / escala }.max() ?? 0) + aire * 2
        let ancho = CGFloat(imagenes.count) * (VistaRepisa.ancho + aire) + aire
        return try lienzo(ancho: ancho, alto: alto, escala: escala, que: "la repisa") { ctx in
            ctx.setFillColor(MedidasOnda.color(0xE4E5EA))
            ctx.fill(CGRect(x: 0, y: 0, width: ancho, height: alto))
            for (n, img) in imagenes.enumerated() {
                let h = CGFloat(img.height) / escala
                ctx.draw(img, in: CGRect(x: aire + CGFloat(n) * (VistaRepisa.ancho + aire), y: alto - aire - h, width: VistaRepisa.ancho, height: h))
            }
        }
    }

    // MARK: La Onda

    /// La Onda a los `t` segundos de una pausa: la misma de las figuras de "La ciencia".
    static func onda(guia: Guia?, acompana: Bool, en t: Double, sinMovimiento: Bool = false) -> SenalOnda {
        Figuras.onda(guia: guia, acompana: acompana, en: t, sinMovimiento: sinMovimiento)
    }

    /// Los momentos que se dibujan: en silencio, una vuelta de Marea con el mar, Caja sola con el aire sostenido,
    /// y el mar sin guía, en una ola baja y en una alta.
    private static var momentos: [(rotulo: String, palabra: String, senal: SenalOnda)] {
        func marea(_ t: Double) -> SenalOnda { onda(guia: .marea, acompana: true, en: t) }
        return [
            ("En silencio (la marca)", "", .quieta),
            ("Empieza a inhalar", "Inhala", marea(0.75)),
            ("Inhalando", "Inhala", marea(2.45)),
            ("Con el aire adentro", "Exhala", marea(4.29)),
            ("Exhalando", "Exhala", marea(7.0)),
            ("Sin aire", "Exhala", marea(9.9)),
            ("Caja, sosteniendo", "Sostén", onda(guia: .caja, acompana: false, en: 6.3)),
            ("Solo el mar, ola baja", "Suena Mar", onda(guia: nil, acompana: true, en: 3.2)),
            ("Solo el mar, ola alta", "Suena Mar", onda(guia: nil, acompana: true, en: 7.4)),
            ("Movimiento reducido", "Inhala", onda(guia: .marea, acompana: true, en: 2.45, sinMovimiento: true)),
        ]
    }

    /// Un lienzo de `ancho` × `alto` puntos a `escala` píxeles por punto, que mide hacia arriba. `dibujo` corre con
    /// ese lienzo como contexto gráfico en curso.
    private static func lienzo(ancho: CGFloat, alto: CGFloat, escala: CGFloat, que: String,
                               _ dibujo: (CGContext) -> Void) throws -> CGImage {
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(ancho * escala), pixelsHigh: Int(alto * escala),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let grafico = NSGraphicsContext(bitmapImageRep: rep)
        else { throw Falla.dibujo(que) }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = grafico
        grafico.cgContext.scaleBy(x: escala, y: escala)
        dibujo(grafico.cgContext)
        NSGraphicsContext.restoreGraphicsState()
        guard let img = rep.cgImage else { throw Falla.dibujo(que) }
        return img
    }

    /// La vista de la ventanita tal como va en su ventana, con el cursor encima: lo que dibuja ella misma.
    private static func ventanitaViva() throws -> CGImage {
        let lado = MedidasOnda.lado
        let vista = VistaOnda(frame: NSRect(x: 0, y: 0, width: lado, height: lado))
        vista.senal = momentos[2].senal
        vista.palabra = momentos[2].palabra
        let ventana = NSWindow(contentRect: vista.frame, styleMask: [.borderless], backing: .buffered, defer: true)
        ventana.isReleasedWhenClosed = false
        ventana.backgroundColor = .clear
        ventana.isOpaque = false
        ventana.contentView = vista
        vista.layoutSubtreeIfNeeded()
        guard let rep = vista.bitmapImageRepForCachingDisplay(in: vista.bounds) else { throw Falla.dibujo("la ventanita viva") }
        vista.cacheDisplay(in: vista.bounds, to: rep)
        guard let img = rep.cgImage else { throw Falla.dibujo("la ventanita viva") }
        return img
    }

    /// Un cuadro de la ventanita para una hoja de muestras: lo que dice debajo y lo que dibuja.
    private struct Cuadro {
        var rotulo: String
        var palabra = ""
        var senal = SenalOnda.quieta
        var cierre = VistaOnda.Cierre.oculto
        var maceta: EscenaMaceta? = nil
    }

    /// La ventanita en cada momento, sobre un fondo gris y con su sombra, como se ve en pantalla. Cinco por fila;
    /// la última lleva el botón de ocultar a la vista.
    private static func ventanitas(escala: CGFloat) throws -> CGImage {
        let momentos = momentos
        let todos = momentos.map { Cuadro(rotulo: $0.rotulo, palabra: $0.palabra, senal: $0.senal) }
            + [Cuadro(rotulo: "Con el cursor encima", palabra: "Inhala", senal: momentos[2].senal, cierre: .aLaVista)]
        return try hoja(todos, escala: escala, que: "la ventanita de la onda")
    }

    /// Una hoja con la ventanita en cada cuadro, cinco por fila.
    private static func hoja(_ cuadros: [Cuadro], escala: CGFloat, que: String) throws -> CGImage {
        let lado = MedidasOnda.lado, aire: CGFloat = 34, pie: CGFloat = 22, porFila = 5
        let filas = (cuadros.count + porFila - 1) / porFila
        let celda = CGSize(width: lado + aire * 2, height: lado + aire * 2 + pie)
        let alto = celda.height * CGFloat(filas)
        return try lienzo(ancho: celda.width * CGFloat(porFila), alto: alto, escala: escala, que: que) { ctx in
            ctx.setFillColor(MedidasOnda.color(0xE4E5EA))
            ctx.fill(CGRect(x: 0, y: 0, width: celda.width * CGFloat(porFila), height: alto))
            let todos = cuadros.map { ($0.rotulo, $0.palabra, $0.senal, $0.cierre, $0.maceta) }
            for (n, momento) in todos.enumerated() {
                let origen = CGPoint(x: CGFloat(n % porFila) * celda.width + aire,
                                     y: alto - CGFloat(n / porFila + 1) * celda.height + aire + pie)
                ctx.saveGState()
                ctx.translateBy(x: origen.x, y: origen.y)
                // La sombra de la ventana, parecida a la que le pone el sistema. Sus medidas van en píxeles.
                ctx.saveGState()
                ctx.setShadow(offset: CGSize(width: 0, height: -10 * escala), blur: 22 * escala, color: MedidasOnda.color(0, alfa: 0.22))
                ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: lado, height: lado), cornerWidth: MedidasOnda.radio,
                                   cornerHeight: MedidasOnda.radio, transform: nil))
                ctx.setFillColor(MedidasOnda.color(0xFFFFFF))
                ctx.fillPath()
                ctx.restoreGState()
                VistaOnda.dibujar(en: ctx, senal: momento.2, palabra: momento.1, cierre: momento.3, maceta: momento.4)
                ctx.restoreGState()
                let rotulo = NSAttributedString(string: momento.0, attributes: [
                    .font: NSFont.systemFont(ofSize: 11),
                    .foregroundColor: NSColor(cgColor: MedidasOnda.color(0x6E6E73)) ?? .gray,
                ])
                rotulo.draw(at: CGPoint(x: (origen.x + lado / 2 - rotulo.size().width / 2).rounded(), y: origen.y - aire + 4))
            }
        }
    }

    // MARK: Estados

    private static func conductor(mezcla: [String] = [Catalogo.porDefecto], sonando: Bool = false, minutos: Int = 5,
                                  filas: [String: Double] = [:], pausas: Int = 0) -> Conductor {
        var c = Conductor(Preferencias(mezcla: mezcla, minutos: minutos, filas: filas), pausas: pausas)
        if sonando { _ = c.alternar(en: t0) }
        return c
    }

    // MARK: Render

    /// El panel tal cual, sobre transparente. Con `portada`, sobre un fondo gris con su sombra, como se ve en pantalla.
    private static func panel(_ c: Conductor, en fecha: Date, muestra: MuestraPanel = MuestraPanel(),
                              portada: Bool = false, escala: CGFloat = 2, version: VersionPublicada? = nil) throws -> CGImage {
        let modelo = ModeloApp(conductor: c)
        modelo.versionPublicada = version
        let vista = VistaPanel(modelo: modelo, fija: fecha, muestra: muestra).fixedSize()
        let r: ImageRenderer<AnyView>
        if portada {
            // La sombra es del panel entero, no de cada cosa que tiene adentro.
            r = ImageRenderer(content: AnyView(vista
                .compositingGroup()
                .shadow(color: .black.opacity(0.22), radius: 22, y: 10)
                .padding(EdgeInsets(top: 36, leading: 56, bottom: 64, trailing: 56))
                .background(Color(red: 0xE4 / 255, green: 0xE5 / 255, blue: 0xEA / 255))))
        } else {
            r = ImageRenderer(content: AnyView(vista))
        }
        r.scale = escala
        guard let img = r.cgImage else { throw Falla.dibujo("el panel") }
        return img
    }

    /// El contenido de la ventana "La ciencia" a su ancho. Sin `alto`, tan larga como su contenido.
    private static func ciencia(_ pestana: PestanaCiencia, abierta: String?, alto: CGFloat? = nil,
                                ancho pedido: CGFloat? = nil, escala: CGFloat = 2,
                                _ ajustar: (EstadoCiencia) -> Void = { _ in }) throws -> CGImage {
        let estado = EstadoCiencia()
        estado.pestana = pestana
        estado.abierta = abierta
        ajustar(estado)
        let ancho = pedido ?? VentanaCiencia.tamano.width
        // El punto que recorre la respiración queda a los 2,6 s del ciclo.
        let vista = VistaCiencia(estado: estado, sinDesplazamiento: true)
            .environment(\.momentoFijo, Date(timeIntervalSinceReferenceDate: 2.6))
        let r: ImageRenderer<AnyView>
        if let alto {
            r = ImageRenderer(content: AnyView(vista.frame(width: ancho, height: alto, alignment: .top).clipped()))
        } else {
            r = ImageRenderer(content: AnyView(vista.frame(width: ancho).fixedSize(horizontal: false, vertical: true)))
        }
        r.scale = escala
        guard let img = r.cgImage else { throw Falla.dibujo("la ventana de la ciencia") }
        return img
    }

    /// El ícono de la barra sobre una barra clara y sobre una oscura: en silencio, en varios momentos de una pausa
    /// (es la Onda en chico) y quieto, como queda con el movimiento reducido. A `escala` píxeles por punto.
    private static func iconosDeBarra(escala: CGFloat) throws -> CGImage {
        let imagenes: [NSImage] = [imagenIcono(sonando: false)]
            + momentos.dropFirst().dropLast().map { imagenIcono($0.senal) }
            + [imagenIcono(sonando: true)]
        let celda = CGSize(width: 44, height: 24)
        let ancho = celda.width * CGFloat(imagenes.count), alto = celda.height * 2
        return try lienzo(ancho: ancho, alto: alto, escala: escala, que: "el ícono de la barra") { ctx in
            for (fila, oscura) in [false, true].enumerated() {
                guard let apariencia = NSAppearance(named: oscura ? .darkAqua : .aqua) else { continue }
                apariencia.performAsCurrentDrawingAppearance {
                    for (columna, img) in imagenes.enumerated() {
                        let caja = NSRect(x: CGFloat(columna) * celda.width, y: CGFloat(1 - fila) * celda.height,
                                          width: celda.width, height: celda.height)
                        (oscura ? NSColor(white: 0.14, alpha: 1) : NSColor(white: 0.92, alpha: 1)).setFill()
                        caja.fill()
                        let r = NSRect(x: caja.midX - img.size.width / 2, y: caja.midY - img.size.height / 2,
                                       width: img.size.width, height: img.size.height)
                        if img.isTemplate {
                            // Una plantilla la tiñe el sistema: aquí se tiñe a mano, de negro o de blanco.
                            ctx.saveGState()
                            ctx.beginTransparencyLayer(in: r, auxiliaryInfo: nil)
                            img.draw(in: r)
                            ctx.setBlendMode(.sourceIn)
                            ctx.setFillColor((oscura ? NSColor.white : NSColor.black).cgColor)
                            ctx.fill(r)
                            ctx.endTransparencyLayer()
                            ctx.restoreGState()
                        } else {
                            img.draw(in: r)
                        }
                    }
                }
            }
        }
    }

    private static func guardar(_ img: CGImage, en url: URL) throws -> URL {
        guard let destino = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw Falla.dibujo(url.lastPathComponent) }
        CGImageDestinationAddImage(destino, img, nil)
        guard CGImageDestinationFinalize(destino) else { throw Falla.dibujo(url.lastPathComponent) }
        return url
    }
}
