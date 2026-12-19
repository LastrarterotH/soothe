import CoreGraphics
import Foundation

// La Onda: el dibujo de la marca, vivo. Mientras suena una pausa, la onda se levanta al inhalar y se aquieta al
// exhalar, el punto rojo late con cada nota de la guía y lo que acompaña le riza el trazo. Sin guía, la onda sigue
// el nivel de lo que suena. En silencio es la marca quieta.
//
// Aquí está todo lo que no es pantalla: qué oye (`OidoOnda`), cómo se mueve (`SeguidorOnda`) y qué se dibuja
// (`DibujoOnda`). La app pone el reloj y el lienzo: la ventanita y el ícono de la barra.

/// Lleva `actual` hacia `meta` sin saltos: en `tau` segundos recorre casi dos tercios de lo que falta.
@inline(__always)
func hacia(_ actual: Double, _ meta: Double, dt: Double, tau: Double) -> Double {
    actual + (meta - actual) * (1 - exp(-dt / tau))
}

// MARK: Lo que oye

/// Lo que la Onda oye de lo que acompaña a la guía: qué tan fuerte suena y qué partes del sonido se están moviendo.
/// Se le pasan los últimos cuadros que sonaron (`Mezclador.oir`) cada vez que se va a dibujar.
struct OidoOnda {
    /// Los bordes de las ocho bandas, en hercios: de los graves del mar a los agudos de las aves.
    static let bordes: [Double] = [100, 173, 299, 517, 894, 1547, 2675, 4626, 8000]
    static var cuantasBandas: Int { bordes.count - 1 }
    /// El nivel va de 0 a 1: de −46 dB (casi nada) a −16 dB (lo más fuerte que llegan el mar y las aves).
    static let piso = -46.0
    static let rango = 30.0
    /// Por debajo de esto no hay sonido del que sacar un promedio, en decibeles.
    private static let silencio = -75.0

    /// Qué tan fuerte suena ahora (0 a 1): sube al instante y baja con calma.
    private(set) var nivel = 0.0
    /// El mismo nivel, más lento: el de una ola entera y no el de cada salpicadura.
    private(set) var lento = 0.0
    /// Cuánto se aparta cada banda de su promedio de los últimos segundos (−1 a 1): lo que se ve es lo que cambia.
    private(set) var bandas: [Double]

    private let tamano: Int
    private let ventana: [Double]
    /// El primer bin de cada banda y, al final, el que cierra la última.
    private let cortes: [Int]
    private var re: [Double]
    private var im: [Double]
    /// La magnitud de cada bin, suavizada entre una medición y la siguiente.
    private var espectro: [Double]
    private var ahora: [Double]
    /// El promedio de cada banda, en decibeles. No existe hasta que hay sonido.
    private var base: [Double]?
    private var edad = 0.0

    /// `tamano` es cuántos cuadros se le pasan cada vez: una potencia de 2.
    init(frecuencia: Double, tamano: Int = Mezclador.oido) {
        self.tamano = tamano
        // Ventana de Blackman: la misma con que un analizador de espectro corriente mira un tramo de sonido.
        ventana = (0..<tamano).map {
            let a = 2 * Double.pi * Double($0) / Double(tamano)
            return 0.42 - 0.5 * cos(a) + 0.08 * cos(2 * a)
        }
        let porBin = frecuencia / Double(tamano)
        cortes = Self.bordes.map { max(1, min(tamano / 2 - 1, Int(($0 / porBin).rounded()))) }
        re = [Double](repeating: 0, count: tamano)
        im = [Double](repeating: 0, count: tamano)
        espectro = [Double](repeating: 0, count: tamano / 2)
        bandas = [Double](repeating: 0, count: Self.cuantasBandas)
        ahora = bandas
    }

    /// Oye `tamano` cuadros. `ganancia` los lleva a como sonarían solos (ver `Mezcla.raiz`); `dt` son los segundos
    /// desde la medición anterior.
    mutating func medir(_ muestras: UnsafePointer<Float>, ganancia: Double = 1, dt: Double) {
        var suma = 0.0
        for i in 0..<tamano {
            let x = Double(muestras[i]) * ganancia
            suma += x * x
            re[i] = x * ventana[i]
            im[i] = 0
        }
        let db = 10 * log10(suma / Double(tamano) + 1e-12)
        let meta = max(0, min(1, (db - Self.piso) / Self.rango))
        nivel = hacia(nivel, meta, dt: dt, tau: meta > nivel ? 0.05 : 0.3)
        lento = hacia(lento, nivel, dt: dt, tau: 0.7)

        Sonoridad.fft(&re, &im)
        // El espectro se suaviza de una medición a la otra. Cuando el sonido recién aparece no hay con qué suavizar:
        // se toma entero, o ese primer momento se leería como un sonido que crece.
        let naciendo = base == nil && db > Self.silencio
        let mezcla = naciendo ? 1 : 1 - exp(-dt / 0.024)
        for k in 0..<(tamano / 2) {
            let magnitud = (re[k] * re[k] + im[k] * im[k]).squareRoot() / Double(tamano)
            espectro[k] += (magnitud - espectro[k]) * mezcla
        }
        for b in 0..<Self.cuantasBandas {
            var potencia = 0.0, bins = 0.0
            for k in cortes[b]..<max(cortes[b] + 1, cortes[b + 1]) {
                potencia += espectro[k] * espectro[k]
                bins += 1
            }
            ahora[b] = 10 * log10(potencia / bins + 1e-14)
        }
        // El promedio parte cuando ya hay sonido, no del silencio del comienzo; y mientras el sonido va entrando
        // lo sigue de cerca, para que el fundido de entrada no se lea como un sonido que crece.
        if naciendo { base = ahora }
        guard var promedio = base else { return }
        edad += dt
        let calma = edad < 3.5 ? 0.35 : 3.0
        for b in 0..<Self.cuantasBandas {
            promedio[b] = hacia(promedio[b], ahora[b], dt: dt, tau: calma)
            let aparte = max(-1, min(1, (ahora[b] - promedio[b]) / 8))
            bandas[b] = hacia(bandas[b], aparte, dt: dt, tau: 0.12)
        }
        base = promedio
    }

    /// No hay nada que oír: todo vuelve a cero con calma, y el promedio se olvida para la próxima vez.
    mutating func callar(dt: Double) {
        nivel = hacia(nivel, 0, dt: dt, tau: 0.25)
        lento = hacia(lento, 0, dt: dt, tau: 0.4)
        for b in bandas.indices { bandas[b] = hacia(bandas[b], 0, dt: dt, tau: 0.25) }
        if nivel < 0.001 {
            nivel = 0
            for k in espectro.indices { espectro[k] = 0 }
        }
        if lento < 0.001 { lento = 0 }
        base = nil
        edad = 0
    }
}

extension Mezcla {
    /// Por cuánto se multiplica lo que oye la Onda para deshacer el reparto. Al mezclar, el nivel de cada fila se
    /// reparte (`reparto`) para que el conjunto no suene más fuerte que un sonido solo; sin deshacerlo, el mar
    /// movería la onda menos con guía que sin ella. Lo demás sí cuenta: una fila con el volumen bajado mueve menos,
    /// y el ruido y los tonos, que con otros sonidos van más atrás (`peso`), también.
    static func raiz(_ filas: [Familia]) -> Double {
        guard filas.count > 1 else { return 1 }
        return filas.reduce(0.0) { $0 + peso($1) * peso($1) }.squareRoot()
    }
}

// MARK: Cómo se mueve

/// Una nota de la guía que acaba de sonar: hace cuánto, en segundos, y con qué fuerza (de 0 a 1).
struct NotaViva: Equatable {
    var edad: Double
    var fuerza: Double
}

/// Lo que está pasando en un instante, según la app: lo que mueve a la Onda.
struct MomentoOnda {
    var suena = false
    /// La guía de respirar que suena, si hay una.
    var guia: Guia? = nil
    /// Segundos desde la primera nota de la guía. Negativo: todavía no llega.
    var tiempoGuia = 0.0
    /// Lo que oye de lo que acompaña (`OidoOnda`).
    var nivel = 0.0
    var lento = 0.0
    var bandas: [Double] = []
    /// La persona pidió reducir el movimiento: la onda sigue la respiración y nada más.
    var sinMovimiento = false
}

/// La Onda en un instante: todo lo que hace falta para dibujarla.
struct SenalOnda: Equatable {
    /// Hay una pausa sonando, o recién terminó y la onda todavía se está aquietando: el punto va en rojo.
    var viva = false
    /// Cuánto se levanta la onda: de 0 (una línea) a 1 (como en la marca).
    var amplitud = 1.0
    /// Cuánto ha viajado la onda hacia el punto, en radianes.
    var fase = 0.0
    /// Cuánto se sujeta al centro el comienzo de la onda (0 a 1). Quieta, parte como en la marca; cuando viaja,
    /// parte siempre del centro, o su extremo subiría y bajaría.
    var ancla = 0.0
    /// Los segundos que lleva moviéndose: con ellos corre el rizo.
    var reloj = 0.0
    /// El latido del punto con la última nota (0 a 1).
    var golpe = 0.0
    /// Las notas que todavía sueltan un aro.
    var notas: [NotaViva] = []
    /// Lo que acompaña: qué tan fuerte (0 a 1) y cuánto se mueve cada banda. Sin bandas no hay rizo.
    var nivel = 0.0
    var bandas: [Double] = []

    /// La marca, tal como es.
    static let quieta = SenalOnda()

    var enReposo: Bool { !viva && amplitud >= 1 }
}

/// Lleva la Onda de un instante al siguiente, sin saltos.
struct SeguidorOnda {
    /// Cuántas vueltas por segundo viaja la onda hacia el punto.
    static let viaje = 0.22
    /// Lo que la onda conserva con los pulmones vacíos: nunca queda del todo plana mientras suena.
    static let fondo = 0.06
    /// Cuánto dura el aro que suelta una nota, en segundos.
    static let aro = 1.3
    /// Lo que tarda en apagarse el latido del punto.
    private static let latido = 0.42
    /// Con menos nivel que esto, lo que acompaña no alcanza a rizar el trazo.
    static let sinRizo = 0.004

    private(set) var senal = SenalOnda.quieta

    /// Avanza `dt` segundos y dice cómo queda.
    mutating func paso(_ m: MomentoOnda, dt: Double) -> SenalOnda {
        var s = senal
        if m.suena {
            s.viva = true
            // Con guía, la onda es el aire en los pulmones; sin guía, el nivel de lo que suena.
            let lleno: Double
            var notas: [NotaViva] = [], golpe = 0.0
            if let guia = m.guia {
                lleno = guia.patron.estado(en: max(0, m.tiempoGuia)).lleno
                if !m.sinMovimiento { (notas, golpe) = Self.notas(de: guia, en: m.tiempoGuia) }
            } else {
                lleno = 0.12 + 0.8 * m.lento
            }
            s.amplitud = hacia(s.amplitud, Self.fondo + (1 - Self.fondo) * lleno, dt: dt, tau: 0.14)
            s.notas = notas
            s.golpe = golpe
            s.ancla = hacia(s.ancla, 1, dt: dt, tau: 0.15)
            viajar(&s, m, dt)
            if m.sinMovimiento {
                s.nivel = 0
                s.bandas = []
            } else {
                s.nivel = m.nivel
                s.bandas = m.nivel >= Self.sinRizo ? m.bandas : []
            }
        } else if s.viva {
            // Recién paró: la onda se aplana donde está, y lo que quedaba en el aire termina de irse.
            s.amplitud = hacia(s.amplitud, 0, dt: dt, tau: 0.09)
            s.golpe = hacia(s.golpe, 0, dt: dt, tau: 0.1)
            s.notas = s.notas.compactMap { $0.edad + dt < Self.aro ? NotaViva(edad: $0.edad + dt, fuerza: $0.fuerza) : nil }
            viajar(&s, m, dt)
            // El rizo se va con la onda, antes de lo que el oído tarda en dejar de oír.
            s.nivel = hacia(s.nivel, 0, dt: dt, tau: 0.07)
            if s.nivel < Self.sinRizo {
                s.nivel = 0
                s.bandas = []
            }
            // Ya es una línea: desde aquí vuelve a levantarse como la marca, quieta.
            if s.amplitud < 0.015 { s = SenalOnda(viva: false, amplitud: s.amplitud) }
        } else if s.amplitud < 1 {
            s.amplitud = hacia(s.amplitud, 1, dt: dt, tau: 0.22)
            if s.amplitud > 0.995 { s = .quieta }
        }
        senal = s
        return s
    }

    /// Lo que corre con el tiempo: el viaje de la onda hacia el punto y el reloj del rizo.
    private func viajar(_ s: inout SenalOnda, _ m: MomentoOnda, _ dt: Double) {
        guard !m.sinMovimiento else { return }
        s.fase = (s.fase + dt * 2 * Double.pi * Self.viaje).truncatingRemainder(dividingBy: 2 * Double.pi)
        s.reloj += dt
    }

    /// Las notas de `guia` que sonaron hace poco, a los `t` segundos de su primera nota, y el latido que dejan:
    /// entra de inmediato con cada nota y se apaga en medio segundo.
    static func notas(de guia: Guia, en t: Double) -> (notas: [NotaViva], golpe: Double) {
        let ciclo = guia.patron.ciclo
        guard t >= 0, ciclo > 0, let tope = guia.notas.map(\.fuerza).max(), tope > 0 else { return ([], 0) }
        var notas: [NotaViva] = [], golpe = 0.0
        let vuelta = Int(t / ciclo)
        for k in stride(from: vuelta, through: max(0, vuelta - 1), by: -1) {
            for n in guia.notas {
                let edad = t - (Double(k) * ciclo + n.segundo)
                guard edad >= 0, edad < aro else { continue }
                let fuerza = Double(n.fuerza) / Double(tope)
                notas.append(NotaViva(edad: edad, fuerza: fuerza))
                golpe = max(golpe, fuerza * exp(-edad / latido) * min(1, 0.25 + edad / 0.02))
            }
        }
        return (notas, golpe)
    }
}

// MARK: Qué se dibuja

/// El dibujo de la Onda. Como `DibujoMarca`, solo usa CoreGraphics. Todo va en la caja de la marca de la barra
/// (24 × 16, con el origen arriba a la izquierda): quieta, es ese mismo dibujo.
enum DibujoOnda {
    /// Cuánto pesa cada banda en el rizo y con qué desfase parte: las graves mandan y las agudas lo erizan.
    private static let pesos: [Double] = [1, 0.85, 0.65, 0.5, 0.36, 0.26, 0.18, 0.12]
    private static let fases: [Double] = [0.3, 2.1, 4.4, 1.2, 5.3, 3.0, 0.9, 4.0]
    /// En cuántos tramos se traza la línea quieta del final cuando lleva rizo.
    private static let pasosCola = 16
    /// El radio del punto en la ventanita, más chico que el de la barra: ahí el dibujo va mucho más grande.
    static let radioPunto: CGFloat = 1.3

    /// Un aro de los que sueltan las notas alrededor del punto.
    struct Aro: Equatable {
        var radio: CGFloat
        var opacidad: CGFloat
    }

    struct Figura {
        var trazo: CGPath
        var punto: (centro: CGPoint, radio: CGFloat)
        var aros: [Aro]
    }

    /// Cuánto se aparta la línea de su lugar por lo que acompaña, a una fracción `x` (0 a 1) de su largo.
    /// No hay rizo en los extremos: la onda parte del centro y llega quieta al punto.
    static func rizo(_ s: SenalOnda, en x: Double) -> Double {
        guard s.bandas.count == pesos.count, s.nivel >= SeguidorOnda.sinRizo else { return 0 }
        var d = 0.0
        for i in pesos.indices {
            let n = Double(i)
            d += pesos[i] * (0.25 + 0.75 * max(0, s.bandas[i]))
                * sin(2 * Double.pi * (2.5 + 1.3 * n) * x - s.reloj * (1.1 + 0.37 * n) + fases[i])
        }
        return d * s.nivel * 0.2 * sin(Double.pi * min(1, x * 8) / 2) * (1 - x * x * x)
    }

    /// Cuánto se levanta la onda sobre el centro, sin rizo, a una fracción `u` (0 a 1) de su largo.
    private static func altura(_ s: SenalOnda, en u: Double) -> Double {
        let f = DibujoMarca.formaBarra
        let sujeta = (1 - s.ancla) + s.ancla * min(1, u / 0.07)
        let envolvente = exp(-Double(f.caida) * u) * (1 - u * u * u) * sujeta
        return Double(f.amplitud) * s.amplitud * envolvente * sin(2 * Double.pi * Double(f.vueltas) * u - s.fase)
    }

    /// El radio del punto, con su latido.
    private static func radio(_ s: SenalOnda, icono: Bool) -> CGFloat {
        (icono ? DibujoMarca.puntoBarra.radio : radioPunto) * CGFloat(1 + (icono ? 0.26 : 0.34) * s.golpe)
    }

    /// Cuánto cambia el dibujo de la barra de menús de un instante a otro, en unidades de la caja de la marca (en la
    /// barra, cada una mide menos de un punto de pantalla): lo más que sube o baja un lugar de la línea, o lo que
    /// crece el punto. Sirve para no mandar a la barra una imagen que se vería igual que la anterior.
    static func cambioEnLaBarra(de a: SenalOnda, a b: SenalOnda) -> Double {
        var mayor = Double(abs(radio(a, icono: true) - radio(b, icono: true)))
        let pasos = DibujoMarca.pasosOnda
        for i in stride(from: 2, through: pasos, by: 2) {
            let u = Double(i) / Double(pasos)
            mayor = max(mayor, abs(altura(a, en: u) - altura(b, en: u)))
        }
        return mayor
    }

    /// La figura de un instante. `icono` es la versión de la barra de menús: sin rizo ni aros, que a ese tamaño
    /// serían ruido, y con el punto del tamaño de la marca.
    static func figura(_ s: SenalOnda, icono: Bool) -> Figura {
        let f = DibujoMarca.formaBarra
        let conRizo = !icono && s.bandas.count == pesos.count && s.nivel >= SeguidorOnda.sinRizo
        // La onda ocupa esta parte del largo de la línea; el resto es la línea quieta del final.
        let parte = Double((f.quieta - f.desde) / (f.hasta - f.desde))
        let p = CGMutablePath()
        p.move(to: CGPoint(x: f.desde, y: f.centro))
        let pasos = DibujoMarca.pasosOnda
        for i in 1...pasos {
            let u = Double(i) / Double(pasos)
            var y = altura(s, en: u)
            if conRizo { y += rizo(s, en: u * parte) }
            p.addLine(to: CGPoint(x: f.desde + (f.quieta - f.desde) * CGFloat(u), y: f.centro - CGFloat(y)))
        }
        if conRizo {
            for i in 1...pasosCola {
                let v = Double(i) / Double(pasosCola)
                p.addLine(to: CGPoint(x: f.quieta + (f.hasta - f.quieta) * CGFloat(v),
                                      y: f.centro - CGFloat(rizo(s, en: parte + (1 - parte) * v))))
            }
        } else {
            p.addLine(to: CGPoint(x: f.hasta, y: f.centro))
        }

        var aros: [Aro] = []
        if !icono {
            for n in s.notas {
                let avance = n.edad / SeguidorOnda.aro
                guard avance >= 0, avance < 1 else { continue }
                aros.append(Aro(radio: CGFloat(1.75 + 1.7 * (1 - (1 - avance) * (1 - avance))),
                                opacidad: CGFloat(0.55 * n.fuerza * pow(1 - avance, 1.5))))
            }
        }
        return Figura(trazo: p, punto: (DibujoMarca.puntoBarra.centro, radio(s, icono: icono)), aros: aros)
    }

    /// Cuántos puntos de pantalla mide cada unidad de la caja de la marca dentro de `caja`. En la ventanita el
    /// dibujo deja un poco de aire alrededor; en la barra ocupa todo su lugar.
    static func escala(en caja: CGRect, icono: Bool) -> CGFloat {
        let c = DibujoMarca.cajaBarra
        return min(caja.width / c.width, caja.height / c.height) * (icono ? 1 : 0.9)
    }

    /// El grosor de la línea, en puntos de pantalla: en la barra, el de la marca; más grande, crece con el dibujo.
    static func grosor(escala k: CGFloat, icono: Bool) -> CGFloat {
        icono ? DibujoMarca.trazoBarra * k : max(1.5, 0.42 * k + 1)
    }

    /// Dibuja la Onda centrada en `caja`. El contexto mide hacia arriba, como los de AppKit.
    static func dibujar(_ s: SenalOnda, en ctx: CGContext, caja: CGRect, icono: Bool, tinta: CGColor, rojo: CGColor) {
        let c = DibujoMarca.cajaBarra
        let k = escala(en: caja, icono: icono)
        let figura = figura(s, icono: icono)
        ctx.saveGState()
        // La caja de la marca tiene el origen arriba; la del contexto, abajo.
        ctx.translateBy(x: caja.midX - c.width * k / 2, y: caja.midY + c.height * k / 2)
        ctx.scaleBy(x: k, y: -k)
        ctx.addPath(figura.trazo)
        ctx.setStrokeColor(tinta)
        ctx.setLineWidth(grosor(escala: k, icono: icono) / k)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        let centro = figura.punto.centro
        for aro in figura.aros {
            guard let color = rojo.copy(alpha: rojo.alpha * aro.opacidad) else { continue }
            ctx.setStrokeColor(color)
            ctx.setLineWidth(max(1, 0.2 * k) / k)
            ctx.strokeEllipse(in: CGRect(x: centro.x - aro.radio, y: centro.y - aro.radio, width: 2 * aro.radio, height: 2 * aro.radio))
        }
        let r = figura.punto.radio
        ctx.setFillColor(rojo)
        ctx.fillEllipse(in: CGRect(x: centro.x - r, y: centro.y - r, width: 2 * r, height: 2 * r))
        ctx.restoreGState()
    }
}

// MARK: Dónde vive

/// Dónde va la ventanita de la Onda: su esquina de abajo a la izquierda, en coordenadas de pantalla (origen abajo).
/// Queda donde la dejó la persona si ahí todavía se ve al menos la mitad en alguna pantalla (`pantallas` son sus
/// zonas visibles, sin la barra ni el Dock). Si no, abajo a la derecha de la pantalla `principal`.
func ubicarOnda(guardado: CGPoint?, pantallas: [CGRect], principal: CGRect, tamano: CGSize) -> CGPoint {
    let margen: CGFloat = 20
    if let guardado, guardado.x.isFinite, guardado.y.isFinite {
        let marco = CGRect(origin: guardado, size: tamano)
        let mitad = tamano.width * tamano.height / 2
        for pantalla in pantallas {
            let comun = pantalla.intersection(marco)
            if !comun.isNull, comun.width * comun.height >= mitad { return guardado }
        }
    }
    return CGPoint(x: max(principal.minX, principal.maxX - margen - tamano.width),
                   y: min(principal.minY + margen, max(principal.minY, principal.maxY - tamano.height)))
}
