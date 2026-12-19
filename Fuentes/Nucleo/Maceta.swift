import CoreGraphics
import Foundation

/// La maceta: una planta que suma una hoja por cada pausa terminada. Con la hoja 14 florece y se queda así hasta la
/// pausa siguiente, que siembra otra; la florecida pasa a la repisa. No se marchita ni cuenta días seguidos: lo único
/// que la app recuerda es cuántas pausas van. Aquí están sus reglas y sus cuentas, sin pantalla.
enum Maceta {
    /// Cuántas hojas completa una maceta. Con la última sale la flor.
    static let hojas = 14
    /// Cuántas macetas florecidas se ven en la cabecera del panel. De las demás habla un número.
    /// Son cinco y no más para que a su izquierda quepa la frase más larga de la cabecera, con dos sonidos.
    static let aLaVista = 5
    /// Lo que tarda en salir una hoja, en segundos.
    static let brote = 2.6
    /// Dónde se guarda la cuenta de pausas (UserDefaults). Va aparte de las preferencias: así una versión anterior
    /// de la app, que no la conoce, tampoco la borra al guardar las suyas.
    static let clave = "pausas"
    /// Dónde se guarda que la hoja de la última pausa quedó sin verse salir (UserDefaults). La clave solo existe
    /// mientras hay una hoja esperando: sin ella, no hay ninguna.
    static let clavePorVer = "hojaPorVer"
    /// Lo que la maceta del panel espera, recién abierto, antes de que empiece a salir una hoja que quedó sin verse:
    /// el panel alcanza a entrar y la maceta se ve primero como estaba.
    static let esperaAlAbrir = 0.5

    /// Una pausa sin fin no llega a ningún cuenco: cuenta si la paran después de este rato, en segundos.
    /// Es lo que dura la pausa más corta que ofrece el panel.
    static var minimoSinFin: Double { Double((Pausa.opciones.filter { $0 > 0 }.min() ?? 3) * 60) }

    /// Lo que se dibuja para una cantidad de pausas.
    struct Estado: Equatable {
        /// La hoja que salió con la última pausa, de 1 a `Maceta.hojas`. Cero si todavía no hay pausas.
        var hoja = 0
        /// Cuál maceta es la que crece: 0 la primera. Cada una sale un poco distinta de la anterior.
        var indice = 0
        /// Cuántas florecieron ya y están en la repisa.
        var repisa = 0
        /// Las hojas a la vista, contando la que va saliendo: de `hoja - 1` a `hoja`.
        var hojas = 0.0
        /// Cuánto abrió la flor, de 0 a 1.
        var flor = 0.0
        /// Recién sembrada: cuánto queda a la vista de la maceta anterior, de 1 a 0.
        var vieja = 0.0
        /// Recién sembrada: cuánto asomó ya en la repisa la que acaba de florecer, de 0 a 1.
        var entra = 1.0
    }

    /// El estado con `pausas` terminadas. `avance` (0 a 1) es cuánto salió la hoja de la última pausa:
    /// en 0 la maceta está como antes de esa pausa; en 1, como queda.
    static func estado(pausas: Int, avance: Double = 1) -> Estado {
        guard pausas > 0 else { return Estado() }
        let p = max(0, min(1, avance.isFinite ? avance : 1))
        let hoja = (pausas - 1) % hojas + 1, indice = (pausas - 1) / hojas
        let suave = p * p * (3 - 2 * p)
        // La primera hoja de una maceta que no es la primera: la anterior, florecida, le deja el lugar.
        let nueva = hoja == 1 && indice > 0
        return Estado(hoja: hoja, indice: indice, repisa: indice, hojas: Double(hoja - 1) + suave,
                      flor: hoja == hojas ? max(0, min(1, (p - 0.45) / 0.55)) : 0,
                      vieja: nueva ? 1 - max(0, min(1, p / 0.4)) : 0,
                      entra: nueva ? max(0, min(1, (p - 0.25) / 0.45)) : 1)
    }

    /// Lo que dice la ventanita bajo la maceta.
    static func cuenta(_ pausas: Int) -> String {
        pausas <= 0 ? "Sin pausas todavía" : (pausas == 1 ? "1 pausa" : "\(pausas) pausas")
    }

    /// Lo que dice la repisa arriba: cuántas macetas guarda y cuántas pausas son.
    static func total(repisa: Int) -> String {
        (repisa == 1 ? "1 maceta" : "\(repisa) macetas") + " · \(repisa * hojas) pausas"
    }

    /// Lo que dice la repisa cuando todavía no guarda ninguna.
    static var repisaVacia: String {
        "Aquí quedan las macetas que florecen. La primera llega con tu pausa \(hojas + 1), cuando siembras la segunda."
    }

    /// La maceta dicha con palabras, para quien no la ve.
    static func descripcion(_ pausas: Int) -> String {
        let e = estado(pausas: pausas)
        let planta = e.hoja == 0 ? "Sin hojas todavía" : (e.hoja == hojas ? "Floreció" : "Hoja \(e.hoja) de \(hojas)")
        guard e.repisa > 0 else { return planta + "." }
        return planta + ". " + (e.repisa == 1 ? "Hay 1 maceta" : "Hay \(e.repisa) macetas") + " en la repisa."
    }

    /// El grupo de la cabecera del panel: la maceta que crece a la derecha y, a su izquierda sobre la misma línea,
    /// las últimas que florecieron. Las medidas van en puntos, desde el borde derecho hacia la izquierda.
    enum Cabecera {
        static let alto: CGFloat = 66
        /// El lugar de la maceta que crece.
        static let planta: CGFloat = 86
        /// De ese lugar al centro de la primera maceta chica, y de una chica a la siguiente.
        static let aire: CGFloat = 14
        static let paso: CGFloat = 17

        /// Cuántas chicas se dibujan y cuántas quedan para el número.
        static func chicas(_ repisa: Int) -> Int { max(0, min(repisa, Maceta.aLaVista)) }
        static func demas(_ repisa: Int) -> Int { max(0, repisa - Maceta.aLaVista) }
        /// "+2": las que no caben a la vista.
        static func rotuloDemas(_ repisa: Int) -> String? { demas(repisa) > 0 ? "+\(demas(repisa))" : nil }

        /// El ancho del grupo entero: de ahí hacia la izquierda va la palabra de la cabecera.
        static func ancho(repisa: Int) -> CGFloat {
            let n = chicas(repisa)
            guard n > 0 else { return planta }
            // Hasta el centro de la chica de más a la izquierda; de ahí, su otra mitad o el número.
            let hastaLaUltima = planta + aire + CGFloat(n - 1) * paso
            guard let rotulo = rotuloDemas(repisa) else { return hastaLaUltima + 7 }
            return hastaLaUltima + 12 + 7 * CGFloat(rotulo.count)
        }

        /// El centro de la chica número `j` (0 la más nueva, pegada a la que crece) en un lienzo de `ancho` puntos.
        static func centroChica(_ j: Int, ancho: CGFloat) -> CGFloat { ancho - planta - aire - CGFloat(j) * paso }
        /// El borde derecho del número, si lo hay.
        static func bordeDemas(ancho: CGFloat) -> CGFloat { centroChica(Maceta.aLaVista - 1, ancho: ancho) - 12 }
        /// A cuántos puntos por unidad se dibuja la maceta que crece.
        static var escala: CGFloat {
            min((planta - 4) / DibujoMaceta.caja.width, (alto - 4) / DibujoMaceta.caja.height)
        }
    }

    /// La repisa entera, en su ventana: seis macetas por tabla, de la primera que floreció a la última.
    enum Repisa {
        static let porTabla = 6
        static let altoTabla: CGFloat = 70
        static let escala: CGFloat = 0.5
        /// Cuántas tablas hacen falta. Vacía, se ve una.
        static func tablas(_ macetas: Int) -> Int { max(1, (max(0, macetas) + porTabla - 1) / porTabla) }
    }

    /// El final de una pausa en la ventanita: la onda ya quieta baja a ser el suelo, de esa línea sale la maceta
    /// y le crece la hoja nueva. Los tiempos van en segundos.
    enum Final {
        /// Lo que la onda tarda en aquietarse cuando el sonido para, con holgura.
        static let aquieta = 0.5
        /// Lo que tarda la línea en bajar y la maceta en asomar.
        static let baja = 0.7
        /// Lo que se queda a la vista con la hoja ya crecida.
        static let queda = 1.6
        /// Lo que dura desde que la onda quedó quieta hasta que no cambia nada más.
        static var movimiento: Double { baja + Maceta.brote }
        /// Lo que la ventanita espera, desde que termina la pausa, antes de irse.
        static var despedida: Double { aquieta + movimiento + queda }
        /// Lo mismo con el movimiento reducido: no hay nada que esperar, solo se deja ver cómo quedó.
        static let despedidaQuieta = 3.0
    }
}

/// El dibujo de la maceta. Como `DibujoMarca` y `DibujoOnda`, solo usa CoreGraphics: lo comparten la ventanita,
/// la cabecera del panel, la repisa y las figuras de "La ciencia".
///
/// La planta se piensa en sus propias unidades, con la base del macetero en el origen y hacia arriba. Al dibujar se
/// dice dónde cae esa base (`base`), cuántos puntos mide cada unidad (`escala`) y hacia dónde crece la `y` del
/// contexto: `sube` es 1 si mide hacia arriba, como los de AppKit, y -1 si mide hacia abajo, como los de SwiftUI.
enum DibujoMaceta {
    /// La caja de una maceta completa, en sus unidades: la base va al centro de su borde de abajo.
    static let caja = CGSize(width: 128, height: 99)

    private static let espacio = CGColorSpace(name: CGColorSpace.sRGB)!
    static let papel = CGColor(colorSpace: espacio, components: [1, 1, 1, 1])!
    static let gris = CGColor(colorSpace: espacio, components: [0x6E / 255.0, 0x6E / 255.0, 0x73 / 255.0, 1])!

    /// Dónde termina el tallo de cada hoja: el ángulo desde la vertical, en grados, y su largo. Las primeras quedan
    /// abajo y afuera; las últimas, arriba y al centro.
    static let ranuras: [(grados: Double, largo: Double)] = [
        (-72, 26), (70, 27), (-44, 35), (46, 34), (-100, 19), (98, 20), (-22, 45), (24, 44), (-60, 49), (58, 50),
        (-36, 58), (38, 57), (-9, 62), (12, 60),
    ]

    /// Un macetero: el alto de su boca, medio ancho arriba y abajo, y medio ancho del borde.
    struct Macetero: Equatable {
        var boca: Double
        var arriba: Double
        var abajo: Double
        var borde: Double
    }

    /// Los tres maceteros, que se turnan: el de siempre, uno bajo y ancho, y uno alto y angosto.
    static let maceteros = [Macetero(boca: 20, arriba: 15, abajo: 11, borde: 17.5), Macetero(boca: 16, arriba: 18.5, abajo: 14, borde: 21),
                            Macetero(boca: 24, arriba: 12.5, abajo: 10, borde: 15)]

    static func macetero(_ indice: Int) -> Macetero { maceteros[((indice % maceteros.count) + maceteros.count) % maceteros.count] }

    /// Una hoja en las unidades de la planta: dónde termina su tallo, por dónde se curva, hacia dónde apunta la hoja
    /// y cuánto mide.
    struct Hoja: Equatable {
        var punta: CGPoint
        var control: CGPoint
        var rumbo: CGVector
        var largo: Double
        /// Cuánto maduró, de 0 a 1: una hoja termina de crecer en las cuatro pausas que siguen a la suya.
        var madura: Double
    }

    private static func acota(_ v: Double, _ a: Double = 0, _ b: Double = 1) -> Double { max(a, min(b, v)) }

    /// Sale con un pequeño rebote: se pasa un poco y vuelve.
    static func rebote(_ x: Double) -> Double {
        let t = acota(x) - 1, c1 = 1.70158, c3 = c1 + 1
        return 1 + c3 * t * t * t + c1 * t * t
    }

    /// Cada hoja tiene su tamaño, siempre el mismo: no todas salen iguales.
    static func varia(_ i: Int) -> Double { 0.9 + 0.2 * Double((i * 7919) % 13) / 12 }

    /// El grosor del borde del macetero, en puntos enteros: en una pantalla de un píxel por punto un borde de
    /// punto y medio se ve gris y borroso. El de los tallos, que son curvos, no necesita ser entero.
    static func grosor(_ k: CGFloat) -> CGFloat { max(1, min(3, (1.9 * k).rounded())) }
    static func fino(_ k: CGFloat) -> CGFloat { max(1.2, 1.25 * k) }
    /// El radio del punto rojo, yema o centro de la flor.
    static func radioYema(_ k: CGFloat) -> CGFloat { max(2.2, 2.4 * k) }

    /// Las hojas de la maceta número `indice` cuando lleva `cuantas` (la última puede ir a medio salir).
    static func hojas(_ cuantas: Double, indice: Int) -> [Hoja] {
        let total = min(ranuras.count, Int((max(0, cuantas) - 1e-9).rounded(.up)))
        guard total > 0 else { return [] }
        let boca = macetero(indice).boca
        let espejo: Double = indice % 2 == 0 ? 1 : -1
        return (1...total).map { i in
            let edad = cuantas - Double(i - 1), madura = acota(edad / 4)
            let ranura = ranuras[i - 1]
            let mueve = indice == 0 ? 0 : Double((i * 37 + indice * 53) % 13 - 6) * 0.9
            let a = (ranura.grados * espejo + mueve) * Double.pi / 180
            let l = ranura.largo * (0.5 + 0.5 * madura) * (0.25 + 0.75 * acota(edad * 1.4))
            let punta = CGPoint(x: sin(a) * l, y: boca - 1 + cos(a) * l)
            let control = CGPoint(x: sin(a) * l * 0.26, y: boca - 1 + l * 0.62 * max(0.25, 0.5 + 0.6 * cos(a)))
            let dx = Double(punta.x - control.x), dy = Double(punta.y - control.y), largo = max(1e-9, (dx * dx + dy * dy).squareRoot())
            return Hoja(punta: punta, control: control, rumbo: CGVector(dx: dx / largo, dy: dy / largo),
                        largo: 17 * varia(i + 3 * indice) * (0.58 + 0.42 * madura) * rebote(edad), madura: madura)
        }
    }

    /// Hasta dónde sube el tallo de la flor, en unidades, cuando abrió `flor` (0 a 1).
    static func altoFlor(_ flor: Double, indice: Int) -> Double {
        let boca = macetero(indice).boca
        let falta = 1 - acota(flor * 1.5)
        return boca + (86 - boca) * (1 - falta * falta)
    }

    /// Dónde queda la yema, en puntos del contexto, para una maceta con la base en `base`.
    static func yema(base: CGPoint, escala k: CGFloat, indice: Int, sube: CGFloat) -> (centro: CGPoint, radio: CGFloat) {
        let r = radioYema(k)
        return (CGPoint(x: base.x, y: base.y + sube * (CGFloat(macetero(indice).boca) * k + r + 0.5)), r)
    }

    // MARK: Piezas

    /// Una hoja de almendra que sale de `o` hacia `d` (de largo 1), en puntos del contexto.
    private static func almendra(en ctx: CGContext, desde o: CGPoint, hacia d: CGVector, largo: CGFloat, medio: CGFloat) {
        guard largo > 0.3 else { return }
        func p(_ a: CGFloat, _ b: CGFloat) -> CGPoint { CGPoint(x: o.x + a * d.dx - b * d.dy, y: o.y + a * d.dy + b * d.dx) }
        ctx.move(to: o)
        ctx.addCurve(to: p(largo, 0), control1: p(largo * 0.3, medio * 1.15), control2: p(largo * 0.72, medio))
        ctx.addCurve(to: o, control1: p(largo * 0.72, -medio), control2: p(largo * 0.3, -medio * 1.15))
        ctx.setFillColor(DibujoMarca.tinta)
        ctx.fillPath()
    }

    private static func disco(en ctx: CGContext, _ c: CGPoint, _ r: CGFloat, _ color: CGColor) {
        guard r > 0 else { return }
        ctx.setFillColor(color)
        ctx.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
    }

    /// El punto rojo. Con `abre` en 0 es la yema; en 1, una flor de cinco pétalos con el centro blanco.
    private static func flor(en ctx: CGContext, _ c: CGPoint, radio r: CGFloat, abre: Double, sube: CGFloat) {
        let abre = CGFloat(acota(abre))
        if abre > 0.02 {
            let petalo = r * 0.86 * abre, lejos = r * 1.28 * abre
            for i in 0..<5 {
                // El primer pétalo mira hacia arriba.
                let a = CGFloat.pi / 2 + CGFloat(i) * 2 * .pi / 5
                disco(en: ctx, CGPoint(x: c.x + lejos * cos(a), y: c.y + sube * lejos * sin(a)), petalo, DibujoMarca.rojo)
            }
        }
        disco(en: ctx, c, r * (1 - 0.1 * abre), DibujoMarca.rojo)
        if abre > 0.5 { disco(en: ctx, c, r * 0.44 * (abre - 0.5) * 2, papel) }
    }

    // MARK: La maceta

    /// Una maceta con `hojas` hojas y la flor abierta `flor` (0 a 1). Sin `conYema` no dibuja el punto rojo del borde:
    /// lo usa el final de la ventanita, donde ese punto viene llegando desde la onda.
    static func dibujar(en ctx: CGContext, base: CGPoint, escala k: CGFloat, hojas cuantas: Double, flor abre: Double,
                        indice: Int, sube: CGFloat, conYema: Bool = true) {
        let m = macetero(indice)
        let r = radioYema(k), fino = fino(k)
        let espejo: CGFloat = indice % 2 == 0 ? 1 : -1
        // La base cae en un punto entero: con ella, los bordes rectos del macetero.
        let base = CGPoint(x: base.x.rounded(), y: base.y.rounded())
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: base.x + CGFloat(x) * k, y: base.y + sube * CGFloat(y) * k) }
        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        for hoja in hojas(cuantas, indice: indice) {
            let punta = p(Double(hoja.punta.x), Double(hoja.punta.y))
            ctx.move(to: p(0, m.boca - 3))
            ctx.addQuadCurve(to: punta, control: p(Double(hoja.control.x), Double(hoja.control.y)))
            ctx.setStrokeColor(DibujoMarca.tinta)
            ctx.setLineWidth(fino)
            ctx.strokePath()
            let rumbo = CGVector(dx: hoja.rumbo.dx, dy: sube * hoja.rumbo.dy)
            let largo = CGFloat(hoja.largo) * k
            almendra(en: ctx, desde: punta, hacia: rumbo, largo: largo, medio: largo * 0.36)
            // El nervio, una línea blanca desde la base de la hoja: solo cuando la hoja es grande como para verlo.
            if largo >= 13 {
                ctx.move(to: CGPoint(x: punta.x + rumbo.dx * largo * 0.1, y: punta.y + rumbo.dy * largo * 0.1))
                ctx.addLine(to: CGPoint(x: punta.x + rumbo.dx * largo * 0.78, y: punta.y + rumbo.dy * largo * 0.78))
                ctx.setStrokeColor(papel)
                ctx.setLineWidth(max(1, 0.75 * k))
                ctx.strokePath()
            }
        }
        // La flor sube por el centro cuando la planta se completa.
        if abre > 0 {
            let alto = altoFlor(abre, indice: indice)
            let cima = p(Double(3 * espejo), alto)
            ctx.move(to: p(0, m.boca - 3))
            ctx.addQuadCurve(to: cima, control: p(Double(-2 * espejo), m.boca + (alto - m.boca) * 0.5))
            ctx.setStrokeColor(DibujoMarca.tinta)
            ctx.setLineWidth(fino)
            ctx.strokePath()
            flor(en: ctx, cima, radio: r * CGFloat(1 + 0.22 * acota(abre)), abre: (abre - 0.35) / 0.65, sube: sube)
        }
        // El macetero va encima de donde nacen los tallos.
        ctx.setStrokeColor(DibujoMarca.tinta)
        ctx.setFillColor(papel)
        // Sus bordes rectos se miden en puntos enteros desde la base: el de abajo queda justo sobre ella.
        let g = grosor(k)
        func q(_ x: CGFloat, _ alto: CGFloat) -> CGPoint { CGPoint(x: base.x + x, y: base.y + sube * alto) }
        let cima = (CGFloat(m.boca) * k + g / 2).rounded()
        let altoBorde = max(2 * g + 1, (4.6 * k + g).rounded())
        let medioBorde = (CGFloat(m.borde) * k + g / 2).rounded() - g / 2
        let abajo = (CGFloat(m.abajo) * k + g / 2).rounded() - g / 2
        let arriba = CGFloat(m.arriba) * k
        ctx.setLineWidth(g)
        // El cuerpo llega hasta adentro del borde, que lo tapa.
        ctx.move(to: q(-arriba, cima - altoBorde / 2))
        ctx.addLine(to: q(-abajo, g / 2))
        ctx.addLine(to: q(abajo, g / 2))
        ctx.addLine(to: q(arriba, cima - altoBorde / 2))
        ctx.closePath()
        ctx.drawPath(using: .fillStroke)
        let a = q(-medioBorde, cima - g / 2), b = q(medioBorde, cima - altoBorde + g / 2)
        ctx.addRect(CGRect(x: a.x, y: min(a.y, b.y), width: b.x - a.x, height: abs(b.y - a.y)))
        ctx.drawPath(using: .fillStroke)
        if abre <= 0, conYema {
            let y = yema(base: base, escala: k, indice: indice, sube: sube)
            flor(en: ctx, y.centro, radio: y.radio, abre: 0, sube: sube)
        }
        ctx.restoreGState()
    }

    /// Dibuja algo a medio desvanecer, entero: sus partes no se transparentan entre sí.
    private static func conOpacidad(_ alfa: Double, en ctx: CGContext, _ dibujo: () -> Void) {
        guard alfa > 0.004 else { return }
        guard alfa < 0.996 else { dibujo(); return }
        ctx.saveGState()
        ctx.setAlpha(CGFloat(alfa))
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        dibujo()
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }

    /// La maceta que crece. Recién sembrada, la anterior todavía se está yendo y le deja el lugar.
    static func viva(en ctx: CGContext, base: CGPoint, escala k: CGFloat, _ e: Maceta.Estado, sube: CGFloat, conYema: Bool = true) {
        conOpacidad(e.vieja, en: ctx) {
            dibujar(en: ctx, base: base, escala: k, hojas: Double(Maceta.hojas), flor: 1, indice: e.indice - 1, sube: sube)
        }
        conOpacidad(1 - e.vieja, en: ctx) {
            dibujar(en: ctx, base: base, escala: k, hojas: e.hojas, flor: e.flor, indice: e.indice, sube: sube, conYema: conYema)
        }
    }

    /// Una maceta florecida en chico, para la cabecera: mide 14 por 19 puntos, con el centro de su base en (`x`, `suelo`).
    static func chica(en ctx: CGContext, x: CGFloat, suelo: CGFloat, sube: CGFloat, opacidad: Double = 1) {
        conOpacidad(opacidad, en: ctx) {
            func p(_ dx: CGFloat, _ alto: CGFloat) -> CGPoint { CGPoint(x: x + dx, y: suelo + sube * alto) }
            ctx.saveGState()
            ctx.setFillColor(DibujoMarca.tinta)
            let a = p(-5, 8), b = p(5, 6)
            ctx.fill(CGRect(x: a.x, y: min(a.y, b.y), width: b.x - a.x, height: abs(b.y - a.y)))
            ctx.move(to: p(-4, 6))
            ctx.addLine(to: p(-3, 0))
            ctx.addLine(to: p(3, 0))
            ctx.addLine(to: p(4, 6))
            ctx.closePath()
            ctx.fillPath()
            ctx.move(to: p(0, 8))
            ctx.addLine(to: p(0, 14.5))
            ctx.setStrokeColor(DibujoMarca.tinta)
            ctx.setLineWidth(1.2)
            ctx.setLineCap(.round)
            ctx.strokePath()
            // Dos hojas, a 34 grados sobre la horizontal hacia cada lado.
            let cx = cos(34 * CGFloat.pi / 180), sy = sin(34 * CGFloat.pi / 180)
            almendra(en: ctx, desde: p(0, 9), hacia: CGVector(dx: -cx, dy: sube * sy), largo: 7.2, medio: 2.5)
            almendra(en: ctx, desde: p(0, 9), hacia: CGVector(dx: cx, dy: sube * sy), largo: 7.2, medio: 2.5)
            disco(en: ctx, p(0, 16.5), 2.3, DibujoMarca.rojo)
            ctx.restoreGState()
        }
    }

    // MARK: Los lugares

    /// El grupo de la cabecera del panel, sin su número: la maceta que crece a la derecha y las chicas a su izquierda,
    /// todas con la base en `suelo`. El lienzo mide `ancho` puntos.
    static func cabecera(en ctx: CGContext, ancho: CGFloat, suelo: CGFloat, _ e: Maceta.Estado, sube: CGFloat) {
        let c = Maceta.Cabecera.self
        viva(en: ctx, base: CGPoint(x: ancho - c.planta / 2, y: suelo), escala: c.escala, e, sube: sube)
        for j in 0..<c.chicas(e.repisa) {
            chica(en: ctx, x: c.centroChica(j, ancho: ancho), suelo: suelo, sube: sube, opacidad: j == 0 ? e.entra : 1)
        }
    }

    /// La repisa entera en un lienzo de `ancho` puntos que mide hacia abajo desde `arriba`: una tabla cada seis
    /// macetas. La última se dibuja con la opacidad `entra`.
    static func repisa(en ctx: CGContext, ancho: CGFloat, arriba: CGFloat = 0, macetas: Int, entra: Double = 1) {
        let r = Maceta.Repisa.self
        ctx.saveGState()
        ctx.setFillColor(DibujoMarca.tinta)
        for f in 0..<r.tablas(macetas) { ctx.fill(CGRect(x: 0, y: arriba + CGFloat(f + 1) * r.altoTabla - 1, width: ancho, height: 1)) }
        ctx.restoreGState()
        for j in 0..<max(0, macetas) {
            let f = j / r.porTabla, c = j % r.porTabla
            let base = CGPoint(x: (CGFloat(c) + 0.5) * ancho / CGFloat(r.porTabla), y: arriba + CGFloat(f + 1) * r.altoTabla - 1)
            conOpacidad(j == macetas - 1 ? entra : 1, en: ctx) {
                dibujar(en: ctx, base: base, escala: r.escala, hojas: Double(Maceta.hojas), flor: 1, indice: j, sube: -1)
            }
        }
    }

    /// Las medidas del final en la ventanita, dentro de la caja de la onda (que mide hacia arriba): dónde queda el
    /// suelo y a qué tamaño va la maceta.
    static func medidasFinal(en caja: CGRect) -> (base: CGPoint, escala: CGFloat, suelo: (desde: CGFloat, hasta: CGFloat, y: CGFloat)) {
        let suelo = caja.minY + 20
        let k = min((caja.width - 26) / DibujoMaceta.caja.width, (caja.height - 26) / DibujoMaceta.caja.height)
        return (CGPoint(x: caja.midX, y: suelo), k, (caja.minX + 20, caja.maxX - 20, suelo - 1.5))
    }

    /// El final de una pausa en la ventanita, a los `t` segundos de que la onda quedó quieta: su línea baja a ser el
    /// suelo, de ahí sale la maceta como estaba antes de esta pausa, el punto rojo llega a ser su yema y le crece la
    /// hoja nueva. `caja` es la de la onda y el contexto mide hacia arriba. Con `sinMovimiento` va directo a como queda.
    static func final(en ctx: CGContext, caja: CGRect, pausas: Int, a t: Double, sinMovimiento: Bool) {
        let f = Maceta.Final.self
        let baja = sinMovimiento ? 1 : acota(t / f.baja)
        let mezcla = CGFloat(baja * baja * (3 - 2 * baja))
        let sale = sinMovimiento ? 1 : 1 - pow(1 - acota((t - 0.12) / (f.baja - 0.12)), 3)
        let estado = Maceta.estado(pausas: pausas, avance: sinMovimiento ? 1 : acota((t - f.baja) / Maceta.brote))
        let m = medidasFinal(en: caja)
        func entre(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * mezcla }

        // La onda quieta: la línea de la marca y su punto, tal como los deja `DibujoOnda` en esta caja.
        let marca = DibujoMarca.cajaBarra, forma = DibujoMarca.formaBarra
        let ko = DibujoOnda.escala(en: caja, icono: false)
        let x0 = caja.midX - marca.width * ko / 2
        let punto = DibujoMarca.puntoBarra.centro

        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setStrokeColor(DibujoMarca.tinta)
        ctx.setLineWidth(entre(DibujoOnda.grosor(escala: ko, icono: false), 3))
        let y = entre(caja.midY, m.suelo.y)
        ctx.move(to: CGPoint(x: entre(x0 + forma.desde * ko, m.suelo.desde), y: y))
        ctx.addLine(to: CGPoint(x: entre(x0 + forma.hasta * ko, m.suelo.hasta), y: y))
        ctx.strokePath()

        // La maceta sale de la línea mientras baja: se apoya en ella y solo se ve lo que ya la pasó.
        let llego = baja >= 1
        if sale > 0 {
            let apoyo = y + (m.base.y - m.suelo.y)
            ctx.saveGState()
            ctx.clip(to: CGRect(x: caja.minX, y: apoyo, width: caja.width, height: caja.maxY - apoyo + 40))
            let hundida = CGFloat(1 - sale) * DibujoMaceta.caja.height * m.escala
            viva(en: ctx, base: CGPoint(x: m.base.x, y: apoyo - hundida), escala: m.escala, estado, sube: 1, conYema: llego)
            ctx.restoreGState()
        }
        // El punto rojo de la onda viaja a ser la yema. Si la maceta de antes ya había florecido, se apaga en el camino.
        if !llego {
            let antes = Maceta.estado(pausas: pausas, avance: 0)
            let florecida = antes.vieja > 0
            let destino = yema(base: m.base, escala: m.escala, indice: florecida ? antes.indice - 1 : antes.indice, sube: 1)
            let centro = CGPoint(x: entre(x0 + punto.x * ko, destino.centro.x), y: entre(caja.midY, destino.centro.y))
            let radio = entre(DibujoOnda.radioPunto * ko, destino.radio)
            if let color = DibujoMarca.rojo.copy(alpha: florecida ? 1 - mezcla : 1) { disco(en: ctx, centro, radio, color) }
        }
        ctx.restoreGState()
    }
}
