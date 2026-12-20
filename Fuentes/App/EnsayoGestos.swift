import AppKit
import SwiftUI

/// `Soothe --gestos`: ensaya los gestos del tablero sin tocar el mouse. La app arma su panel de verdad en una ventana
/// invisible, con el sonido mudo y sin guardar nada, se manda a sí misma los clics y los arrastres tal como llegarían
/// del sistema, y comprueba qué quedó conectado. No pide permisos, no mueve el cursor y no se oye.
@MainActor
enum EnsayoGestos {
    /// La vista del panel, que además acepta el primer clic: la ventana del ensayo nunca es la ventana activa.
    private final class Anfitrion: NSHostingView<VistaPanel> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    /// Con una carpeta, deja en ella una foto de la ventana de la repisa en cada caso, tomada sin mostrarla.
    static func correr(fotos: URL? = nil) -> Bool {
        setvbuf(stdout, nil, _IOLBF, 0)
        var fallas = 0
        func anotar(_ bien: Bool, _ texto: String, _ detalle: String = "") {
            print((bien ? "  ok    " : "  FALLA ") + texto + (detalle.isEmpty ? "" : "   " + detalle))
            if !bien { fallas += 1 }
        }
        func pasar(_ segundos: Double) { RunLoop.main.run(until: Date().addingTimeInterval(segundos)) }

        let sonido = MotorSonido(mudo: true)
        let modelo = ModeloApp(conductor: Conductor(Preferencias(mezcla: ["marea"])), sonido: sonido)
        modelo.panelAbierto = true
        let vista = Anfitrion(rootView: VistaPanel(modelo: modelo))
        let alto = vista.fittingSize.height     // se mide antes de soltar las reglas de tamaño
        vista.sizingOptions = []
        let ventana = NSWindow(contentRect: NSRect(x: 0, y: 0, width: Diseno.ancho, height: alto),
                               styleMask: [.borderless], backing: .buffered, defer: false)
        ventana.isReleasedWhenClosed = false
        ventana.alphaValue = 0                  // no se ve
        ventana.ignoresMouseEvents = true       // el mouse de verdad la atraviesa
        ventana.hasShadow = false
        vista.frame = NSRect(x: 0, y: 0, width: Diseno.ancho, height: alto)
        ventana.contentView = vista
        ventana.orderFrontRegardless()
        vista.layoutSubtreeIfNeeded()
        pasar(0.3)

        var numero = 0
        /// Un evento de mouse en un punto del panel, medido desde su esquina de arriba a la izquierda.
        func mandar(_ tipo: NSEvent.EventType, _ p: CGPoint) {
            numero += 1
            let enVista = vista.isFlipped ? p : CGPoint(x: p.x, y: vista.bounds.height - p.y)
            guard let e = NSEvent.mouseEvent(with: tipo, location: vista.convert(enVista, to: nil), modifierFlags: [],
                                             timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: ventana.windowNumber,
                                             context: nil, eventNumber: numero, clickCount: 1,
                                             pressure: tipo == .leftMouseUp ? 0 : 1) else { return }
            ventana.sendEvent(e)
        }
        func clic(_ p: CGPoint, espera: Double = 0.06) {
            mandar(.leftMouseDown, p)
            pasar(espera / 2)
            mandar(.leftMouseUp, p)
            pasar(espera)
        }
        func arrastrar(de a: CGPoint, a b: CGPoint, pasos: Int = 12) {
            mandar(.leftMouseDown, a)
            pasar(0.03)
            for i in 1...pasos {
                let t = CGFloat(i) / CGFloat(pasos)
                mandar(.leftMouseDragged, CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
                pasar(0.02)
            }
            mandar(.leftMouseUp, b)
            pasar(0.08)
        }
        func conectados() -> [String] { modelo.conductor.conectadas.map(\.id) }
        func dice() -> String { conectados().isEmpty ? "nada" : conectados().joined(separator: " + ") }

        print("Ensayo de los gestos del tablero. No se mueve el mouse ni se oye nada.")
        print("\nDónde está el tablero")
        // El tablero empieza bajo la cabecera. Se busca con clics, de arriba hacia abajo, sobre el aro de Marea:
        // el primero que la desconecta dio en el borde de arriba de su casilla.
        let x0 = Tablero.centro(fila: 0, columna: 0).x
        let arriba = Tablero.casilla(fila: 0, columna: 0).minY
        var borde: CGFloat?
        var y: CGFloat = 20
        while y < 160 {
            clic(CGPoint(x: x0, y: y), espera: 0.008)
            if !modelo.conductor.conectada("marea") { borde = y; break }
            y += 1
        }
        guard let borde else {
            anotar(false, "Un clic sobre Marea la desconecta", "ningún clic llegó al tablero")
            return false
        }
        let desfase = borde - arriba
        anotar(true, "Un clic sobre Marea la desconecta", String(format: "el tablero empieza a %.0f pt del borde del panel", desfase))
        func punto(_ id: String, dx: CGFloat = 0, dy: CGFloat = 0) -> CGPoint {
            let lugar = Tablero.lugar(de: id) ?? (0, 0)
            let centro = Tablero.centro(fila: lugar.fila, columna: lugar.columna)
            return CGPoint(x: centro.x + dx, y: centro.y + dy + desfase)
        }
        let boton = CGPoint(x: Tablero.centroBoton.x, y: Tablero.centroBoton.y + desfase)

        print("\nClics")
        clic(punto("marea"))
        anotar(conectados() == ["marea"], "Otro clic la vuelve a conectar", dice())
        clic(punto("arroyo"))
        anotar(conectados() == ["marea", "arroyo"], "Un clic en un sonido de otra fila lo suma", dice())
        clic(punto("arroyo"))
        anotar(conectados() == ["marea"], "Un clic en un sonido conectado lo saca", dice())
        clic(punto("suspiro", dx: 40))
        anotar(conectados() == ["suspiro"], "Un clic en el nombre de otro de la misma fila lo cambia por ese", dice())
        clic(punto("marea"))
        let entre = CGPoint(x: x0, y: (Tablero.casilla(fila: 0, columna: 0).maxY + Tablero.casilla(fila: 1, columna: 0).minY) / 2 + desfase)
        clic(entre)
        anotar(conectados() == ["marea"], "Un clic entre dos filas no toca nada", dice())
        arrastrar(de: punto("aves"), a: punto("aves", dx: 3, dy: 1), pasos: 2)
        anotar(conectados() == ["marea", "aves"], "Un clic con la mano poco firme (3 pt) sigue siendo un clic", dice())
        clic(punto("aves"))

        print("\nCables")
        arrastrar(de: punto("marea"), a: punto("aves", dx: 30, dy: 4))
        anotar(conectados() == ["marea", "aves"], "Un cable de Marea a Aves conecta los dos", dice())
        arrastrar(de: punto("lluvia"), a: punto("pulso"))
        anotar(conectados() == ["marea", "lluvia", "aves", "pulso"], "Un cable entre dos sonidos sin conectar (Lluvia a Pulso) los suma", dice())
        arrastrar(de: punto("marea"), a: punto("caja", dx: 20))
        anotar(conectados() == ["marea", "lluvia", "aves", "pulso"], "Un cable a un sonido de la misma fila (Marea a Caja) no cambia nada", dice())
        arrastrar(de: punto("arroyo"), a: CGPoint(x: Diseno.ancho - 40, y: punto("fogata").y))
        anotar(conectados() == ["marea", "lluvia", "aves", "pulso"], "Un cable soltado en un lugar vacío se recoge", dice())
        arrastrar(de: punto("rosa"), a: boton)
        anotar(conectados() == ["marea", "lluvia", "aves", "rosa", "pulso"] && !modelo.conductor.sonando,
               "Un cable de Rosa al botón la conecta, y no empieza a sonar", dice())
        arrastrar(de: punto("theta", dx: 30), a: punto("mar", dx: 25))
        anotar(conectados() == ["marea", "mar", "aves", "rosa", "theta"],
               "Un cable de Theta a Mar los conecta y saca a los que había en sus filas", dice())

        print("\nEl volumen de cada fila")
        // Conectados: marea, mar, aves, rosa y theta. El deslizador de cada fila va al final de la fila.
        func enVolumen(_ familia: Familia, _ v: CGFloat) -> CGPoint {
            let zona = Tablero.volumen(fila: familia.pista)
            return CGPoint(x: zona.minX + 5 + v * (zona.width - 10), y: zona.midY + desfase)
        }
        func volumen(_ f: Familia) -> Double { modelo.conductor.volumen(de: f) }
        let antesDeMover = conectados()
        arrastrar(de: enVolumen(.agua, 0.7), a: enVolumen(.agua, 0.2))
        anotar(abs(volumen(.agua) - 0.2) < 0.03 && volumen(.respirar) == Mezcla.volumenPorDefecto,
               "Arrastrar el deslizador de Agua baja su volumen y no toca el de las otras filas",
               String(format: "agua %.2f, respirar %.2f", volumen(.agua), volumen(.respirar)))
        arrastrar(de: enVolumen(.agua, 0.2), a: enVolumen(.agua, 1.3))
        anotar(volumen(.agua) == 1, "Hasta el tope, queda en el máximo", String(format: "%.2f", volumen(.agua)))
        clic(enVolumen(.agua, 0.72))
        anotar(volumen(.agua) == Mezcla.volumenPorDefecto, "Un clic junto a la marca lo deja justo en la marca",
               String(format: "%.3f", volumen(.agua)))
        arrastrar(de: enVolumen(.tonos, 0.7), a: enVolumen(.tonos, -0.2))
        anotar(volumen(.tonos) == 0 && modelo.conductor.conectada("theta"),
               "Hasta abajo queda en silencio, y su sonido sigue conectado", String(format: "%.2f", volumen(.tonos)))
        clic(punto("rosa"))
        clic(enVolumen(.ruido, 0.2))
        anotar(volumen(.ruido) == Mezcla.volumenPorDefecto && conectados() == ["marea", "mar", "aves", "theta"],
               "Una fila sin nada conectado no muestra deslizador: un clic ahí no cambia nada", dice())
        clic(punto("rosa"))
        arrastrar(de: enVolumen(.tonos, 0), a: enVolumen(.tonos, 0.7))
        anotar(conectados() == antesDeMover && volumen(.tonos) == Mezcla.volumenPorDefecto,
               "Mover los volúmenes no conecta ni desconecta nada", dice())

        print("\nMinutos y la ciencia")
        // Las posiciones se miden desde abajo: el pie y, sobre él, la fila de minutos.
        var pedida: Calma?
        var pidio = false
        modelo.acciones = AccionesPanel(abrirCiencia: { pedida = $0; pidio = true }, salir: {})
        clic(CGPoint(x: Diseno.margen + 34, y: alto - 19))
        anotar(pidio && pedida?.id == "rosa", "\"La ciencia\" abre la ficha del último sonido conectado", pedida?.nombre ?? "no se pidió")
        clic(CGPoint(x: Diseno.margen + 72, y: alto - 59))
        anotar(modelo.conductor.minutos == 10, "Un clic en 10 deja la pausa en 10 minutos", "\(modelo.conductor.minutos) minutos")
        // El botón de la onda va en el pie, entre "La ciencia" y "Salir".
        let botonOnda = CGPoint(x: Diseno.margen + 155, y: alto - 19)
        pidio = false
        clic(botonOnda)
        anotar(!modelo.conductor.onda && !pidio, "\"Ocultar la onda\" la oculta, y no abre la ciencia", modelo.conductor.rotuloOnda)
        clic(botonOnda)
        anotar(modelo.conductor.onda, "El mismo botón, que pasó a decir \"Mostrar la onda\", la vuelve a mostrar", modelo.conductor.rotuloOnda)

        print("\nUna versión nueva")
        // Sin versión publicada no hay línea: un clic justo sobre el pie, a la derecha, no pide ninguna página.
        var paginas: [URL] = []
        modelo.acciones = AccionesPanel(abrirCiencia: { _ in }, abrirPagina: { paginas.append($0) }, salir: {})
        // El alto se mide en una vista nueva: la del ensayo ya no sigue a su contenido.
        func medir() -> CGFloat { NSHostingView(rootView: VistaPanel(modelo: modelo)).fittingSize.height }
        let sinAviso = medir()
        let nueva = VersionPublicada(numero: "9.0", pagina: URL(string: "https://github.com/LastrarterotH/soothe/releases/tag/v9.0")!)
        modelo.versionPublicada = nueva
        pasar(0.2)
        let conAviso = medir()
        vista.frame.size.height = conAviso
        ventana.setContentSize(NSSize(width: Diseno.ancho, height: conAviso))
        vista.layoutSubtreeIfNeeded()
        pasar(0.2)
        // "Descargar" va a la derecha, en la línea sobre el pie (el pie mide 12.5 de letra más 22 de margen).
        clic(CGPoint(x: Diseno.ancho - Diseno.margen - 30, y: conAviso - 34 - 12))
        anotar(conAviso > sinAviso + 20 && paginas == [nueva.pagina],
               "Con una versión más nueva aparece una línea sobre el pie, y \"Descargar\" pide su página",
               String(format: "el panel crece %.0f pt", conAviso - sinAviso))
        modelo.versionPublicada = VersionPublicada(numero: Marca.version, pagina: nueva.pagina)
        pasar(0.2)
        anotar(abs(medir() - sinAviso) < 0.5, "Con la misma versión que corre, no hay aviso")
        modelo.versionPublicada = nil
        vista.frame.size.height = alto
        ventana.setContentSize(NSSize(width: Diseno.ancho, height: alto))
        vista.layoutSubtreeIfNeeded()
        pasar(0.2)

        print("\nEl botón y una pausa en curso")
        clic(boton)
        pasar(1.2)
        anotar(modelo.conductor.sonando && sonido.encendido, "Un clic en el botón empieza la pausa", modelo.conductor.estado(en: Date()))
        clic(punto("rosa"))
        anotar(conectados() == ["marea", "mar", "aves", "theta"] && modelo.conductor.sonando,
               "Con la pausa en curso, un clic saca un sonido y lo demás sigue", dice())
        arrastrar(de: enVolumen(.bosque, 0.7), a: enVolumen(.bosque, 0.4))
        anotar(abs(volumen(.bosque) - 0.4) < 0.03 && modelo.conductor.sonando,
               "Con la pausa en curso, bajar el volumen de una fila no la corta", String(format: "bosque %.2f", volumen(.bosque)))
        arrastrar(de: punto("manto"), a: punto("cuenco", dx: 10))
        pasar(0.5)
        anotar(conectados() == ["marea", "mar", "aves", "manto", "cuenco"] && modelo.conductor.sonando && modelo.conductor.aviso == nil,
               "Con la pausa en curso, un cable suma dos sonidos sin cortar", dice())
        clic(CGPoint(x: boton.x + 120, y: boton.y))
        anotar(!modelo.conductor.sonando && conectados().count == 5, "Un clic en la palabra Parar la detiene y la mezcla queda", dice())
        pasar(Fundido.parada + 1.2)
        anotar(!sonido.encendido, "El motor descansa cuando el sonido termina de salir")

        print("\nLa ventana del panel")
        // La ventana de verdad parte con 300 pt de alto y espera que el panel le diga cuánto mide.
        // Tiene que saberlo antes de abrirse por primera vez: si no, se abriría corta y saltaría.
        let otro = ModeloApp(conductor: Conductor(Preferencias(mezcla: ["marea"])), sonido: sonido)
        let panel = VentanaPanel(modelo: otro)
        panel.contentView?.layoutSubtreeIfNeeded()
        anotar(abs(panel.alto - alto) < 0.5, "Antes de abrirse ya sabe el alto del tablero",
               String(format: "%.0f pt de %.0f", panel.alto, alto))
        panel.alphaValue = 0                    // en pantalla, pero no se ve ni recibe nada
        panel.ignoresMouseEvents = true
        panel.orderFrontRegardless()
        pasar(0.3)
        anotar(abs(panel.alto - alto) < 0.5, "En pantalla lo conserva", String(format: "%.0f pt", panel.alto))
        panel.orderOut(nil)

        print("\nEl ícono de la barra")
        // En macOS reciente el ícono lo dibuja otro proceso: un clic sobre él le llega a la app dos veces, como clic
        // fuera del panel y como clic en el ícono. Aquí se le entregan las dos copias al panel de verdad
        // (transparente y sin teclado), en un orden y en el otro.
        let puerta = ModeloApp(conductor: Conductor(Preferencias(mezcla: ["marea"])), sonido: sonido)
        let real = VentanaPanel(modelo: puerta, modo: .invisible)
        let pantalla = NSScreen.main?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let marco = CGRect(x: pantalla.midX, y: pantalla.maxY - 24, width: 30, height: 24)
        let enIcono = CGPoint(x: marco.midX, y: marco.midY)
        // Un punto de la pantalla que no es del ícono ni del panel: a la izquierda del panel y más abajo.
        func lejos() -> CGPoint { CGPoint(x: real.frame.minX - 160, y: real.frame.minY - 60) }
        func abierto() -> Bool { puerta.panelAbierto && real.isVisible }
        func cerrado() -> Bool { !puerta.panelAbierto && !real.isVisible }
        let espera = 0.6            // más que la animación del panel y que el rebote de un clic

        real.alternar(bajo: marco)
        pasar(espera)
        anotar(abierto(), "Un clic en el ícono abre el panel")
        real.clicAfuera(en: enIcono)
        real.alternar(bajo: marco)
        pasar(espera)
        anotar(cerrado(), "Otro clic en el ícono lo cierra, cuando llega primero como clic afuera")
        real.alternar(bajo: marco)
        pasar(espera)
        anotar(abierto(), "El siguiente lo vuelve a abrir")
        real.alternar(bajo: marco)
        real.clicAfuera(en: enIcono)
        pasar(espera)
        anotar(cerrado(), "Y lo cierra también cuando llega primero como clic en el ícono")
        real.alternar(bajo: marco)
        real.clicAfuera(en: enIcono)
        pasar(espera)
        anotar(abierto(), "Al abrirlo, la otra copia de ese clic no lo cierra")
        real.clicAfuera(en: lejos())
        pasar(espera)
        anotar(cerrado(), "Un clic en otra parte de la pantalla lo cierra")
        // Si el sistema informara mal dónde está el ícono, las dos copias del clic se reconocen por lo seguidas que llegan.
        real.alternar(bajo: marco)
        real.clicAfuera(en: lejos())
        pasar(espera)
        anotar(abierto(), "Con el ícono mal ubicado, el clic que abre el panel no lo cierra enseguida")
        real.clicAfuera(en: lejos())
        real.alternar(bajo: marco)
        pasar(espera)
        anotar(cerrado(), "Con el ícono mal ubicado, el clic en el ícono con el panel abierto lo cierra y no lo reabre")
        real.alternar(bajo: marco)
        pasar(espera)
        anotar(abierto(), "Y el clic siguiente lo abre")
        // Pasó en macOS 27: un clic sobre el resalte de un sonido se iba a la app de atrás y llegaba como clic afuera.
        real.clicAfuera(en: CGPoint(x: real.frame.midX, y: real.frame.midY))
        real.clicAfuera(en: CGPoint(x: real.frame.minX + 120, y: real.frame.maxY - 134))
        pasar(espera)
        anotar(abierto(), "Un clic sobre el panel que el sistema le entregó a otra ventana no lo cierra")
        real.cerrar()
        pasar(espera)
        anotar(cerrado(), "Queda cerrado al terminar")

        print("\nLa ventanita de la Onda")
        // La ventanita de verdad, transparente y sin mouse: aparece, se mueve y se va como en la app.
        let conOnda = ModeloApp(conductor: Conductor(Preferencias(mezcla: ["marea", "mar"])), sonido: sonido)
        let ente = EnteOnda(modelo: conOnda)
        let onda = VentanaOnda(modelo: conOnda, ente: ente, modo: .invisible)
        /// Un clic en un punto de la ventanita, medido desde su esquina de abajo a la izquierda.
        func clicEnLaOnda(_ p: CGPoint) {
            for tipo in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                numero += 1
                guard let e = NSEvent.mouseEvent(with: tipo, location: onda.vista.convert(p, to: nil), modifierFlags: [],
                                                 timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: onda.windowNumber,
                                                 context: nil, eventNumber: numero, clickCount: 1,
                                                 pressure: tipo == .leftMouseUp ? 0 : 1) else { continue }
                onda.sendEvent(e)
                pasar(0.03)
            }
        }
        let enLaEquis = CGPoint(x: MedidasOnda.cierre.midX, y: MedidasOnda.cierre.midY)
        func enPantalla() -> Bool { onda.aLaVista && onda.isVisible }
        func fuera() -> Bool { !onda.aLaVista && !onda.isVisible }
        pasar(0.3)
        anotar(fuera() && onda.vista.senal == .quieta, "En silencio no está en la pantalla")
        conOnda.alternar()
        pasar(1.2)
        let alEmpezar = onda.vista.senal
        anotar(enPantalla() && alEmpezar.viva, "Al empezar una pausa aparece sola, con la onda viva", "dice \"\(onda.vista.palabra)\"")
        pasar(2.2)
        let despues = onda.vista.senal
        anotar(despues != alEmpezar && despues.amplitud > alEmpezar.amplitud && onda.vista.palabra == "Inhala",
               "La onda se levanta mientras la guía dice Inhala",
               String(format: "de %.2f a %.2f", alEmpezar.amplitud, despues.amplitud))
        clicEnLaOnda(enLaEquis)
        anotar(!conOnda.conductor.onda && conOnda.conductor.sonando, "Un clic en su × la oculta, y la pausa sigue")
        pasar(0.7)
        anotar(fuera(), "Oculta, sale de la pantalla aunque siga sonando")
        conOnda.fijarOnda(true)
        pasar(0.6)
        anotar(enPantalla(), "Pedirla de nuevo con la pausa en curso la trae de vuelta")
        conOnda.alternar()
        pasar(0.8)
        let parando = enPantalla()
        pasar(VentanaOnda.despedida + 0.4)
        anotar(parando && fuera() && onda.vista.senal == .quieta && !ente.despierta,
               "Al parar se queda un momento, la onda vuelve a ser la marca y después se va sola")
        conOnda.fijarOnda(false)
        pasar(0.2)
        conOnda.fijarOnda(true)
        pasar(0.6)
        let asomada = enPantalla()
        pasar(VentanaOnda.vistazo + 0.6)
        anotar(asomada && fuera(), "Pedirla en silencio la asoma un momento: así se ve dónde vive")
        conOnda.fijarOnda(false)
        conOnda.alternar()
        pasar(0.8)
        anotar(fuera() && conOnda.conductor.sonando, "Oculta, una pausa nueva no la trae")
        conOnda.alternar()
        pasar(Fundido.parada + 1.2)

        print("\nLa maceta")
        // En la cabecera del panel: un clic en la maceta pide la repisa, y nada más.
        var repisas = 0
        pidio = false
        modelo.acciones = AccionesPanel(abrirCiencia: { _ in pidio = true }, abrirRepisa: { repisas += 1 }, salir: {})
        let antesDeLaMaceta = conectados()
        let grupo = Maceta.Cabecera.ancho(repisa: Maceta.estado(pausas: modelo.conductor.pausas).repisa)
        clic(CGPoint(x: Diseno.ancho - Diseno.margen - Maceta.Cabecera.planta / 2, y: 50))
        anotar(repisas == 1 && !pidio && conectados() == antesDeLaMaceta && !modelo.conductor.sonando,
               "Un clic en la maceta de la cabecera pide la repisa, y no toca nada más", "pedidos: \(repisas)")
        clic(CGPoint(x: Diseno.ancho - Diseno.margen - grupo - 30, y: 50))
        anotar(repisas == 1 && !pidio, "Un clic en la frase de al lado no pide nada", "pedidos: \(repisas)")
        // Una pausa que el usuario para antes del cuenco no suma, y la ventanita se despide como siempre.
        anotar(conOnda.conductor.pausas == 0 && onda.vista.maceta == nil, "Las pausas que se pararon a mano en este ensayo no sumaron hojas",
               "\(conOnda.conductor.pausas) pausas")
        // Una pausa que llega a su cuenco, con el reloj adelantado: suma una hoja y la ventanita la muestra antes de irse.
        var adelanto = 0.0
        let conMaceta = ModeloApp(conductor: Conductor(Preferencias(mezcla: ["mar"], minutos: 3), pausas: 8), sonido: sonido,
                                  ahora: { Date().addingTimeInterval(adelanto) })
        let ondaMaceta = VentanaOnda(modelo: conMaceta, ente: EnteOnda(modelo: conMaceta), modo: .invisible)
        pasar(0.3)
        conMaceta.alternar()
        pasar(1.0)
        let sonaba = conMaceta.conductor.sonando && ondaMaceta.aLaVista && ondaMaceta.vista.maceta == nil
        adelanto = 3 * 60
        pasar(0.6)          // el reloj del modelo mira cada cuarto de segundo
        anotar(sonaba && !conMaceta.conductor.sonando && conMaceta.conductor.pausas == 9,
               "Una pausa que llega a su cuenco suma una a la cuenta", "\(conMaceta.conductor.pausas) pausas")
        pasar(Maceta.Final.aquieta + 0.6)
        anotar(ondaMaceta.aLaVista && ondaMaceta.vista.maceta?.pausas == 9 && ondaMaceta.vista.palabra == "9 pausas",
               "La ventanita no se va: la onda se vuelve suelo y aparece la maceta", "dice \"\(ondaMaceta.vista.palabra)\"")
        pasar(Maceta.brote)
        let avance = ondaMaceta.vista.maceta?.t ?? 0
        anotar(ondaMaceta.aLaVista && avance > Maceta.Final.baja + Maceta.brote * 0.75,
               "La hoja nueva sale con la ventanita todavía a la vista", String(format: "a los %.1f s de %.1f", avance, Maceta.Final.movimiento))
        pasar(Maceta.Final.despedida - Maceta.brote - Maceta.Final.aquieta + 1.2)
        anotar(!ondaMaceta.aLaVista && !ondaMaceta.isVisible && ondaMaceta.vista.maceta == nil,
               "Después se va sola, y la próxima pausa parte otra vez con la onda")
        anotar(!conMaceta.hojaPorVer, "Como la hoja salió entera en la ventanita, no queda esperando al panel")
        pasar(Fundido.final - Maceta.Final.despedida)

        print("\nLa repisa")
        // La ventana de verdad, transparente y sin mouse. Crece con las macetas y, cuando son muchas, se desplaza.
        func abrirRepisa(_ m: ModeloApp) -> (duena: VentanaRepisa, ventana: NSWindow) {
            let duena = VentanaRepisa(modelo: m)
            let w = duena.ventanaDeEnsayo()
            w.alphaValue = 0
            w.ignoresMouseEvents = true
            w.orderFrontRegardless()
            pasar(0.4)
            return (duena, w)
        }
        func desplazable(en vista: NSView?) -> NSScrollView? {
            guard let vista else { return nil }
            if let s = vista as? NSScrollView { return s }
            for hija in vista.subviews { if let s = desplazable(en: hija) { return s } }
            return nil
        }
        func foto(_ w: NSWindow, _ nombre: String) {
            guard let fotos, let vista = w.contentView, let rep = vista.bitmapImageRepForCachingDisplay(in: vista.bounds) else { return }
            vista.cacheDisplay(in: vista.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: fotos.appendingPathComponent(nombre + ".png"))
        }
        let tabla = Maceta.Repisa.altoTabla
        var altos: [Int: CGFloat] = [:]
        for pausas in [0, 37, 206, 6 * 6 * Maceta.hojas + 3, 1500] {
            let (_, w) = abrirRepisa(ModeloApp(conductor: Conductor(Preferencias(mezcla: ["marea"]), pausas: pausas)))
            altos[pausas] = w.contentLayoutRect.height
            foto(w, "repisa-\(pausas)")
            if pausas == 1500 {
                let s = desplazable(en: w.contentView)
                let documento = s?.documentView?.frame.height ?? 0, ventanilla = s?.contentView.bounds ?? .zero
                let abajo = (s?.documentView?.isFlipped ?? true) ? abs(ventanilla.maxY - documento) < 1 : abs(ventanilla.minY) < 1
                anotar(s != nil && documento > ventanilla.height + tabla && abajo,
                       "Con 107 macetas la repisa se desplaza, y abre mostrando las últimas",
                       String(format: "%.0f pt de tablas en una ventanilla de %.0f", documento, ventanilla.height))
            }
            w.orderOut(nil)
        }
        let vacia = altos[0] ?? 0, dos = altos[37] ?? 0, catorce = altos[206] ?? 0, llena = altos[6 * 6 * Maceta.hojas + 3] ?? 0
        anotar(vacia > tabla + 40 && vacia < tabla + 90 && dos > tabla + 30 && dos <= vacia,
               "Vacía o con dos macetas, la ventana mide una tabla más su texto", String(format: "%.0f y %.0f pt", vacia, dos))
        anotar(abs(catorce - dos - 2 * tabla) < 0.5 && abs(llena - dos - 5 * tabla) < 0.5,
               "Cada seis macetas suman una tabla: con 14 son tres, con 36 son seis", String(format: "%.0f y %.0f pt", catorce, llena))
        anotar(abs((altos[1500] ?? 0) - llena) < 0.5, "Con más de seis tablas la ventana no crece más", String(format: "%.0f pt", altos[1500] ?? 0))
        // Abierta mientras termina una pausa: llega la séptima maceta y la ventana crece hacia abajo, sin mover su borde de arriba.
        var corrido = 0.0
        let creciendo = ModeloApp(conductor: Conductor(Preferencias(mezcla: ["mar"], minutos: 3), pausas: 7 * Maceta.hojas), sonido: sonido,
                                  ahora: { Date().addingTimeInterval(corrido) })
        let (_, abierta) = abrirRepisa(creciendo)
        let antes = abierta.frame
        creciendo.alternar()
        pasar(0.6)
        corrido = 3 * 60
        pasar(1.0)
        let despuesDeCrecer = abierta.frame
        anotar(creciendo.conductor.pausas == 7 * Maceta.hojas + 1 && abs(despuesDeCrecer.height - antes.height - tabla) < 0.5
               && abs(despuesDeCrecer.maxY - antes.maxY) < 0.5 && abs(despuesDeCrecer.minX - antes.minX) < 0.5,
               "Abierta cuando llega la séptima maceta, crece una tabla hacia abajo sin mover su borde de arriba",
               String(format: "de %.0f a %.0f pt", antes.height, despuesDeCrecer.height))
        foto(abierta, "repisa-creciendo")
        abierta.orderOut(nil)
        pasar(Fundido.final + 0.5)

        print("\nLa hoja que nadie vio salir")
        // Con la onda oculta y el panel cerrado, nadie muestra la hoja de la pausa que termina: espera a que el panel
        // se abra. El panel es el de verdad, transparente; la maceta de su cabecera se mira en fotos tomadas sin mostrarlo.
        var corre = 0.0
        let sinOnda = ModeloApp(conductor: Conductor(Preferencias(mezcla: ["mar"], minutos: 3, onda: false), pausas: 8), sonido: sonido,
                                ahora: { Date().addingTimeInterval(corre) })
        let panelHoja = VentanaPanel(modelo: sinOnda, modo: .invisible)
        let ondaOculta = VentanaOnda(modelo: sinOnda, ente: EnteOnda(modelo: sinOnda), modo: .invisible)
        /// Cuántos puntos de tinta hay en el lugar de la maceta que crece, en la cabecera. Con una carpeta, deja la foto.
        func tinta(_ nombre: String) -> Int {
            guard let vista = panelHoja.contentView, let rep = vista.bitmapImageRepForCachingDisplay(in: vista.bounds) else { return -1 }
            vista.cacheDisplay(in: vista.bounds, to: rep)
            if let fotos { try? rep.representation(using: .png, properties: [:])?.write(to: fotos.appendingPathComponent(nombre + ".png")) }
            let k = CGFloat(rep.pixelsWide) / max(1, vista.bounds.width)
            let lugar = CGRect(x: Diseno.ancho - Diseno.margen - Maceta.Cabecera.planta, y: 2,
                               width: Maceta.Cabecera.planta, height: Maceta.Cabecera.alto)
            var oscuros = 0
            for y in Int(lugar.minY * k)..<Int(lugar.maxY * k) {
                for x in Int(lugar.minX * k)..<Int(lugar.maxX * k) {
                    guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                    if color.redComponent + color.greenComponent + color.blueComponent < 1.2 { oscuros += 1 }
                }
            }
            return oscuros
        }
        func abrirPanel() { panelHoja.mostrar(bajo: marco) }
        func cerrarPanel() { panelHoja.cerrar(); pasar(0.4) }
        panelHoja.contentView?.layoutSubtreeIfNeeded()
        abrirPanel()
        pasar(0.5)
        let conOcho = tinta("hoja-0-antes")
        cerrarPanel()
        sinOnda.alternar()
        pasar(1.0)
        corre = 3 * 60
        pasar(0.6)
        anotar(!sinOnda.conductor.sonando && sinOnda.conductor.pausas == 9 && sinOnda.hojaPorVer && !ondaOculta.aLaVista,
               "Con la onda oculta y el panel cerrado, la pausa suma su hoja y queda anotado que nadie la vio salir",
               "\(sinOnda.conductor.pausas) pausas")
        pasar(Maceta.brote + 0.6)
        anotar(sinOnda.hojaPorVer, "Mientras el panel siga cerrado, la hoja espera")
        abrirPanel()
        pasar(0.3)
        let alAbrir = tinta("hoja-1-al-abrir")
        anotar(conOcho > 0 && alAbrir == conOcho, "Al abrir el panel, la maceta se ve primero como estaba antes de esa pausa",
               "\(alAbrir) puntos de tinta, eran \(conOcho)")
        pasar(Maceta.esperaAlAbrir - 0.3 + Maceta.brote * 0.5)
        let aMedias = tinta("hoja-2-saliendo")
        cerrarPanel()
        pasar(Maceta.brote)
        anotar(aMedias > alAbrir && sinOnda.hojaPorVer,
               "Enseguida la hoja empieza a salir, y si el panel se cierra antes de que termine, sigue esperando",
               "\(aMedias) puntos a medio salir")
        abrirPanel()
        pasar(0.3)
        let deNuevo = tinta("hoja-3-al-reabrir")
        pasar(Maceta.esperaAlAbrir - 0.3 + Maceta.brote + 0.4)
        let entera = tinta("hoja-4-entera")
        anotar(deNuevo == conOcho && entera > conOcho && !sinOnda.hojaPorVer,
               "Al abrirlo de nuevo sale desde el principio, y cuando termina de salir a la vista deja de esperar",
               "\(deNuevo) puntos al reabrir, \(entera) con la hoja entera")
        cerrarPanel()
        abrirPanel()
        pasar(0.3)
        let yaVista = tinta("hoja-5-ya-vista")
        anotar(yaVista == entera && !sinOnda.hojaPorVer, "Ya vista, la próxima vez que se abre el panel la maceta está entera desde el principio",
               "\(yaVista) puntos")
        // Con el panel abierto cuando la pausa termina, la hoja sale ahí mismo, como siempre.
        sinOnda.alternar()
        pasar(1.0)
        corre += 3 * 60
        pasar(0.6)
        let sumo = !sinOnda.conductor.sonando && sinOnda.conductor.pausas == 10 && sinOnda.hojaPorVer
        pasar(Maceta.brote + 0.4)
        let conDiez = tinta("hoja-6-la-siguiente")
        anotar(sumo && !sinOnda.hojaPorVer && conDiez > entera,
               "Con el panel abierto cuando la pausa termina, la hoja sale ahí mismo y queda vista", "\(conDiez) puntos con diez hojas")
        cerrarPanel()
        pasar(Fundido.final + 0.5)
        // La ventanita alcanza a mostrar la maceta, pero la ocultan antes de que la hoja termine de salir.
        conMaceta.alternar()
        pasar(1.0)
        adelanto += 3 * 60
        pasar(0.6 + Maceta.Final.aquieta + 0.4)
        let asomaba = ondaMaceta.aLaVista && conMaceta.conductor.pausas == 10
        conMaceta.fijarOnda(false)
        pasar(Maceta.Final.movimiento)
        anotar(asomaba && !ondaMaceta.aLaVista && conMaceta.hojaPorVer,
               "Si ocultan la ventanita antes de que la hoja termine de salir, esa hoja queda esperando al panel")
        pasar(Fundido.final + 0.5)

        ventana.orderOut(nil)
        print(fallas == 0 ? "\nLos gestos del tablero funcionan." : "\nFallaron \(fallas) comprobaciones.")
        return fallas == 0
    }
}
