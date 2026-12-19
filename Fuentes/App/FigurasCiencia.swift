import SwiftUI

// Las figuras de "La ciencia": cada sonido dibujado con lo mismo que suena (ver `Figuras`, en el núcleo).
// Todo va en tinta y grises sobre una placa gris muy clara; nada es decorativo.

private struct ClaveMomentoFijo: EnvironmentKey {
    static let defaultValue: Date? = nil
}

extension EnvironmentValues {
    /// Un instante fijo para las figuras que se mueven. Lo ponen las muestras, que tienen que salir iguales cada vez.
    var momentoFijo: Date? {
        get { self[ClaveMomentoFijo.self] }
        set { self[ClaveMomentoFijo.self] = newValue }
    }
}

private struct ClaveFigurasEnPausa: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Verdadero cuando la ventana no se ve (cerrada o en el Dock): las figuras que se mueven se quedan quietas y no gastan nada.
    var figurasEnPausa: Bool {
        get { self[ClaveFigurasEnPausa.self] }
        set { self[ClaveFigurasEnPausa.self] = newValue }
    }
}

/// La placa de una figura: arriba, qué se ve y un dato; debajo, el dibujo.
struct Lamina<Contenido: View>: View {
    var titulo: String
    var dato: String? = nil
    @ViewBuilder var contenido: Contenido

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(titulo)
                    .font(Diseno.letra(13)).foregroundStyle(Diseno.tinta)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let dato {
                    Text(dato).font(Diseno.letra(12.5, .semibold)).foregroundStyle(Diseno.tinta).lineLimit(1).layoutPriority(1)
                }
            }
            contenido
        }
        .padding(EdgeInsets(top: 13, leading: 16, bottom: 14, trailing: 16))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Diseno.suave))
    }
}

/// Texto chico de un eje o de una nota dentro de una figura.
private func nota(_ texto: String, _ tamano: CGFloat = 10.5, _ color: Color = Diseno.gris2) -> Text {
    Text(texto).font(Diseno.letra(tamano)).foregroundStyle(color)
}

/// Dibuja la onda de Soothe dentro de una figura, centrada en `centro`, a `k` puntos por cada unidad de la caja
/// de la marca. Es el mismo dibujo de la ventana chica (`icono` falso) o del ícono de la barra (verdadero).
private func dibujarOnda(_ senal: SenalOnda, en ctx: GraphicsContext, centro: CGPoint, escala k: CGFloat, icono: Bool,
                         trazo: Color, punto: Color, grosor: CGFloat? = nil) {
    let caja = DibujoMarca.cajaBarra
    let figura = DibujoOnda.figura(senal, icono: icono)
    var lugar = CGAffineTransform(translationX: centro.x - caja.width * k / 2, y: centro.y - caja.height * k / 2)
    lugar = lugar.scaledBy(x: k, y: k)
    ctx.stroke(Path(figura.trazo).applying(lugar), with: .color(trazo),
               style: StrokeStyle(lineWidth: grosor ?? DibujoOnda.grosor(escala: k, icono: icono), lineCap: .round, lineJoin: .round))
    let c = figura.punto.centro.applying(lugar)
    for aro in figura.aros {
        let r = aro.radio * k
        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)),
                   with: .color(punto.opacity(Double(aro.opacidad))), lineWidth: max(1, 0.2 * k))
    }
    let r = figura.punto.radio * k
    ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(punto))
}

/// La figura de una calma: qué es el sonido.
struct FiguraCalma: View {
    var calma: Calma

    var body: some View {
        figura
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Figura. " + calma.queEs)
    }

    @ViewBuilder private var figura: some View {
        switch calma.fuente {
        case .respiracion(let guia):
            FiguraRespiracion(titulo: calma.linea, guia: guia)
        case .ruido(let color):
            FiguraRuido(titulo: calma.linea, color: color)
        case .binaural(let izquierda, let derecha):
            FiguraBinaural(titulo: calma.linea, izquierda: izquierda, derecha: derecha)
        case .monoaural(let pulso, let desde, let hasta, let tramo):
            FiguraMonoaural(titulo: calma.linea, pulso: pulso, desde: desde, hasta: hasta, tramo: tramo)
        case .grabacion(let archivo):
            FiguraGrabacion(titulo: calma.linea, archivo: archivo)
        case .toques(let archivo, let minimo, let maximo):
            FiguraToques(titulo: calma.linea, archivo: archivo, minimo: minimo, maximo: maximo)
        }
    }
}

// MARK: Respirar

/// Una respiración entera: qué tan llenos van los pulmones y cuánto dura cada parte, con una marca en cada nota
/// de la guía. Un punto la recorre a su ritmo real. Debajo, la onda de Soothe en cada momento de esa respiración:
/// la que corresponde al punto va en tinta, con su punto rojo.
struct FiguraRespiracion: View {
    var titulo: String
    var guia: Guia
    private var patron: PatronRespiracion { guia.patron }
    @Environment(\.momentoFijo) private var fijo
    @Environment(\.figurasEnPausa) private var enPausa
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    private var dato: String {
        let porMinuto = patron.porMinuto
        return porMinuto == porMinuto.rounded() ? "\(Int(porMinuto)) por minuto" : "una cada \(Figuras.numero(patron.ciclo)) s"
    }

    var body: some View {
        Lamina(titulo: titulo, dato: dato) {
            VStack(alignment: .leading, spacing: 9) {
                if let fijo {
                    dibujo(en: fijo)
                } else if sinMovimiento {
                    dibujo(en: nil)
                } else {
                    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: enPausa)) { linea in dibujo(en: linea.date) }
                }
                nota(Catalogo.ondaRespirar, 11, Diseno.gris).fixedSize(horizontal: false, vertical: true).padding(.leading, 8)
            }
        }
    }

    /// El alto de la curva con sus rótulos, y el de la tira de la onda que va debajo.
    private static let altoCurva: CGFloat = 106
    private static let altoTira: CGFloat = 40

    private func dibujo(en fecha: Date?) -> some View {
        Canvas { ctx, size in
            let ciclo = patron.ciclo
            guard ciclo > 0 else { return }
            let borde: CGFloat = 8, techo: CGFloat = 10, alto: CGFloat = 54
            let base = techo + alto
            let ancho = size.width - 2 * borde
            func x(_ segundos: Double) -> CGFloat { borde + ancho * CGFloat(segundos / ciclo) }
            func y(_ lleno: Double) -> CGFloat { base - CGFloat(lleno) * alto }
            // En qué segundo del ciclo va el punto que recorre la curva.
            let ahora: Double? = fecha.map { fecha in
                let t = fecha.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: ciclo)
                return t < 0 ? t + ciclo : t
            }

            let curva = Figuras.respiracion(patron, segundos: ciclo, puntos: 181)
            var linea = Path()
            for (i, lleno) in curva.enumerated() {
                let p = CGPoint(x: x(ciclo * Double(i) / Double(curva.count - 1)), y: y(lleno))
                if i == 0 { linea.move(to: p) } else { linea.addLine(to: p) }
            }
            var relleno = linea
            relleno.addLine(to: CGPoint(x: x(ciclo), y: base))
            relleno.addLine(to: CGPoint(x: x(0), y: base))
            relleno.closeSubpath()
            ctx.fill(relleno, with: .color(Diseno.tinta.opacity(0.07)))

            let tramos = Figuras.tramos(patron)
            for tramo in tramos.dropFirst() {
                let cx = x(tramo.desde).rounded() + 0.5
                var raya = Path()
                raya.move(to: CGPoint(x: cx, y: techo))
                raya.addLine(to: CGPoint(x: cx, y: base + 7))
                ctx.stroke(raya, with: .color(Diseno.apagado), lineWidth: 1)
            }
            var suelo = Path()
            suelo.move(to: CGPoint(x: x(0), y: base + 0.5))
            suelo.addLine(to: CGPoint(x: x(ciclo), y: base + 0.5))
            ctx.stroke(suelo, with: .color(Diseno.apagado), lineWidth: 1)
            ctx.stroke(linea, with: .color(Diseno.tinta), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

            // Una cuenta por cada nota de la guía, donde cae sobre la curva: son los segundos que se pueden contar.
            for nota in Figuras.notas(guia) {
                let c = CGPoint(x: x(nota.segundo), y: y(nota.lleno))
                let cuenta = Path(ellipseIn: CGRect(x: c.x - 3.25, y: c.y - 3.25, width: 6.5, height: 6.5))
                ctx.fill(cuenta, with: .color(.white))
                ctx.stroke(cuenta, with: .color(Diseno.tinta), lineWidth: 1.5)
            }

            for tramo in tramos {
                let centro = x(tramo.desde + tramo.segundos / 2)
                ctx.draw(nota(tramo.rotulo, 11.5, Diseno.gris), at: CGPoint(x: centro, y: base + 18))
                ctx.draw(Text("\(Figuras.numero(tramo.segundos)) s").font(Diseno.letra(11.5, .semibold)).foregroundStyle(Diseno.tinta),
                         at: CGPoint(x: centro, y: base + 33))
            }

            if let t = ahora {
                let c = CGPoint(x: x(t), y: y(patron.estado(en: t).lleno))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 7.5, y: c.y - 7.5, width: 15, height: 15)), with: .color(Diseno.suave))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 5, y: c.y - 5, width: 10, height: 10)), with: .color(Diseno.tinta))
            }

            // La onda de Soothe en cada momento de esta respiración, bajo el lugar de la curva que le corresponde.
            // La del momento que marca el punto va en tinta y con su punto rojo; las demás, en gris. Sin punto que
            // recorra la curva (movimiento reducido), van todas en tinta.
            let tira = Figuras.tiraOnda(patron, cuadros: Figuras.cuadrosOnda(patron, ancho: Double(ancho)))
            guard !tira.isEmpty else { return }
            let paso = ancho / CGFloat(tira.count)
            let k = max(0.8, min(1.6, (paso - 9) / DibujoMarca.cajaBarra.width))
            let elDeAhora = ahora.map { min(tira.count - 1, Int($0 / ciclo * Double(tira.count))) }
            for (i, cuadro) in tira.enumerated() {
                let centro = CGPoint(x: borde + paso * (CGFloat(i) + 0.5), y: Self.altoCurva + Self.altoTira / 2 + 2)
                let vivo = elDeAhora == i
                let trazo = vivo || elDeAhora == nil ? Diseno.tinta : Diseno.gris2
                // Más fina que en la barra de menús: aquí lo que importa es cuánto se levanta.
                dibujarOnda(cuadro.senal, en: ctx, centro: centro, escala: k, icono: true,
                            trazo: trazo, punto: vivo ? Diseno.rojo : trazo, grosor: 1.5)
            }
        }
        .frame(height: Self.altoCurva + Self.altoTira)
    }
}

// MARK: La onda

/// Los movimientos de la onda de Soothe, uno por uno: qué pasa y qué hace el dibujo. Cada dibujo es la onda de la
/// ventana chica en un momento de Marea (`Figuras.movimientosOnda`).
struct FiguraOnda: View {
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(Array(Catalogo.movimientosOnda.enumerated()), id: \.offset) { i, movimiento in
                VStack(spacing: 7) {
                    Canvas { ctx, size in
                        guard i < Figuras.movimientosOnda.count else { return }
                        let caja = DibujoMarca.cajaBarra
                        let k = min(size.width / caja.width, size.height / caja.height) * 0.92
                        dibujarOnda(Figuras.movimientosOnda[i], en: ctx, centro: CGPoint(x: size.width / 2, y: size.height / 2),
                                    escala: k, icono: false, trazo: Diseno.tinta, punto: Diseno.rojo)
                    }
                    .frame(height: 70)
                    VStack(spacing: 2) {
                        Text(movimiento.pasa).font(Diseno.letra(12, .semibold)).foregroundStyle(Diseno.tinta)
                        nota(movimiento.hace, 11.5, Diseno.gris)
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(movimiento.pasa + ": " + movimiento.hace)
            }
        }
    }
}

// MARK: La maceta

/// La maceta en cinco momentos, de la semilla a la flor. Es el mismo dibujo del panel, la ventanita y la repisa.
struct FiguraMaceta: View {
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(Array(Catalogo.etapasMaceta.enumerated()), id: \.offset) { _, etapa in
                VStack(spacing: 7) {
                    Canvas { ctx, size in
                        let e = Maceta.estado(pausas: etapa.pausas)
                        let caja = DibujoMaceta.caja
                        let k = min((size.width - 4) / caja.width, (size.height - 5) / caja.height)
                        ctx.withCGContext { cg in
                            // El suelo, como la línea de la cabecera del panel.
                            cg.setFillColor(DibujoMarca.tinta)
                            cg.fill(CGRect(x: 0, y: size.height - 1, width: size.width, height: 1))
                            DibujoMaceta.dibujar(en: cg, base: CGPoint(x: size.width / 2, y: size.height - 1), escala: k,
                                                 hojas: e.hojas, flor: e.flor, indice: 0, sube: -1)
                        }
                    }
                    .frame(height: 74)
                    .padding(.top, 4)
                    VStack(spacing: 2) {
                        Text(etapa.rotulo).font(Diseno.letra(12, .semibold)).foregroundStyle(Diseno.tinta)
                        nota(etapa.hace, 11.5, Diseno.gris)
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(etapa.rotulo + ": " + etapa.hace)
            }
        }
    }
}

// MARK: Ruido

/// Los tres ruidos lado a lado: cuánta energía lleva cada octava, de graves a agudos. El de la ficha va en tinta.
struct FiguraRuido: View {
    var titulo: String
    var color: ColorRuido

    var body: some View {
        Lamina(titulo: titulo) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 22) {
                    ForEach(ColorRuido.allCases, id: \.self) { otro in
                        EspectroRuido(color: otro, actual: otro == color)
                    }
                }
                nota("Cada barra es una octava, de \(Int(Figuras.octavas.first ?? 0)) a \(Int(Figuras.octavas.last ?? 0)) hercios: cuánta energía lleva. Una octava aguda abarca más frecuencias que una grave.")
            }
        }
    }
}

private struct EspectroRuido: View {
    var color: ColorRuido
    var actual: Bool

    private var lectura: String {
        let pendiente = Figuras.pendiente(Figuras.bandas(color)).rounded()
        if pendiente == 0 { return "Pareja en cada octava" }
        return pendiente < 0 ? "Baja \(Int(-pendiente)) dB por octava" : "Sube \(Int(pendiente)) dB por octava"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BarrasEspectro(bandas: Figuras.bandas(color), color: actual ? Diseno.tinta : Diseno.apagado)
                .frame(height: 54)
            HStack {
                nota("graves", 10)
                Spacer(minLength: 0)
                nota("agudos", 10)
            }
            .padding(.top, 4)
            Text(Catalogo.calma(color.rawValue)?.nombre ?? color.rawValue.capitalized)
                .font(Diseno.letra(12.5, .semibold)).foregroundStyle(actual ? Diseno.tinta : Diseno.gris)
                .padding(.top, 7)
            Text(lectura)
                .font(Diseno.letra(11.5)).foregroundStyle(actual ? Diseno.gris : Diseno.gris2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Barras de energía por octava. Lo que se dibuja son los decibeles medidos, de −18 a +18 frente a la octava de 1000 Hz.
struct BarrasEspectro: View {
    var bandas: [Double]
    var color: Color
    var hueco: CGFloat = 5

    var body: some View {
        Canvas { ctx, size in
            let n = bandas.count
            guard n > 0 else { return }
            let ancho = (size.width - hueco * CGFloat(n - 1)) / CGFloat(n)
            let minimo = min(4, size.height * 0.12)
            for (i, decibeles) in bandas.enumerated() {
                let u = CGFloat(max(0, min(1, (decibeles + 18) / 36)))
                let h = minimo + u * (size.height - minimo)
                let r = CGRect(x: CGFloat(i) * (ancho + hueco), y: size.height - h, width: ancho, height: h)
                ctx.fill(Path(roundedRect: r, cornerRadius: min(1.5, ancho / 3)), with: .color(color))
            }
        }
    }
}

// MARK: Tonos

/// Lo que se dibuja de un tono en una fila: la onda y, opcionalmente, su envolvente.
private enum TrazoTono {
    case onda([Double])
    case cuentas([Double])
}

private struct FilaTono {
    var rotulo: String
    var valor: String
    var trazo: TrazoTono
}

/// Filas de ondas que comparten el mismo tramo de tiempo, con rayas donde los tonos coinciden.
private struct OndasTonos: View {
    var filas: [FilaTono]
    /// Momentos (de 0 a 1 de la ventana) en que los dos tonos van juntos: ahí cae cada latido.
    var coincidencias: [Double]
    var pie: String

    private static let altoFila: CGFloat = 50
    private static let amplitud: CGFloat = 11

    var body: some View {
        Canvas { ctx, size in
            let alto = Self.altoFila, a = Self.amplitud
            func centro(_ fila: Int) -> CGFloat { CGFloat(fila) * alto + 31 }

            // Una raya por fila y no una sola de arriba abajo: así no cruza los rótulos.
            for u in coincidencias where u >= 0 && u <= 1 {
                let cx = min(size.width - 0.5, (size.width * CGFloat(u)).rounded() + 0.5)
                var raya = Path()
                for f in filas.indices {
                    raya.move(to: CGPoint(x: cx, y: centro(f) - a - 4))
                    raya.addLine(to: CGPoint(x: cx, y: centro(f) + a + 4))
                }
                ctx.stroke(raya, with: .color(Diseno.apagado), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            }

            for (f, fila) in filas.enumerated() {
                let rotulo = ctx.resolve(nota(fila.rotulo, 11.5, Diseno.gris))
                let ancho = rotulo.measure(in: size).width
                ctx.draw(rotulo, at: CGPoint(x: 0, y: CGFloat(f) * alto + 8), anchor: .leading)
                ctx.draw(Text(fila.valor).font(Diseno.letra(11.5, .semibold)).foregroundStyle(Diseno.tinta),
                         at: CGPoint(x: ancho + 7, y: CGFloat(f) * alto + 8), anchor: .leading)
                let y0 = centro(f)
                switch fila.trazo {
                case .onda(let puntos):
                    guard puntos.count > 1 else { continue }
                    var onda = Path()
                    for (i, v) in puntos.enumerated() {
                        let p = CGPoint(x: size.width * CGFloat(i) / CGFloat(puntos.count - 1), y: y0 - CGFloat(v) * a)
                        if i == 0 { onda.move(to: p) } else { onda.addLine(to: p) }
                    }
                    ctx.stroke(onda, with: .color(Diseno.tinta), style: StrokeStyle(lineWidth: 1, lineJoin: .round))
                case .cuentas(let envolvente):
                    guard envolvente.count > 1 else { continue }
                    var forma = Path()
                    for (i, v) in envolvente.enumerated() {
                        let p = CGPoint(x: size.width * CGFloat(i) / CGFloat(envolvente.count - 1), y: y0 - CGFloat(v) * a)
                        if i == 0 { forma.move(to: p) } else { forma.addLine(to: p) }
                    }
                    for (i, v) in envolvente.enumerated().reversed() {
                        forma.addLine(to: CGPoint(x: size.width * CGFloat(i) / CGFloat(envolvente.count - 1), y: y0 + CGFloat(v) * a))
                    }
                    forma.closeSubpath()
                    ctx.fill(forma, with: .color(Diseno.tinta))
                }
            }

            let abajo = CGFloat(filas.count) * alto + 6
            ctx.draw(nota("0"), at: CGPoint(x: 0, y: abajo), anchor: .leading)
            ctx.draw(nota(pie), at: CGPoint(x: size.width, y: abajo), anchor: .trailing)
        }
        .frame(height: CGFloat(filas.count) * Self.altoFila + 14)
    }
}

/// Un pulso binaural: un tono por oído y, abajo, el latido que arma el cerebro.
struct FiguraBinaural: View {
    var titulo: String
    var izquierda: Double, derecha: Double

    var body: some View {
        let ventana = Figuras.ventanaTonos
        let diferencia = abs(derecha - izquierda)
        Lamina(titulo: titulo) {
            OndasTonos(filas: [
                FilaTono(rotulo: "Oído izquierdo", valor: "\(Figuras.numero(izquierda)) Hz",
                         trazo: .onda(Figuras.tono(izquierda, segundos: ventana, puntos: 1500))),
                FilaTono(rotulo: "Oído derecho", valor: "\(Figuras.numero(derecha)) Hz",
                         trazo: .onda(Figuras.tono(derecha, segundos: ventana, puntos: 1500))),
                FilaTono(rotulo: "Lo que percibes", valor: "un latido de \(Figuras.numero(diferencia)) por segundo, que no está en el aire",
                         trazo: .cuentas(Figuras.latido(diferencia: diferencia, segundos: ventana, puntos: 400))),
            ], coincidencias: coincidencias(diferencia, ventana), pie: "un tercio de segundo")
        }
    }
}

/// Un pulso monoaural: los dos tonos ya vienen sumados, y el latido existe en el aire.
struct FiguraMonoaural: View {
    var titulo: String
    var pulso: Double, desde: Double, hasta: Double, tramo: Double

    var body: some View {
        let ventana = Figuras.ventanaTonos
        let grave = desde - pulso / 2, agudo = desde + pulso / 2
        Lamina(titulo: titulo) {
            VStack(alignment: .leading, spacing: 8) {
                OndasTonos(filas: [
                    FilaTono(rotulo: "Los dos tonos, sumados", valor: "\(Figuras.numero(grave)) Hz + \(Figuras.numero(agudo)) Hz",
                             trazo: .onda(Figuras.suma(grave, agudo, segundos: ventana, puntos: 1500))),
                    FilaTono(rotulo: "El latido", valor: "\(Figuras.numero(pulso)) por segundo, en el aire: se oye sin audífonos",
                             trazo: .cuentas(Figuras.latido(diferencia: pulso, segundos: ventana, puntos: 400))),
                ], coincidencias: coincidencias(pulso, ventana), pie: "un tercio de segundo")
                nota("El tono sube de \(Figuras.numero(desde)) a \(Figuras.numero(hasta)) Hz en \(tramo == 60 ? "un minuto" : "\(Figuras.numero(tramo)) s") y vuelve a bajar.")
            }
        }
    }
}

/// Los momentos de la ventana (de 0 a 1) en que dos tonos separados por `diferencia` hercios van juntos.
private func coincidencias(_ diferencia: Double, _ ventana: Double) -> [Double] {
    guard diferencia > 0, ventana > 0 else { return [] }
    return (0...Int(diferencia * ventana + 1e-9)).map { Double($0) / diferencia / ventana }
}

// MARK: Grabaciones

/// Barras espejadas alrededor del centro: la forma de una grabación.
struct Silueta: View {
    var valores: [Double]
    var color: Color = Diseno.tinta

    var body: some View {
        Canvas { ctx, size in
            let n = valores.count
            guard n > 0 else { return }
            let paso = size.width / CGFloat(n)
            let ancho = max(1, min(3, paso * 0.62))
            for (i, v) in valores.enumerated() {
                let h = max(1, CGFloat(max(0, min(1, v))) * size.height)
                let r = CGRect(x: CGFloat(i) * paso + (paso - ancho) / 2, y: (size.height - h) / 2, width: ancho, height: h)
                ctx.fill(Path(roundedRect: r, cornerRadius: ancho / 2), with: .color(color))
            }
        }
    }
}

/// Una grabación: la forma de sus primeros segundos, tal como es.
struct FiguraGrabacion: View {
    var titulo: String
    var archivo: String

    var body: some View {
        Lamina(titulo: titulo) {
            VStack(spacing: 5) {
                Silueta(valores: Figuras.silueta(archivo)).frame(height: 58)
                HStack {
                    nota("0")
                    Spacer(minLength: 0)
                    nota("Los primeros \(Int(Figuras.segundosSilueta)) segundos de la grabación")
                    Spacer(minLength: 0)
                    nota("\(Int(Figuras.segundosSilueta)) s")
                }
            }
        }
    }
}

/// El cuenco: un minuto con sus toques, que se apagan solos.
struct FiguraToques: View {
    var titulo: String
    var archivo: String
    var minimo: Double, maximo: Double

    var body: some View {
        let figura = Figuras.toques(archivo, cadaMinimo: minimo, cadaMaximo: maximo)
        Lamina(titulo: titulo, dato: "un toque cada \(Figuras.numero(minimo)) a \(Figuras.numero(maximo)) s") {
            VStack(spacing: 5) {
                Canvas { ctx, size in
                    for momento in figura.momentos {
                        let cx = size.width * CGFloat(momento / 60)
                        ctx.fill(Path(ellipseIn: CGRect(x: cx - 2.5, y: 0.5, width: 5, height: 5)), with: .color(Diseno.tinta))
                    }
                }
                .frame(height: 6)
                Silueta(valores: figura.silueta).frame(height: 58)
                HStack {
                    nota("0")
                    Spacer(minLength: 0)
                    nota("Un minuto. Cada punto es un toque.")
                    Spacer(minLength: 0)
                    nota("60 s")
                }
            }
        }
    }
}

// MARK: Miniaturas

/// La figura de una calma en chico, para reconocerla de un vistazo en una lista.
struct MiniFigura: View {
    var calma: Calma
    var color: Color = Diseno.tinta
    var ancho: CGFloat = 50
    var alto: CGFloat = 22

    var body: some View {
        mini.frame(width: ancho, height: alto).accessibilityHidden(true)
    }

    @ViewBuilder private var mini: some View {
        switch calma.fuente {
        case .respiracion(let guia):
            Canvas { ctx, size in
                let curva = Figuras.respiracion(guia.patron, segundos: guia.patron.ciclo, puntos: 60)
                guard curva.count > 1 else { return }
                var linea = Path()
                for (i, lleno) in curva.enumerated() {
                    let p = CGPoint(x: 1 + (size.width - 2) * CGFloat(i) / CGFloat(curva.count - 1),
                                    y: size.height - 2 - CGFloat(lleno) * (size.height - 4))
                    if i == 0 { linea.move(to: p) } else { linea.addLine(to: p) }
                }
                ctx.stroke(linea, with: .color(color), style: StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round))
            }
        case .ruido(let ruido):
            BarrasEspectro(bandas: Figuras.bandas(ruido), color: color, hueco: 3)
        case .binaural(let izquierda, let derecha):
            Cuentas(envolvente: Figuras.latido(diferencia: abs(derecha - izquierda), segundos: Figuras.ventanaTonos, puntos: 120),
                    color: color, llenas: false)
        case .monoaural(let pulso, _, _, _):
            Cuentas(envolvente: Figuras.latido(diferencia: pulso, segundos: Figuras.ventanaTonos, puntos: 120), color: color, llenas: true)
        case .grabacion(let archivo):
            Silueta(valores: Figuras.resumir(Figuras.silueta(archivo), a: 25), color: color)
        case .toques(let archivo, _, _):
            // El golpe entero dura menos que la ventana de las siluetas: se muestra hasta donde se apaga.
            let golpe = Figuras.silueta(archivo)
            let hasta = (golpe.lastIndex { $0 > 0 } ?? golpe.count - 1) + 1
            Silueta(valores: Figuras.resumir(Array(golpe.prefix(hasta)), a: 25), color: color)
        }
    }
}

/// El latido como una hilera de cuentas: llenas si existe en el aire, solo el contorno si lo arma el cerebro.
private struct Cuentas: View {
    var envolvente: [Double]
    var color: Color
    var llenas: Bool

    var body: some View {
        Canvas { ctx, size in
            guard envolvente.count > 1 else { return }
            let a = size.height / 2 - 1.5, y0 = size.height / 2
            var forma = Path()
            for (i, v) in envolvente.enumerated() {
                let p = CGPoint(x: 1 + (size.width - 2) * CGFloat(i) / CGFloat(envolvente.count - 1), y: y0 - CGFloat(v) * a)
                if i == 0 { forma.move(to: p) } else { forma.addLine(to: p) }
            }
            for (i, v) in envolvente.enumerated().reversed() {
                forma.addLine(to: CGPoint(x: 1 + (size.width - 2) * CGFloat(i) / CGFloat(envolvente.count - 1), y: y0 + CGFloat(v) * a))
            }
            forma.closeSubpath()
            if llenas {
                ctx.fill(forma, with: .color(color))
            } else {
                ctx.stroke(forma, with: .color(color), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
            }
        }
    }
}

// MARK: La guía

/// Una regla con un tramo marcado: de dónde a dónde usaron los estudios.
struct Regla: View {
    struct Sena: Identifiable {
        var valor: Double
        var texto: String
        var id: Double { valor }
    }

    var rango: ClosedRange<Double>
    var tramo: ClosedRange<Double>
    /// Un tramo más angosto dentro del primero, con su nombre.
    var interior: (ClosedRange<Double>, String)? = nil
    var senas: [Sena] = []
    var unidad: String

    var body: some View {
        Canvas { ctx, size in
            let borde: CGFloat = 10
            let ancho = size.width - 2 * borde
            let largo = rango.upperBound - rango.lowerBound
            guard largo > 0 else { return }
            func x(_ v: Double) -> CGFloat { borde + ancho * CGFloat((v - rango.lowerBound) / largo) }
            let eje: CGFloat = 30

            var linea = Path()
            linea.move(to: CGPoint(x: x(rango.lowerBound), y: eje))
            linea.addLine(to: CGPoint(x: x(rango.upperBound), y: eje))
            ctx.stroke(linea, with: .color(Diseno.apagado), style: StrokeStyle(lineWidth: 2, lineCap: .round))

            var marcado = Path()
            marcado.move(to: CGPoint(x: x(tramo.lowerBound), y: eje))
            marcado.addLine(to: CGPoint(x: x(tramo.upperBound), y: eje))
            ctx.stroke(marcado, with: .color(Diseno.tinta), style: StrokeStyle(lineWidth: 8, lineCap: .round))

            for extremo in [tramo.lowerBound, tramo.upperBound] {
                ctx.draw(Text(Figuras.numero(extremo)).font(Diseno.letra(12.5, .semibold)).foregroundStyle(Diseno.tinta),
                         at: CGPoint(x: x(extremo), y: eje + 17))
            }
            if let (dentro, nombre) = interior {
                var corchete = Path()
                corchete.move(to: CGPoint(x: x(dentro.lowerBound), y: eje - 9))
                corchete.addLine(to: CGPoint(x: x(dentro.lowerBound), y: eje - 13))
                corchete.addLine(to: CGPoint(x: x(dentro.upperBound), y: eje - 13))
                corchete.addLine(to: CGPoint(x: x(dentro.upperBound), y: eje - 9))
                ctx.stroke(corchete, with: .color(Diseno.gris), style: StrokeStyle(lineWidth: 1, lineJoin: .round))
                ctx.draw(nota(nombre, 10.5, Diseno.gris), at: CGPoint(x: x((dentro.lowerBound + dentro.upperBound) / 2), y: eje - 21))
            }
            for sena in senas {
                let cx = x(sena.valor)
                ctx.fill(Path(ellipseIn: CGRect(x: cx - 3, y: eje - 3, width: 6, height: 6)), with: .color(Diseno.suave))
                ctx.stroke(Path(ellipseIn: CGRect(x: cx - 3, y: eje - 3, width: 6, height: 6)), with: .color(Diseno.tinta), lineWidth: 1.5)
                ctx.draw(nota(sena.texto, 10.5, Diseno.gris), at: CGPoint(x: cx, y: eje - 21))
            }
            ctx.draw(nota("\(Figuras.numero(rango.lowerBound))"), at: CGPoint(x: x(rango.lowerBound), y: eje + 17))
            ctx.draw(nota("\(Figuras.numero(rango.upperBound)) \(unidad)"), at: CGPoint(x: x(rango.upperBound), y: eje + 17), anchor: .trailing)
        }
        .frame(height: 56)
    }
}

/// Una pausa de Soothe de principio a fin: el sonido entra suave, sale suave, suena el cuenco y queda el silencio.
/// Es un esquema: los tiempos no van a escala.
struct FiguraPausa: View {
    var body: some View {
        Canvas { ctx, size in
            let medio: CGFloat = 26, alto: CGFloat = 16
            let finSonido = size.width * 0.56, toque = size.width * 0.64, finGolpe = size.width * 0.80
            // El sonido: sube, se queda y baja.
            var forma = Path()
            let pasos = 80
            func nivel(_ u: CGFloat) -> CGFloat {
                let entrada = min(1, u / 0.10), salida = min(1, (1 - u) / 0.18)
                let n = min(entrada, salida)
                return 0.5 - 0.5 * cos(.pi * max(0, n))
            }
            for i in 0...pasos {
                let u = CGFloat(i) / CGFloat(pasos)
                let p = CGPoint(x: finSonido * u, y: medio - nivel(u) * alto)
                if i == 0 { forma.move(to: p) } else { forma.addLine(to: p) }
            }
            for i in (0...pasos).reversed() {
                let u = CGFloat(i) / CGFloat(pasos)
                forma.addLine(to: CGPoint(x: finSonido * u, y: medio + nivel(u) * alto))
            }
            forma.closeSubpath()
            ctx.fill(forma, with: .color(Diseno.tinta))
            // El toque del cuenco, con su cola real.
            let golpe = Figuras.silueta(Catalogo.archivoCuenco)
            let hasta = (golpe.lastIndex { $0 > 0 } ?? golpe.count - 1) + 1
            let cola = Figuras.resumir(Array(golpe.prefix(hasta)), a: 26)
            let paso = (finGolpe - toque) / CGFloat(max(1, cola.count))
            for (i, v) in cola.enumerated() {
                let h = max(1, CGFloat(v) * alto * 2)
                let r = CGRect(x: toque + CGFloat(i) * paso, y: medio - h / 2, width: max(1, paso * 0.6), height: h)
                ctx.fill(Path(roundedRect: r, cornerRadius: 0.8), with: .color(Diseno.tinta))
            }
            // El silencio.
            var linea = Path()
            linea.move(to: CGPoint(x: finGolpe + 6, y: medio))
            linea.addLine(to: CGPoint(x: size.width, y: medio))
            ctx.stroke(linea, with: .color(Diseno.apagado), style: StrokeStyle(lineWidth: 2, lineCap: .round))

            let abajo = medio + alto + 14
            ctx.draw(nota("Tu pausa", 11, Diseno.gris), at: CGPoint(x: finSonido / 2, y: abajo))
            ctx.draw(nota("El cuenco avisa", 11, Diseno.gris), at: CGPoint(x: (toque + finGolpe) / 2, y: abajo))
            ctx.draw(nota("Silencio", 11, Diseno.gris), at: CGPoint(x: (finGolpe + size.width) / 2 + 3, y: abajo))
        }
        .frame(height: 66)
    }
}

/// Cómo se reparte el volumen al mezclar: uno solo va entero, y al sumar más cada uno baja para que el conjunto suene igual.
struct FiguraReparto: View {
    private static let casos: [(String, [Familia])] = [
        ("Uno solo", [.agua]),
        ("Dos", [.agua, .bosque]),
        ("Tres", [.respirar, .agua, .bosque]),
        ("Los cinco", Familia.allCases),
    ]

    var body: some View {
        HStack(alignment: .bottom, spacing: 18) {
            ForEach(Self.casos, id: \.0) { nombre, filas in
                VStack(spacing: 5) {
                    let niveles = Mezcla.reparto(filas)
                    HStack(alignment: .bottom, spacing: 3) {
                        ForEach(filas) { fila in
                            RoundedRectangle(cornerRadius: 1.5)
                                .fill(Diseno.tinta)
                                .frame(width: 9, height: max(2, 40 * CGFloat(niveles[fila] ?? 0)))
                        }
                    }
                    .frame(height: 40, alignment: .bottom)
                    nota(nombre, 10.5, Diseno.gris)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}
