import SwiftUI
import AppKit

/// Entrega la hora a su contenido: fija en las muestras, viva (cada `cada` segundos) cuando hay algo que cambia,
/// o la del momento en que se dibuja.
struct ConHora<Contenido: View>: View {
    var fija: Date?
    var cada: Double?
    @ViewBuilder var contenido: (Date) -> Contenido

    var body: some View {
        if let fija {
            contenido(fija)
        } else if let cada {
            TimelineView(.periodic(from: .now, by: cada)) { contenido($0.date) }
        } else {
            contenido(Date())
        }
    }
}

/// Las medidas del tablero. Todo sale de aquí: dónde va cada sonido, por dónde pasan los cables y dónde se sueltan.
/// Las coordenadas parten de la esquina de arriba a la izquierda del tablero.
enum Tablero {
    static let espacio = "tablero"
    /// La línea vertical que junta todos los cables y baja hasta el botón: pasa por su centro.
    static let espina: CGFloat = Diseno.margen + boton / 2
    /// Dónde empieza el nombre de cada fila.
    static let rotulo: CGFloat = 52
    /// El borde izquierdo del aro de la primera columna.
    static let primera: CGFloat = 112
    /// De un sonido al siguiente.
    static let columna: CGFloat = 88
    /// El alto de cada fila, con su riel.
    static let fila: CGFloat = 44
    /// Del borde de arriba de la fila al centro de sus aros.
    static let eje: CGFloat = 19
    static let aro: CGFloat = 16
    /// El radio de las esquinas de un cable.
    static let curva: CGFloat = 6
    /// El alto de la franja de lectura, entre el tablero y el botón.
    static let lectura: CGFloat = 30
    static let boton: CGFloat = 28
    /// El aire sobre y bajo el botón.
    static let aireBoton: CGFloat = 16
    /// El deslizador de volumen de cada fila: va después del último sonido, hasta el margen.
    static let volumen: CGFloat = 460
    static var anchoVolumen: CGFloat { Diseno.ancho - Diseno.margen - volumen }
    /// El grosor de un cable conectado y el de los que esperan.
    static let trazo: CGFloat = 2
    static let trazoBase: CGFloat = 1
    /// Las cuentas que bajan por los cables mientras suena: cada cuántos puntos va una y a qué velocidad (pt/s).
    static let entreCuentas: CGFloat = 26
    static let velocidad: CGFloat = 26

    static let filas = Familia.allCases
    /// Los sonidos de cada fila, de izquierda a derecha.
    static let sonidos: [[Calma]] = filas.map { Catalogo.de($0) }

    static var alto: CGFloat { CGFloat(filas.count) * fila }
    /// El alto de la fila del botón, sin su filete.
    static var altoBoton: CGFloat { aireBoton * 2 + boton }
    /// Tablero, franja de lectura y fila del botón: lo que recorren los cables.
    static var altoCableado: CGFloat { alto + lectura + altoBoton }

    /// El centro del aro de un sonido.
    static func centro(fila f: Int, columna c: Int) -> CGPoint {
        CGPoint(x: primera + CGFloat(c) * columna + aro / 2, y: CGFloat(f) * fila + eje)
    }

    /// La altura del riel de una fila: la línea de abajo, por donde corre su cable.
    static func riel(_ f: Int) -> CGFloat { CGFloat(f + 1) * fila - trazo / 2 }

    /// La casilla de un sonido: lo que se toca y donde se suelta un cable.
    static func casilla(fila f: Int, columna c: Int) -> CGRect {
        CGRect(x: primera + CGFloat(c) * columna - 7, y: CGFloat(f) * fila + eje - 14, width: columna - 4, height: 28)
    }

    /// La zona del deslizador de volumen de una fila.
    static func volumen(fila f: Int) -> CGRect {
        CGRect(x: volumen, y: CGFloat(f) * fila + eje - 12, width: anchoVolumen, height: 24)
    }

    static var centroBoton: CGPoint { CGPoint(x: espina, y: alto + lectura + aireBoton + boton / 2) }

    /// En qué fila y columna está un sonido.
    static func lugar(de id: String) -> (fila: Int, columna: Int)? {
        for (f, fila) in sonidos.enumerated() {
            if let c = fila.firstIndex(where: { $0.id == id }) { return (f, c) }
        }
        return nil
    }

    /// El sonido que hay bajo un punto, con un poco de holgura: así es fácil acertarle con un cable.
    static func sonido(en punto: CGPoint) -> Calma? {
        for (f, fila) in sonidos.enumerated() {
            for (c, calma) in fila.enumerated() where casilla(fila: f, columna: c).insetBy(dx: -2, dy: -7).contains(punto) {
                return calma
            }
        }
        return nil
    }

    static func sobreBoton(_ punto: CGPoint) -> Bool {
        hypot(punto.x - centroBoton.x, punto.y - centroBoton.y) <= boton / 2 + 10
    }
}

/// Un cable que se está tirando: de qué sonido sale y por dónde va su punta.
struct CableVivo: Equatable {
    var desde: String
    var punto: CGPoint
}

/// Lo que el panel muestra sin que nadie lo toque. Solo para las muestras dibujadas.
struct MuestraPanel {
    /// El sonido que tiene el cursor encima.
    var mirando: String? = nil
    var cable: CableVivo? = nil
    /// El sonido que se acaba de conectar.
    var reciente: String? = nil
    /// La fila cuyo volumen tiene el cursor encima.
    var volumen: Familia? = nil
    /// Cuánto salió la hoja de la última pausa, de 0 a 1.
    var avanceMaceta: Double = 1
}

/// Contenido del panel: el tablero con todos los sonidos, Empezar, cuánto rato y a qué volumen.
/// Crece con el contenido y avisa su alto.
struct VistaPanel: View {
    let modelo: ModeloApp
    /// Solo para las muestras: congela el reloj en esta hora.
    var fija: Date?
    var alCambiarAlto: (CGFloat) -> Void

    /// El sonido que tiene el cursor encima.
    @State private var mirando: String?
    @State private var cable: CableVivo?
    /// El último sonido que la persona conectó: de ese habla "La ciencia".
    @State private var ultima: String?
    /// El sonido recién conectado: por unos segundos la franja dice qué es, aunque el cursor ya no esté encima.
    @State private var reciente: String?
    @State private var turno = 0
    /// La fila cuyo deslizador de volumen tiene el cursor encima, y la que se está arrastrando.
    @State private var volumenMirado: Familia?
    @State private var volumenEnMano: Familia?
    /// Cuándo empieza a salir la última hoja de la maceta, mientras esa hoja todavía está saliendo.
    @State private var brote: Date?
    @State private var turnoBrote = 0
    private let avanceMaceta: Double
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    init(modelo: ModeloApp, fija: Date? = nil, muestra: MuestraPanel = MuestraPanel(),
         alCambiarAlto: @escaping (CGFloat) -> Void = { _ in }) {
        self.modelo = modelo
        self.fija = fija
        self.alCambiarAlto = alCambiarAlto
        _mirando = State(initialValue: muestra.mirando)
        _cable = State(initialValue: muestra.cable)
        _reciente = State(initialValue: muestra.reciente)
        _volumenMirado = State(initialValue: muestra.volumen)
        avanceMaceta = muestra.avanceMaceta
    }

    /// Cuánto rato la franja habla del sonido recién conectado.
    private static let ratoReciente: UInt64 = 5_000_000_000

    private var c: Conductor { modelo.conductor }
    /// Hay algo en pantalla que cambia con el tiempo.
    private var vivo: Bool { modelo.panelAbierto && c.sonando }
    private var trazado: Animation? { sinMovimiento ? nil : .easeOut(duration: 0.28) }

    var body: some View {
        VStack(spacing: 0) {
            cabeza
            ZStack(alignment: .topLeading) {
                resalte
                cableado
                VStack(spacing: 0) {
                    tablero
                    lectura
                    principal
                }
                cableSuelto
            }
            .coordinateSpace(.named(Tablero.espacio))
            .filete(.bottom, Diseno.tinta)
            ajustes
            if let v = versionParaAvisar(modelo.versionPublicada, actual: Marca.version) { versionNueva(v) }
            pie
        }
        .frame(width: Diseno.ancho)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: Diseno.radio))
        .overlay(RoundedRectangle(cornerRadius: Diseno.radio).strokeBorder(Color.black.opacity(0.2), lineWidth: Diseno.filo))
        .foregroundStyle(Diseno.tinta)
        .environment(\.colorScheme, .light)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { alCambiarAlto($0) }
        .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
        .onChange(of: modelo.panelAbierto) { _, abierto in
            if abierto {
                // Una pausa sumó una hoja y nadie la vio salir: sale ahora, apenas el panel termina de entrar.
                if modelo.hojaPorVer { brotar(tras: Maceta.esperaAlAbrir) }
            } else {
                // Al cerrarse el panel no llega el aviso de que el cursor salió: se limpia aquí.
                mirando = nil; cable = nil; reciente = nil; volumenMirado = nil; volumenEnMano = nil
            }
        }
        .task(id: turno) {
            guard fija == nil, reciente != nil else { return }
            try? await Task.sleep(nanoseconds: Self.ratoReciente)
            if !Task.isCancelled { reciente = nil }
        }
        .onChange(of: c.pausas) { antes, ahora in
            // Una pausa sumó una hoja: si el panel está a la vista, se la ve salir. Si no, espera a que se abra.
            if ahora > antes, modelo.panelAbierto { brotar(tras: 0) }
        }
        .task(id: turnoBrote) {
            guard let brote else { return }
            let falta = brote.timeIntervalSinceNow + Maceta.brote + 0.1
            try? await Task.sleep(nanoseconds: UInt64(max(0, falta) * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self.brote = nil
            // Salió entera con el panel a la vista: ya está vista. Si lo cerraron antes, empieza de nuevo al abrirlo.
            if modelo.panelAbierto { modelo.vioLaHoja() }
        }
    }

    /// La hoja de la última pausa empieza a salir en la maceta de la cabecera, después de `espera` segundos.
    private func brotar(tras espera: Double) {
        guard fija == nil else { return }
        // Con el movimiento reducido no hay nada que ver salir: la hoja ya está en su lugar.
        guard !sinMovimiento else { modelo.vioLaHoja(); return }
        brote = Date().addingTimeInterval(espera)
        turnoBrote += 1
    }

    /// Hay una hoja que todavía no se vio salir: la maceta espera como estaba antes de esa pausa.
    private var hojaEsperando: Bool { fija == nil && !sinMovimiento && modelo.hojaPorVer }

    // 1. Cabecera: la marca, qué está pasando y la maceta
    private var cabeza: some View {
        let grupo = Maceta.Cabecera.ancho(repisa: Maceta.estado(pausas: c.pausas).repisa)
        return HStack(alignment: .bottom) {
            // El logotipo no cede lugar: si la frase no cabe, es la frase la que se acorta.
            Logotipo(tamano: 40).fixedSize().altoDeLinea(36)
            Spacer(minLength: 8)
            ConHora(fija: fija, cada: vivo && c.respira ? 0.1 : nil) { ahora in
                // Con la repisa llena y dos sonidos de nombre largo, la frase no cabe: entonces los cuenta.
                ViewThatFits(in: .horizontal) {
                    Text(c.estado(en: ahora)).lineLimit(1)
                    Text(c.estadoBreve(en: ahora)).lineLimit(1)
                }
                .font(Diseno.letra(12.5)).foregroundStyle(Diseno.gris)
                .altoDeLinea(12.5 * 1.45)
                .padding(.bottom, 2)
            }
            // La palabra queda a la izquierda de la maceta y de su repisa, y ocupa lo que necesite.
            .padding(.trailing, grupo + 8)
            .layoutPriority(1)
        }
        .padding(EdgeInsets(top: 20, leading: Diseno.margen, bottom: 14, trailing: Diseno.margen))
        .overlay(alignment: .bottomTrailing) { maceta.padding(.trailing, Diseno.margen) }
        .filete(.bottom, Diseno.tinta)
    }

    /// La maceta, apoyada en la línea de la cabecera: suma una hoja con cada pausa que llega a su cuenco.
    /// Al tocarla se abre la repisa, con todas las que florecieron.
    private var maceta: some View {
        Button { modelo.acciones.abrirRepisa() } label: {
            Group {
                if let brote, fija == nil {
                    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !modelo.panelAbierto)) { hora in
                        GrupoMaceta(pausas: c.pausas, avance: hora.date.timeIntervalSince(brote) / Maceta.brote)
                    }
                } else {
                    GrupoMaceta(pausas: c.pausas, avance: hojaEsperando ? 0 : avanceMaceta)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("La maceta suma una hoja con cada pausa que llega a su cuenco. Tócala para ver la repisa.")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("La maceta")
        .accessibilityValue(Maceta.descripcion(c.pausas))
        .accessibilityHint("Abre la repisa.")
        .accessibilityAddTraits(.isButton)
    }

    // 2. El tablero: una fila por familia, todos los sonidos a la vista. De cada fila se conecta uno.
    private var tablero: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(Tablero.filas.enumerated()), id: \.element) { f, familia in
                Text(familia.titulo)
                    .font(Diseno.letra(12.5)).lineaCSS(12.5)
                    .foregroundStyle(Diseno.gris)
                    .frame(width: 58, alignment: .leading)
                    .position(x: Tablero.rotulo + 29, y: CGFloat(f) * Tablero.fila + Tablero.eje)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(Tablero.sonidos[f].enumerated()), id: \.element.id) { columna, calma in
                    nodo(calma, fila: f, columna: columna)
                }
                volumen(familia, fila: f)
            }
        }
        .frame(width: Diseno.ancho, height: Tablero.alto)
    }

    /// El volumen propio de una fila: aparece al final de la fila cuando tiene un sonido conectado.
    private func volumen(_ familia: Familia, fila: Int) -> some View {
        let zona = Tablero.volumen(fila: fila)
        let conectada = c.conectada(en: familia) != nil
        return ZStack {
            if conectada {
                Deslizador(valor: c.volumen(de: familia), perilla: 10, alto: zona.height, marca: Mezcla.volumenPorDefecto,
                           rotulo: "Volumen de \(familia.titulo)",
                           alArrastrar: { volumenEnMano = $0 ? familia : nil }) { modelo.fijarVolumen(de: familia, $0) }
                    .onHover { dentro in
                        if dentro { volumenMirado = familia } else if volumenMirado == familia { volumenMirado = nil }
                    }
                    .transition(.opacity)
            }
        }
        .frame(width: zona.width, height: zona.height)
        .animation(trazado, value: conectada)
        // Mientras se desvanece ya no se puede tocar.
        .allowsHitTesting(conectada)
        .position(x: zona.midX, y: zona.midY)
    }

    /// De dónde sale el cable que se está tirando.
    private var origen: Calma? { cable.flatMap { Catalogo.calma($0.desde) } }
    /// El sonido sobre el que está la punta del cable, si no es el mismo del que sale.
    private var bajoElCable: Calma? {
        guard let cable, let s = Tablero.sonido(en: cable.punto), s.id != cable.desde else { return nil }
        return s
    }
    /// Donde el cable se puede soltar: un sonido de otra fila.
    private var destino: Calma? {
        guard let o = origen, let d = bajoElCable, d.familia != o.familia else { return nil }
        return d
    }

    private func nodo(_ calma: Calma, fila: Int, columna: Int) -> some View {
        let casilla = Tablero.casilla(fila: fila, columna: columna)
        let conectado = c.conectada(calma.id)
        let esOrigen = origen?.id == calma.id
        // Con un cable en la mano, los de su misma fila se apagan: no se mezclan con él.
        let noCombina = origen != nil && !esOrigen && origen?.familia == calma.familia
        return Nodo(calma: calma, conectado: conectado, enchufado: esOrigen || destino?.id == calma.id,
                    encima: cable == nil && mirando == calma.id)
            .opacity(noCombina ? 0.28 : 1)
            .frame(width: casilla.width - 7, height: casilla.height, alignment: .leading)
            .padding(.leading, 7)
            .contentShape(Rectangle())
            .onHover { dentro in
                if dentro { mirando = calma.id } else if mirando == calma.id { mirando = nil }
            }
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named(Tablero.espacio))
                .onChanged { g in
                    // Hasta que el cursor se aleja un poco es un clic; después, un cable.
                    if cable != nil || hypot(g.translation.width, g.translation.height) > 5 {
                        cable = CableVivo(desde: calma.id, punto: g.location)
                    }
                }
                .onEnded { g in
                    if cable != nil { soltar(calma, en: g.location) } else { tocar(calma) }
                })
            .help("\(calma.respaldo.nombre). \(calma.respaldo.explicacion)")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(calma.nombre)
            .accessibilityValue("\(conectado ? "Conectado" : "Sin conectar"). \(calma.linea) \(calma.respaldo.nombre).")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { tocar(calma) }
            .position(x: casilla.midX, y: casilla.midY)
    }

    private func tocar(_ calma: Calma) {
        modelo.tocar(calma)
        if modelo.conductor.conectada(calma.id) { conecte(calma) } else { reciente = nil }
    }

    /// La persona acaba de conectar este sonido: de él habla "La ciencia" y, por un rato, la franja.
    private func conecte(_ calma: Calma) {
        ultima = calma.id
        reciente = calma.id
        turno += 1
    }

    /// Soltar el cable: sobre un sonido de otra fila quedan conectados los dos; sobre el botón, el de origen.
    /// En cualquier otro lugar el cable se recoge y nada cambia.
    private func soltar(_ origen: Calma, en punto: CGPoint) {
        cable = nil
        if let d = Tablero.sonido(en: punto), d.familia != origen.familia {
            modelo.conectar([origen, d])
            if modelo.conductor.conectada(d.id) { conecte(d) }
        } else if Tablero.sobreBoton(punto) {
            modelo.conectar([origen])
            if modelo.conductor.conectada(origen.id) { conecte(origen) }
        }
    }

    // El fondo de la casilla que tiene el cursor (o la punta del cable) encima. Va bajo los cables.
    @ViewBuilder private var resalte: some View {
        let id = cable == nil ? mirando : destino?.id
        if let id, let lugar = Tablero.lugar(de: id) {
            let casilla = Tablero.casilla(fila: lugar.fila, columna: lugar.columna)
            RoundedRectangle(cornerRadius: 7).fill(Diseno.suave)
                .frame(width: casilla.width, height: casilla.height)
                .position(x: casilla.midX, y: casilla.midY)
                .frame(width: Diseno.ancho, height: Tablero.altoCableado)
                .allowsHitTesting(false)
        }
    }

    // 3. Los cables. En gris, todo el cableado: cada sonido llega al riel de su fila, y los rieles a la espina que baja
    // al botón. En tinta, el camino de cada sonido conectado. Mientras suena, por ellos bajan cuentas.
    private var cableado: some View {
        let conectados = c.conectadas.compactMap { Tablero.lugar(de: $0.id) }
        let fin = Tablero.centroBoton.y
        // La espina se entinta desde el riel del conectado de más arriba.
        let comienzo = conectados.first.map { Tablero.riel($0.fila) + Tablero.curva } ?? fin
        let tinta = StrokeStyle(lineWidth: Tablero.trazo, lineCap: .butt, lineJoin: .round)
        return ZStack(alignment: .topLeading) {
            Canvas { ctx, _ in
                ctx.stroke(Self.cableadoBase, with: .color(Diseno.linea), lineWidth: Tablero.trazoBase)
            }
            ForEach(Array(Tablero.sonidos.enumerated()), id: \.offset) { f, fila in
                ForEach(Array(fila.enumerated()), id: \.element.id) { columna, calma in
                    Rama(fila: f, columna: columna)
                        .trim(from: 0, to: c.conectada(calma.id) ? 1 : 0)
                        .stroke(Diseno.tinta, style: tinta)
                        .animation(trazado, value: c.conectada(calma.id))
                }
            }
            Espina(desde: comienzo, hasta: fin)
                .stroke(Diseno.tinta, style: tinta)
                .opacity(conectados.isEmpty ? 0 : 1)
                .animation(trazado, value: comienzo)
            if c.sonando && !sinMovimiento {
                if let fija {
                    cuentas(conectados, desde: comienzo, hasta: fin, en: fija)
                } else {
                    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !modelo.panelAbierto)) {
                        cuentas(conectados, desde: comienzo, hasta: fin, en: $0.date)
                    }
                }
            }
        }
        .frame(width: Diseno.ancho, height: Tablero.altoCableado)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Todo el cableado, conectado o no: los rieles, la bajada de cada sonido a su riel y la espina.
    /// Va medio punto corrido respecto de los cables en tinta: así sus líneas de 1 pt caen justo sobre los píxeles
    /// y las de tinta, de 2 pt, las tapan enteras.
    private static let cableadoBase: Path = {
        var p = Path()
        let m = (Tablero.trazo - Tablero.trazoBase) / 2
        let x = Tablero.espina + m, r = Tablero.curva
        for (f, fila) in Tablero.sonidos.enumerated() {
            let y = Tablero.riel(f) + m
            p.move(to: CGPoint(x: Diseno.ancho, y: y))
            p.addLine(to: CGPoint(x: x + r, y: y))
            p.addArc(tangent1End: CGPoint(x: x, y: y), tangent2End: CGPoint(x: x, y: y + r), radius: r)
            for columna in fila.indices {
                let centro = Tablero.centro(fila: f, columna: columna)
                let cx = centro.x + m
                p.move(to: CGPoint(x: cx, y: centro.y + Tablero.aro / 2))
                p.addLine(to: CGPoint(x: cx, y: y - r))
                p.addArc(tangent1End: CGPoint(x: cx, y: y), tangent2End: CGPoint(x: cx - r, y: y), radius: r)
            }
        }
        p.move(to: CGPoint(x: x, y: Tablero.riel(0) + m + r))
        p.addLine(to: CGPoint(x: x, y: Tablero.centroBoton.y))
        return p
    }()

    /// Las cuentas que bajan por los cables conectados hacia el botón: se ve que el sonido corre.
    private func cuentas(_ conectados: [(fila: Int, columna: Int)], desde: CGFloat, hasta: CGFloat, en fecha: Date) -> some View {
        let periodo = Tablero.entreCuentas
        let avance = CGFloat(fecha.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)) * Tablero.velocidad
        // La fase del punteado corre hacia atrás: así las cuentas avanzan hacia donde va el cable.
        let fase = periodo - avance.truncatingRemainder(dividingBy: periodo)
        let estilo = StrokeStyle(lineWidth: 4.5, lineCap: .round, dash: [0.01, periodo], dashPhase: fase)
        return ZStack(alignment: .topLeading) {
            ForEach(conectados, id: \.fila) { lugar in
                Rama(fila: lugar.fila, columna: lugar.columna).stroke(Diseno.tinta, style: estilo)
            }
            Espina(desde: desde, hasta: hasta).stroke(Diseno.tinta, style: estilo)
        }
    }

    // El cable que se está tirando: cuelga del sonido de origen hasta el cursor.
    @ViewBuilder private var cableSuelto: some View {
        if let cable, let lugar = Tablero.lugar(de: cable.desde) {
            let desde = Tablero.centro(fila: lugar.fila, columna: lugar.columna)
            // Sobre un sonido de otra fila, la punta se pega a su aro: ahí va a quedar enchufado.
            let enchufe = destino.flatMap { Tablero.lugar(de: $0.id) }.map { Tablero.centro(fila: $0.fila, columna: $0.columna) }
            let hasta = enchufe ?? cable.punto
            ZStack(alignment: .topLeading) {
                Cable(desde: desde, hasta: hasta)
                    .stroke(Diseno.tinta, style: StrokeStyle(lineWidth: Tablero.trazo, lineCap: .round))
                if enchufe == nil {
                    Circle().fill(Diseno.tinta).frame(width: 9, height: 9).position(hasta)
                }
            }
            .frame(width: Diseno.ancho, height: Tablero.altoCableado)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    // 4. La franja de lectura: qué es el sonido que se mira, o la regla del tablero.
    private var lectura: some View {
        HStack(spacing: 8) {
            if let o = origen {
                Text(Mezcla.cable(de: o, a: bajoElCable))
            } else if let fila = volumenEnMano ?? volumenMirado, c.conectada(en: fila) != nil {
                Text(Mezcla.volumen(fila, c.volumen(de: fila)))
            } else if let calma = mirando.flatMap(Catalogo.calma) {
                Medidor(respaldo: calma.respaldo)
                Text(calma.linea)
            } else if let aviso = c.aviso {
                Icono(glifo: .alerta, tamano: 13)
                Text(aviso)
            } else if let calma = reciente.flatMap(Catalogo.calma), c.conectada(calma.id) {
                Medidor(respaldo: calma.respaldo)
                Text(calma.linea)
            } else {
                Text(c.lectura)
            }
            Spacer(minLength: 0)
        }
        .font(Diseno.letra(12.5)).lineLimit(1)
        .foregroundStyle(Diseno.gris)
        .padding(.leading, Tablero.rotulo).padding(.trailing, Diseno.margen)
        .frame(width: Diseno.ancho, height: Tablero.lectura)
    }

    // 5. Empezar o parar, con el tiempo. El botón es el final de los cables; mientras se respira, late con el aire.
    private var principal: some View {
        ConHora(fija: fija, cada: vivo ? 0.25 : nil) { ahora in
            FilaEmpezar(estado: c.sonando ? .sonando : (c.puedeEmpezar ? .listo : .vacio), tiempo: c.reloj(en: ahora)) {
                modelo.alternar()
            }
        }
        .background(alignment: .topLeading) {
            if c.respira { HaloRespiracion(modelo: modelo, fija: fija) }
        }
        .frame(width: Diseno.ancho, height: Tablero.altoBoton)
    }

    // 6. Cuánto rato y a qué volumen
    private var ajustes: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Rotulo(texto: "Minutos")
                HStack(spacing: 0) {
                    ForEach(Pausa.opciones, id: \.self) { m in
                        let si = c.minutos == m
                        Button { modelo.fijarMinutos(m) } label: {
                            Text(Pausa.rotulo(m))
                                .font(Diseno.letra(15, si ? .semibold : .regular)).monospacedDigit()
                                .foregroundStyle(si ? Diseno.tinta : Diseno.gris2)
                                .lineaCSS(15)
                                .frame(width: 32, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Pausa.descripcion(m))
                        .accessibilityAddTraits(si ? .isSelected : [])
                    }
                }
            }
            .padding(EdgeInsets(top: 11, leading: Diseno.margen, bottom: 12, trailing: 12))
            .frame(width: 198, alignment: .leading)
            Rectangle().fill(Diseno.linea).frame(width: 1).frame(maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 0) {
                Rotulo(texto: "Volumen")
                Deslizador(valor: c.volumen) { modelo.fijarVolumen($0) }
            }
            .padding(EdgeInsets(top: 11, leading: 16, bottom: 12, trailing: Diseno.margen))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
        .filete(.bottom, Diseno.linea)
    }

    /// Una versión más nueva publicada (`BuscadorVersiones`): una línea sobre el pie y "Descargar", que abre su página.
    /// Como en Seer.
    private func versionNueva(_ v: VersionPublicada) -> some View {
        HStack(spacing: 8) {
            Text(textoVersionNueva(v)).font(Diseno.letra(12.5, .medium)).lineaCSS(12.5).foregroundStyle(Diseno.tinta)
            Spacer(minLength: 8)
            Button { modelo.acciones.abrirPagina(v.pagina) } label: {
                Text(textoDescargarVersion).font(Diseno.letra(12.5, .semibold)).foregroundStyle(Diseno.tinta)
                    .padding(.horizontal, 10).frame(height: 24)
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Diseno.linea, lineWidth: 1))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(v.pagina.absoluteString)
            .accessibilityLabel("Descargar \(Marca.nombre) \(v.numero)")
        }
        .padding(EdgeInsets(top: 10, leading: Diseno.margen, bottom: 0, trailing: Diseno.margen))
    }

    // 7. Pie: la ciencia detrás de lo conectado, la ventanita de la Onda, y Salir
    private var pie: some View {
        HStack(spacing: 0) {
            Button {
                let conectada = ultima.flatMap(Catalogo.calma).flatMap { c.conectada($0.id) ? $0 : nil }
                modelo.acciones.abrirCiencia(conectada ?? c.conectadas.first)
            } label: {
                HStack(spacing: 6) {
                    Icono(glifo: .matraz, tamano: 14)
                    Text("La ciencia").lineaCSS(12.5)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button { modelo.fijarOnda(!c.onda) } label: {
                HStack(spacing: 6) {
                    Icono(glifo: .onda, tamano: 14)
                    Text(c.rotuloOnda).lineaCSS(12.5)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.leading, Diseno.margen)
            .help("La onda es una ventana chica que muestra lo que suena, con el panel cerrado.")
            Spacer(minLength: 8)
            Button { modelo.acciones.salir() } label: { Text("Salir").lineaCSS(12.5).contentShape(Rectangle()) }
                .buttonStyle(.plain)
        }
        .font(Diseno.letra(12.5))
        .foregroundStyle(Diseno.gris)
        .padding(EdgeInsets(top: 10, leading: Diseno.margen, bottom: 12, trailing: Diseno.margen))
    }
}

// MARK: Piezas

/// Un sonido del tablero: su aro y su nombre. Conectado, el aro se llena y el nombre va en tinta.
private struct Nodo: View {
    var calma: Calma
    var conectado: Bool
    /// Tiene la punta de un cable: es de donde sale o donde se va a soltar.
    var enchufado: Bool
    var encima: Bool

    var body: some View {
        HStack(spacing: 7) {
            Radio(elegido: conectado || enchufado)
            HStack(spacing: 4) {
                Text(calma.nombre)
                    .font(Diseno.letra(14, conectado ? .semibold : .regular))
                    .tracking(Diseno.espaciado(-0.01, 14)).lineaCSS(14)
                    .foregroundStyle(conectado || enchufado || encima ? Diseno.tinta : Diseno.gris)
                if calma.pideAudifonos {
                    Icono(glifo: .audifonos, tamano: 12).foregroundStyle(Diseno.gris2)
                }
            }
        }
        .fixedSize()
    }
}

/// El cable de un sonido conectado: baja del aro al riel de su fila, corre hacia la izquierda y dobla hacia abajo
/// para entrar en la espina.
private struct Rama: Shape {
    var fila: Int
    var columna: Int

    func path(in rect: CGRect) -> Path {
        let centro = Tablero.centro(fila: fila, columna: columna)
        let y = Tablero.riel(fila), x = Tablero.espina, r = Tablero.curva
        var p = Path()
        p.move(to: CGPoint(x: centro.x, y: centro.y + Tablero.aro / 2))
        p.addLine(to: CGPoint(x: centro.x, y: y - r))
        p.addArc(tangent1End: CGPoint(x: centro.x, y: y), tangent2End: CGPoint(x: centro.x - r, y: y), radius: r)
        p.addLine(to: CGPoint(x: x + r, y: y))
        p.addArc(tangent1End: CGPoint(x: x, y: y), tangent2End: CGPoint(x: x, y: y + r), radius: r)
        return p
    }
}

/// El tramo de la espina por donde ya baja sonido: de `desde` hasta el botón.
private struct Espina: Shape {
    var desde: CGFloat
    var hasta: CGFloat

    var animatableData: CGFloat {
        get { desde }
        set { desde = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: Tablero.espina, y: min(desde, hasta)))
        p.addLine(to: CGPoint(x: Tablero.espina, y: hasta))
        return p
    }
}

/// Un cable suelto. De lado a lado cuelga, con más panza mientras más largo. De arriba abajo se comba hacia la
/// izquierda: así pasa entre los nombres de las filas y los aros, sin cruzar los sonidos que hay en el camino.
private struct Cable: Shape {
    var desde: CGPoint
    var hasta: CGPoint

    func path(in rect: CGRect) -> Path {
        let dx = hasta.x - desde.x, dy = hasta.y - desde.y
        let largo = hypot(dx, dy)
        let vertical = largo > 0 ? abs(dy) / (abs(dx) + abs(dy)) : 0
        let caida = min(46, 10 + largo * 0.22) * (1 - vertical)
        let comba = -20 * vertical
        var p = Path()
        p.move(to: desde)
        p.addCurve(to: hasta,
                   control1: CGPoint(x: desde.x + comba, y: desde.y + caida + dy / 3 * vertical),
                   control2: CGPoint(x: hasta.x + comba, y: hasta.y + caida - dy / 3 * vertical))
        return p
    }
}

/// El botón redondo de la fila principal: un triángulo de play sobre rojo; sonando, un cuadrado de parar sobre tinta.
/// Sin nada conectado queda gris.
struct BotonPlay: View {
    enum Estado { case vacio, listo, sonando }
    var estado: Estado
    var lado: CGFloat = Tablero.boton

    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 28
            ctx.scaleBy(x: k, y: k)
            let fondo: Color = estado == .sonando ? Diseno.tinta : (estado == .listo ? Diseno.rojo : Diseno.apagado)
            ctx.fill(Path(ellipseIn: CGRect(x: 0, y: 0, width: 28, height: 28)), with: .color(fondo))
            if estado == .sonando {
                ctx.fill(Path(roundedRect: CGRect(x: 9, y: 9, width: 10, height: 10), cornerRadius: 1.8), with: .color(.white))
            } else {
                // El triángulo va un punto a la derecha del centro: así se ve centrado.
                var t = Path()
                t.move(to: CGPoint(x: 11.3, y: 8.6))
                t.addLine(to: CGPoint(x: 20.3, y: 14))
                t.addLine(to: CGPoint(x: 11.3, y: 19.4))
                t.closeSubpath()
                ctx.fill(t, with: .color(.white))
                ctx.stroke(t, with: .color(.white), style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
            }
        }
        .frame(width: lado, height: lado)
        .accessibilityHidden(true)
    }
}

/// La fila Empezar / Parar: la acción principal y el único rojo del panel.
private struct FilaEmpezar: View {
    var estado: BotonPlay.Estado
    var tiempo: String
    var accion: () -> Void

    var body: some View {
        let parar = estado == .sonando
        Button(action: accion) {
            HStack(spacing: 14) {
                BotonPlay(estado: estado)
                Text(parar ? "Parar" : "Empezar")
                    .font(Diseno.letra(24, .bold))
                    .tracking(Diseno.espaciado(-0.02, 24))
                    .altoDeLinea(28)
                    .foregroundStyle(estado == .vacio ? Diseno.gris2 : Diseno.tinta)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(tiempo).font(Diseno.letra(13)).monospacedDigit().lineaCSS(13).foregroundStyle(Diseno.gris)
                    .accessibilityLabel(parar ? "Quedan \(tiempo)" : "Duración \(tiempo)")
            }
            .padding(.vertical, Tablero.aireBoton)
            .padding(.horizontal, Diseno.margen)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(estado == .vacio ? "Conecta un sonido para empezar." : "")
    }
}

/// La guía de la respiración: un halo alrededor del botón que crece al inhalar y se recoge al exhalar.
private struct HaloRespiracion: View {
    let modelo: ModeloApp
    var fija: Date?

    var body: some View {
        if let fija {
            halo(en: fija)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !modelo.panelAbierto)) { halo(en: $0.date) }
        }
    }

    private func halo(en fecha: Date) -> some View {
        let lleno = CGFloat(max(0, min(1, modelo.conductor.respiracion(en: fecha)?.lleno ?? 0)))
        let lado = Tablero.boton + 4 + 16 * lleno
        return Circle().fill(Diseno.tinta.opacity(0.14))
            .frame(width: lado, height: lado)
            .position(x: Tablero.espina, y: Tablero.aireBoton + Tablero.boton / 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
