import Foundation

/// Los datos de las figuras de "La ciencia". Cada figura se dibuja con lo mismo que suena: el patrón de respiración
/// y las notas de su guía, los tonos de cada oído, el espectro medido de cada ruido y la silueta de cada grabación.
/// Lo que hay que medir (ruidos y grabaciones) lo deja escrito `herramientas/figuras.sh` en `FigurasMedidas.swift`,
/// y las pruebas comprueban que siga coincidiendo con el sonido.
enum Figuras {
    // MARK: Respirar

    /// Qué tan llenos están los pulmones (0 a 1) a lo largo de `segundos`, en `puntos` muestras parejas.
    static func respiracion(_ patron: PatronRespiracion, segundos: Double, puntos: Int) -> [Double] {
        guard puntos > 1, segundos > 0 else { return [] }
        return (0..<puntos).map { patron.estado(en: segundos * Double($0) / Double(puntos - 1)).lleno }
    }

    /// Dónde cae cada nota de una guía sobre esa curva: el segundo en que suena y qué tan llenos van los pulmones ahí.
    static func notas(_ guia: Guia) -> [(segundo: Double, lleno: Double)] {
        guia.notas.map { ($0.segundo, guia.patron.estado(en: $0.segundo).lleno) }
    }

    /// Dónde empieza cada tramo del patrón dentro de un ciclo, con sus segundos y cómo se llama en la figura.
    /// Es lo que dice el panel, salvo un descanso que en el panel repite el rótulo anterior (el del suspiro
    /// sigue diciendo "Exhala" para no cortar la exhalación): en la figura es una "Pausa".
    static func tramos(_ patron: PatronRespiracion) -> [(desde: Double, segundos: Double, rotulo: String)] {
        var salida: [(desde: Double, segundos: Double, rotulo: String)] = []
        var t = 0.0
        var anterior = ""
        for tramo in patron.tramos {
            let repite = tramo.tipo == .sostener && tramo.rotulo == anterior
            salida.append((t, tramo.segundos, repite ? "Pausa" : tramo.rotulo))
            anterior = tramo.rotulo
            t += tramo.segundos
        }
        return salida
    }

    // MARK: Tonos

    /// La ventana de tiempo de las figuras de tonos: un tercio de segundo. Con ella un pulso de 9 por segundo
    /// muestra tres latidos y uno de 6, dos.
    static let ventanaTonos = 1.0 / 3

    /// Un tono puro de `hercios` a lo largo de `segundos`, en `puntos` muestras (−1 a 1).
    static func tono(_ hercios: Double, segundos: Double, puntos: Int) -> [Double] {
        guard puntos > 1 else { return [] }
        return (0..<puntos).map { sin(2 * Double.pi * hercios * segundos * Double($0) / Double(puntos - 1)) }
    }

    /// La suma de dos tonos, a la mitad de fuerza cada uno (−1 a 1): lo que llega al aire en un pulso monoaural.
    static func suma(_ a: Double, _ b: Double, segundos: Double, puntos: Int) -> [Double] {
        let x = tono(a, segundos: segundos, puntos: puntos), y = tono(b, segundos: segundos, puntos: puntos)
        return zip(x, y).map { ($0 + $1) / 2 }
    }

    /// El latido de dos tonos separados por `diferencia` hercios: cuánto se refuerzan (1) o se anulan (0) en cada momento.
    /// Es la envolvente de su suma.
    static func latido(diferencia: Double, segundos: Double, puntos: Int) -> [Double] {
        guard puntos > 1 else { return [] }
        return (0..<puntos).map { abs(cos(Double.pi * diferencia * segundos * Double($0) / Double(puntos - 1))) }
    }

    // MARK: Ruido

    /// Los centros de las bandas de una octava que se dibujan, en hercios.
    static let octavas: [Double] = [125, 250, 500, 1000, 2000, 4000, 8000]

    /// El nivel de cada banda de `octavas` (dB) comparado con la de 1000 Hz, medido sobre el ruido tal como suena.
    static func bandas(de color: ColorRuido, frecuencia: Double = 48_000, segundos: Double = 60) -> [Double] {
        let voz = VozRuido(color: color, frecuencia: frecuencia)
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
        let e = Sonoridad.espectro(izq)
        let base = Sonoridad.nivelOctava(e, centro: 1000, frecuencia: frecuencia)
        return octavas.map { Sonoridad.nivelOctava(e, centro: $0, frecuencia: frecuencia) - base }
    }

    /// Cuánto cambia el nivel de una octava a la siguiente (dB), por mínimos cuadrados sobre `bandas`.
    static func pendiente(_ bandas: [Double]) -> Double {
        let n = Double(bandas.count)
        guard n >= 2 else { return 0 }
        let mx = (n - 1) / 2, my = bandas.reduce(0, +) / n
        var arriba = 0.0, abajo = 0.0
        for (i, y) in bandas.enumerated() {
            arriba += (Double(i) - mx) * (y - my)
            abajo += (Double(i) - mx) * (Double(i) - mx)
        }
        return abajo > 0 ? arriba / abajo : 0
    }

    // MARK: Grabaciones

    /// Cuántos segundos de cada grabación muestra su silueta, y en cuántas barras.
    static let segundosSilueta = 30.0
    static let barrasSilueta = 150

    /// La silueta de una grabación: el pico de cada tramo de sus primeros `segundos`, de 0 a 255, donde 255 es
    /// el pico más alto de esa ventana. Si la grabación es más corta, las barras que faltan quedan en 0.
    static func silueta(de muestra: Muestra, segundos: Double = segundosSilueta, barras: Int = barrasSilueta,
                        frecuencia: Double = 48_000) -> [UInt8] {
        guard barras > 0, segundos > 0 else { return [] }
        let porBarra = max(1, Int(segundos * frecuencia) / barras)
        var picos = [Int](repeating: 0, count: barras)
        for b in 0..<barras {
            let desde = b * porBarra
            guard desde < muestra.cuadros else { break }
            var pico = 0
            for i in desde..<min(muestra.cuadros, desde + porBarra) {
                pico = max(pico, abs(Int(muestra.izq[i])), abs(Int(muestra.der[i])))
            }
            picos[b] = pico
        }
        let mayor = picos.max() ?? 0
        guard mayor > 0 else { return [UInt8](repeating: 0, count: barras) }
        return picos.map { UInt8((Double($0) / Double(mayor) * 255).rounded()) }
    }

    /// La silueta guardada de una grabación, de 0 a 1. Vacía si no hay una con ese nombre.
    static func silueta(_ archivo: String) -> [Double] {
        (FigurasMedidas.siluetas[archivo] ?? []).map { Double($0) / 255 }
    }

    /// Una silueta con menos barras: cada una toma el pico de las que reemplaza.
    static func resumir(_ silueta: [Double], a barras: Int) -> [Double] {
        guard barras > 0, silueta.count > barras else { return silueta }
        return (0..<barras).map { b in
            let desde = b * silueta.count / barras, hasta = max(desde + 1, (b + 1) * silueta.count / barras)
            return silueta[desde..<min(silueta.count, hasta)].max() ?? 0
        }
    }

    /// El espectro guardado de un ruido: dB de cada banda de `octavas` frente a la de 1000 Hz.
    static func bandas(_ color: ColorRuido) -> [Double] { FigurasMedidas.bandas[color.rawValue] ?? [] }

    // MARK: Toques

    /// Un rato de una grabación corta que se toca cada tanto (el cuenco): cuándo cae cada toque y la silueta del
    /// conjunto, con las colas superpuestas. Son los mismos toques que da la voz al sonar.
    static func toques(_ archivo: String, cadaMinimo: Double, cadaMaximo: Double, segundos: Double = 60, barras: Int = 150,
                       frecuencia: Double = 48_000) -> (momentos: [Double], silueta: [Double]) {
        guard barras > 0, segundos > 0 else { return ([], []) }
        let golpe = silueta(archivo)
        let porBarraDelGolpe = segundosSilueta / Double(max(1, golpe.count))
        let plan = VozGolpes.toques(cadaMinimo: cadaMinimo, cadaMaximo: cadaMaximo, frecuencia: frecuencia, hasta: segundos)
        var valores = [Double](repeating: 0, count: barras)
        for b in 0..<barras {
            // El pico del tramo de esta barra: se mira en varios puntos y justo en cada toque que cae dentro,
            // porque el golpe decae rápido.
            let desde = segundos * Double(b) / Double(barras), hasta = segundos * Double(b + 1) / Double(barras)
            var pico = 0.0
            let puntos = (0..<4).map { desde + (hasta - desde) * Double($0) / 4 }
                + plan.map(\.segundo).filter { $0 >= desde && $0 < hasta }
            for t in puntos {
                var suma = 0.0
                for toque in plan where t >= toque.segundo {
                    let i = Int((t - toque.segundo) / porBarraDelGolpe)
                    if i < golpe.count { suma += golpe[i] * toque.nivel }
                }
                pico = max(pico, suma)
            }
            valores[b] = min(1, pico)
        }
        return (plan.map(\.segundo), valores)
    }

    // MARK: La onda

    /// El ancho, en puntos, que necesita cada dibujo de la tira de la onda para leerse.
    static let anchoCuadroOnda = 42.0

    /// En cuántos dibujos parejos se muestra la onda a lo largo de una respiración dentro de `ancho` puntos:
    /// uno por segundo si caben; si no, uno cada dos, cada tres.
    static func cuadrosOnda(_ patron: PatronRespiracion, ancho: Double) -> Int {
        let ciclo = patron.ciclo
        guard ciclo > 0, ancho > 0 else { return 0 }
        var cada = 1.0
        while ciclo / cada > 1, ancho / (ciclo / cada).rounded(.up) < anchoCuadroOnda { cada += 1 }
        return max(1, Int((ciclo / cada).rounded(.up)))
    }

    /// La onda en `cuadros` momentos parejos de una respiración: el segundo de cada uno (el centro de su tramo) y
    /// cómo se ve ahí. Lleva el alto, que es el aire en los pulmones, y lo que ha viajado hacia el punto, con las
    /// mismas medidas del seguidor de la app. No lleva el latido de las notas ni el rizo, que dependen de lo que suene.
    static func tiraOnda(_ patron: PatronRespiracion, cuadros: Int) -> [(segundo: Double, senal: SenalOnda)] {
        let ciclo = patron.ciclo
        guard cuadros > 0, ciclo > 0 else { return [] }
        return (0..<cuadros).map { i in
            let t = ciclo * (Double(i) + 0.5) / Double(cuadros)
            var s = SenalOnda(viva: true)
            s.amplitud = SeguidorOnda.fondo + (1 - SeguidorOnda.fondo) * patron.estado(en: t).lleno
            s.fase = (2 * Double.pi * SeguidorOnda.viaje * t).truncatingRemainder(dividingBy: 2 * Double.pi)
            s.ancla = 1
            return (t, s)
        }
    }

    /// La onda a los `t` segundos de una pausa, con esa guía (o ninguna) y con algo que la acompaña o no, llevada
    /// paso a paso por el mismo seguidor de la app. Lo que acompaña no suena de verdad: su nivel y sus bandas salen
    /// del tiempo, para que las figuras y las muestras salgan iguales cada vez.
    static func onda(guia: Guia?, acompana: Bool, en t: Double, sinMovimiento: Bool = false) -> SenalOnda {
        var seguidor = SeguidorOnda()
        var senal = SenalOnda.quieta
        let dt = 1.0 / 60
        for n in 1...max(1, Int((t / dt).rounded())) {
            let ahora = Double(n) * dt
            var m = MomentoOnda(suena: true, guia: guia, tiempoGuia: ahora - VozGuia.espera, sinMovimiento: sinMovimiento)
            if acompana {
                m.nivel = 0.55 + 0.25 * sin(ahora * 0.9 + 1)
                m.lento = 0.55 + 0.2 * sin(ahora * 0.9 + 0.5)
                m.bandas = (0..<OidoOnda.cuantasBandas).map { 0.6 * sin(ahora * 1.7 + Double($0) * 2.1) + 0.4 * sin(ahora * 0.53 + Double($0)) }
            }
            senal = seguidor.paso(m, dt: dt)
        }
        return senal
    }

    /// Los tres movimientos de la onda que dibuja la guía, en el orden de `Catalogo.movimientosOnda`. Cada uno es un
    /// momento de Marea llevado por el seguidor de la app: con el aire adentro, casi sin aire y justo después de una
    /// nota. Para que cada movimiento se vea solo, el latido y los aros de las notas quedan únicamente en el tercero.
    /// El rizo de lo que acompaña no va: quieto en una figura de este tamaño no se alcanza a ver, y lo dice el texto.
    static let movimientosOnda: [SenalOnda] = {
        let nota = VozGuia.espera
        func sinLatido(_ s: SenalOnda) -> SenalOnda {
            var s = s
            s.golpe = 0
            s.notas = []
            return s
        }
        return [sinLatido(onda(guia: .marea, acompana: false, en: nota + 3.9)),
                sinLatido(onda(guia: .marea, acompana: false, en: nota + 9.6)),
                onda(guia: .marea, acompana: false, en: nota + 2.13)]
    }()

    // MARK: Números

    /// Un número como se escribe en español: con coma decimal y sin decimales de sobra. "9,3", "6", "209,3".
    static func numero(_ x: Double, decimales: Int = 1) -> String {
        let potencia = pow(10, Double(max(0, decimales)))
        let redondo = (x * potencia).rounded() / potencia
        if redondo == redondo.rounded() { return String(Int(redondo)) }
        return String(format: "%.\(max(0, decimales))f", redondo).replacingOccurrences(of: ".", with: ",")
    }
}
