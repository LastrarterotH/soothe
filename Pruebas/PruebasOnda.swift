import CoreGraphics
import Foundation

/// Una voz que cuenta: cada cuadro vale un poco más que el anterior. Sirve para saber en qué orden salen.
private final class VozCuenta: Voz {
    static let paso: Float = 1.0 / 65_536
    private var cuadro = 0
    override func generar(izq: UnsafeMutablePointer<Float>, der: UnsafeMutablePointer<Float>, cuadros: Int) {
        for i in 0..<cuadros {
            let v = Float((cuadro + i) % 32_768) * Self.paso
            izq[i] = v
            der[i] = v
        }
        cuadro += cuadros
    }
}

/// Los puntos de un camino hecho de líneas, en orden.
private func puntos(de camino: CGPath) -> [CGPoint] {
    var lista: [CGPoint] = []
    camino.applyWithBlock { elemento in
        switch elemento.pointee.type {
        case .moveToPoint, .addLineToPoint: lista.append(elemento.pointee.points[0])
        default: break
        }
    }
    return lista
}

func pruebasOnda() {
    print("\nLa Onda")
    let f = frecuenciaDePrueba
    let cuantos = Mezclador.oido
    let cuadro = 1.0 / 60

    /// Lo que el oído del mezclador tiene anotado.
    func oir(_ m: Mezclador) -> [Float] {
        var x = [Float](repeating: -9, count: cuantos)
        x.withUnsafeMutableBufferPointer { m.oir(en: $0.baseAddress!) }
        return x
    }
    /// Un mezclador con la guía en la pista 0, fuera del oído, y el volumen asentado.
    func mezcladorConOido(volumen: Double = 1) -> Mezclador {
        let m = Mezclador(frecuencia: f, sinOido: 0)
        m.fijarVolumen(volumen)
        _ = mezclar(m, segundos: 1.5)
        return m
    }
    /// Un tono de `hercios` a `db` decibeles de nivel medio, `cuantos` cuadros desde el cuadro `desde`.
    func tono(_ hercios: Double, db: Double, desde: Int = 0) -> [Float] {
        let pico = pow(10, db / 20) * 2.0.squareRoot()
        return (0..<cuantos).map { Float(pico * sin(2 * Double.pi * hercios * Double(desde + $0) / f)) }
    }
    /// Le da de oír `segundos` de lo que entregue `tramo`, a sesenta veces por segundo, como al dibujar.
    func escuchar(_ oido: inout OidoOnda, segundos: Double, ganancia: Double = 1, _ tramo: (Int) -> [Float]) {
        var desde = 0
        for _ in 0..<Int(segundos / cuadro) {
            let x = tramo(desde)
            x.withUnsafeBufferPointer { oido.medir($0.baseAddress!, ganancia: ganancia, dt: cuadro) }
            desde += Int(f * cuadro)
        }
    }

    // MARK: El oído del mezclador

    prueba("El oído del mezclador escucha lo que acompaña y no la guía") {
        let m = mezcladorConOido()
        try esperar(oir(m).allSatisfy { $0 == 0 }, "parte con algo anotado")
        m.sonar(viva(VozFija(0.2)), pista: 0, fundido: 0.05)
        _ = mezclar(m, segundos: 1)
        try esperar(oir(m).allSatisfy { $0 == 0 }, "la guía sola se anotó en el oído")
        // Un lado más fuerte que el otro: el oído anota la mitad de la suma.
        m.sonar(viva(VozFija(0.4, 0.2)), pista: 1, fundido: 0.05)
        let (a, _) = mezclar(m, segundos: 1)
        try cerca(Double(a[a.count - 1]), 0.6, 1e-4)        // por la salida sí van las dos
        for x in oir(m) { try cerca(Double(x), 0.3, 1e-4) }
    }

    prueba("El oído sigue el volumen de la fila, pero no el volumen general") {
        let m = mezcladorConOido(volumen: 0.1)
        m.sonar(viva(VozFija(0.4)), pista: 2, nivel: 0.5, fundido: 0.05)
        let (a, _) = mezclar(m, segundos: 1)
        try cerca(Double(a[a.count - 1]), 0.02, 1e-4)       // lo que sale: 0,4 por 0,5 de la fila por 0,1 del volumen
        for x in oir(m) { try cerca(Double(x), 0.2, 1e-4) }
        m.fijarNivel(pista: 2, 1, en: 0.01)
        _ = mezclar(m, segundos: 1)
        for x in oir(m) { try cerca(Double(x), 0.4, 1e-4) }
    }

    prueba("El oído suma las filas que acompañan y oye lo que va saliendo hasta que termina de salir") {
        let m = mezcladorConOido()
        m.sonar(viva(VozFija(0.1)), pista: 1, fundido: 0.05)
        m.sonar(viva(VozFija(0.2)), pista: 3, fundido: 0.05)
        _ = mezclar(m, segundos: 1)
        for x in oir(m) { try cerca(Double(x), 0.3, 1e-4) }
        m.callar(pista: 3, fundido: 0.5)
        _ = mezclar(m, segundos: 0.25)
        let mitad = oir(m)
        // A mitad de la salida, la fila que se va todavía se oye, pero menos.
        try esperar(mitad[cuantos - 1] > 0.12 && mitad[cuantos - 1] < 0.28, "a mitad de la salida va en \(mitad[cuantos - 1])")
        _ = mezclar(m, segundos: 1)
        for x in oir(m) { try cerca(Double(x), 0.1, 1e-4) }
    }

    prueba("El oído entrega los cuadros en orden, del más viejo al más nuevo, con bloques de cualquier tamaño") {
        for bloque in [512, 300, 2048, 77] {
            let m = mezcladorConOido()
            m.sonar(viva(VozCuenta()), pista: 1, fundido: 0.005)
            _ = mezclar(m, cuadros: 9_000, bloque: bloque)
            let x = oir(m)
            for i in 1..<cuantos {
                let salto = Double(x[i] - x[i - 1]) / Double(VozCuenta.paso)
                try esperar(abs(salto - 1) < 0.01, "con bloques de \(bloque), del cuadro \(i - 1) al \(i) hay \(salto)")
            }
            // Lo más nuevo que tiene es de hace un bloque, no más: lo publica al comenzar el bloque siguiente.
            let ultimoBloque = 9_000 % bloque == 0 ? bloque : 9_000 % bloque
            try cerca(Double(x[cuantos - 1] / VozCuenta.paso), Double(9_000 - ultimoBloque - 1), 1)
        }
    }

    prueba("La campana del final no entra al oído, y reiniciar lo deja en silencio") {
        let m = mezcladorConOido()
        m.tocar(viva(VozGolpe(muestra: muestraDePrueba(cuadros: Int(2 * f)) { _ in 0.5 })))
        let (a, _) = mezclar(m, segundos: 0.5)
        try esperar(abs(a[a.count - 1]) > 0.3, "la campana no sonó")
        try esperar(oir(m).allSatisfy { $0 == 0 }, "la campana se anotó en el oído")
        m.sonar(viva(VozFija(0.3)), pista: 1, fundido: 0.01)
        _ = mezclar(m, segundos: 0.5)
        try esperar(oir(m).contains { $0 > 0.2 })
        m.reiniciar()
        try esperar(oir(m).allSatisfy { $0 == 0 }, "quedó algo anotado después de reiniciar")
    }

    prueba("Sin pista apartada, el oído las escucha todas") {
        let m = Mezclador(frecuencia: f)
        m.fijarVolumen(1)
        m.sonar(viva(VozFija(0.2)), pista: 0, fundido: 0.01)
        _ = mezclar(m, segundos: 0.5)
        for x in oir(m) { try cerca(Double(x), 0.2, 1e-4) }
    }

    prueba("Dos hilos a la vez: leer el oído mientras se mezcla entrega siempre un tramo entero") {
        let m = mezcladorConOido()
        m.sonar(viva(VozCuenta()), pista: 1, fundido: 0.005)
        _ = mezclar(m, cuadros: 8_192, bloque: 512)
        let seguir = Compartido(true)
        let listo = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .userInteractive).async {
            while seguir.leer() { _ = mezclar(m, cuadros: 4_096, bloque: 256) }
            listo.signal()
        }
        var rotos = 0, lecturas = 0
        for _ in 0..<3_000 {
            let x = oir(m)
            lecturas += 1
            for i in 1..<cuantos {
                // La cuenta vuelve a cero cada 32.768 cuadros: ese salto es de la voz, no del oído.
                let salto = Double(x[i] - x[i - 1]) / Double(VozCuenta.paso)
                if abs(salto - 1) > 0.01 && abs(salto + 32_767) > 0.01 { rotos += 1 }
            }
        }
        seguir.cambiar { $0 = false }
        listo.wait()
        try igual(rotos, 0)
        try esperar(lecturas == 3_000)
    }

    // MARK: Lo que oye la Onda

    prueba("El silencio no mueve nada") {
        var oido = OidoOnda(frecuencia: f)
        escuchar(&oido, segundos: 2) { _ in [Float](repeating: 0, count: cuantos) }
        try igual(oido.nivel, 0)
        try igual(oido.lento, 0)
        try esperar(oido.bandas.count == 8 && oido.bandas.allSatisfy { $0 == 0 })
    }

    prueba("El nivel va de 0 a 1 entre −46 y −16 decibeles") {
        for (db, esperado) in [(-60.0, 0.0), (-46.0, 0.0), (-31.0, 0.5), (-23.5, 0.75), (-16.0, 1.0), (-6.0, 1.0)] {
            var oido = OidoOnda(frecuencia: f)
            escuchar(&oido, segundos: 4) { tono(1_000, db: db, desde: $0) }
            try cerca(oido.nivel, esperado, 0.01)
            try cerca(oido.lento, esperado, 0.02)
        }
    }

    prueba("El nivel sube al instante y baja con calma; el lento va detrás") {
        var oido = OidoOnda(frecuencia: f)
        escuchar(&oido, segundos: 0.15) { tono(600, db: -16, desde: $0) }
        try esperar(oido.nivel > 0.9, "a los 150 ms de un sonido fuerte va en \(oido.nivel)")
        try esperar(oido.lento < 0.3, "el lento ya va en \(oido.lento)")
        escuchar(&oido, segundos: 3) { tono(600, db: -16, desde: $0) }
        try esperar(oido.lento > 0.95)
        escuchar(&oido, segundos: 0.15) { _ in [Float](repeating: 0, count: cuantos) }
        try esperar(oido.nivel > 0.5 && oido.nivel < 0.7, "a los 150 ms de callar va en \(oido.nivel)")
        try esperar(oido.lento > 0.75)
    }

    prueba("Una banda que crece se aparta de su promedio, y las demás no") {
        // Un tono al medio de cada banda, todos igual de fuertes.
        let centros = (0..<8).map { (OidoOnda.bordes[$0] * OidoOnda.bordes[$0 + 1]).squareRoot() }
        func acorde(_ desde: Int, masEn banda: Int?) -> [Float] {
            var x = [Float](repeating: 0, count: cuantos)
            for (b, hz) in centros.enumerated() {
                let t = tono(hz, db: b == banda ? -22 : -34, desde: desde)
                for i in 0..<cuantos { x[i] += t[i] }
            }
            return x
        }
        var oido = OidoOnda(frecuencia: f)
        escuchar(&oido, segundos: 8) { acorde($0, masEn: nil) }
        try esperar(oido.bandas.allSatisfy { abs($0) < 0.08 }, "con un sonido parejo las bandas van en \(oido.bandas)")
        escuchar(&oido, segundos: 0.6) { acorde($0, masEn: 5) }
        try esperar(oido.bandas[5] > 0.8, "la banda que creció 12 dB va en \(oido.bandas[5])")
        for b in 0..<8 where b != 5 { try esperar(abs(oido.bandas[b]) < 0.2, "la banda \(b) se movió a \(oido.bandas[b])") }
        // Si el sonido se queda así, deja de ser novedad: el promedio lo alcanza.
        escuchar(&oido, segundos: 15) { acorde($0, masEn: 5) }
        try esperar(abs(oido.bandas[5]) < 0.1, "después de un rato sigue en \(oido.bandas[5])")
    }

    prueba("El fundido con que entra un sonido no se lee como un sonido que crece") {
        var oido = OidoOnda(frecuencia: f)
        var mayor = 0.0, desde = 0
        // Dos segundos y medio de entrada, como al empezar una pausa, y después parejo.
        for n in 0..<Int(6 / cuadro) {
            let t = Double(n) * cuadro
            let entrada = Float(sin(min(1, t / Fundido.entrada) * Double.pi / 2))
            let x = tono(700, db: -22, desde: desde).map { $0 * entrada }
            x.withUnsafeBufferPointer { oido.medir($0.baseAddress!, dt: cuadro) }
            desde += Int(f * cuadro)
            if t > 4.5 { mayor = max(mayor, oido.bandas.map(abs).max() ?? 0) }
        }
        try esperar(mayor < 0.1, "pasada la entrada, las bandas todavía llegan a \(mayor)")
    }

    prueba("Al callar, todo vuelve a cero y el promedio se olvida") {
        var oido = OidoOnda(frecuencia: f)
        escuchar(&oido, segundos: 3) { tono(900, db: -20, desde: $0) }
        try esperar(oido.nivel > 0.8)
        for _ in 0..<Int(3 / cuadro) { oido.callar(dt: cuadro) }
        try igual(oido.nivel, 0)
        try igual(oido.lento, 0)
        try esperar(oido.bandas.allSatisfy { abs($0) < 1e-3 })
        // El próximo sonido parte de un promedio nuevo: su entrada no se lee como un golpe.
        escuchar(&oido, segundos: 0.5) { tono(3_000, db: -20, desde: $0) }
        try esperar(oido.bandas.allSatisfy { abs($0) < 0.25 }, "al volver, las bandas van en \(oido.bandas)")
    }

    prueba("Lo que oye se lleva a como sonaría solo: el reparto de la mezcla no achica la onda") {
        try igual(Mezcla.raiz([]), 1)
        try igual(Mezcla.raiz([.agua]), 1)
        try cerca(Mezcla.raiz([.respirar, .agua]), 2.0.squareRoot(), 1e-12)
        for filas in [[Familia.respirar, .agua], [.respirar, .agua, .ruido, .tonos], Familia.allCases] {
            let reparto = Mezcla.reparto(filas)
            for fila in filas { try cerca((reparto[fila] ?? 0) * Mezcla.raiz(filas), Mezcla.peso(fila), 1e-12) }
        }
        // El mar con una guía suena a 0,707 de su nivel; con la ganancia, el oído lo mide como solo.
        var solo = OidoOnda(frecuencia: f), mezclado = OidoOnda(frecuencia: f)
        let parte = Float(Mezcla.reparto([.respirar, .agua])[.agua] ?? 0)
        escuchar(&solo, segundos: 3) { tono(500, db: -28, desde: $0) }
        escuchar(&mezclado, segundos: 3, ganancia: Mezcla.raiz([.respirar, .agua])) { tono(500, db: -28, desde: $0).map { $0 * parte } }
        try cerca(mezclado.nivel, solo.nivel, 1e-6)
        try esperar(solo.nivel > 0.55 && solo.nivel < 0.65)
    }

    // MARK: Cómo se mueve

    /// Corre el seguidor `segundos` y devuelve cómo queda. `momento` arma lo que pasa a cada instante.
    func correr(_ s: inout SeguidorOnda, desde: Double = 0, segundos: Double, _ momento: (Double) -> MomentoOnda,
                cada: ((SenalOnda, Double) -> Void)? = nil) -> SenalOnda {
        var ultima = s.senal
        for n in 1...max(1, Int((segundos / cuadro).rounded())) {
            let t = desde + Double(n) * cuadro
            ultima = s.paso(momento(t), dt: cuadro)
            cada?(ultima, t)
        }
        return ultima
    }
    func conMarea(_ t: Double) -> MomentoOnda { MomentoOnda(suena: true, guia: .marea, tiempoGuia: t) }

    prueba("En silencio es la marca quieta") {
        var s = SeguidorOnda()
        try igual(s.senal, .quieta)
        try igual(correr(&s, segundos: 2) { _ in MomentoOnda() }, .quieta)
        try esperar(SenalOnda.quieta.enReposo && !SenalOnda.quieta.viva)
        try igual(SenalOnda.quieta.amplitud, 1)
    }

    prueba("Con una guía, la onda se levanta al inhalar y se aquieta al exhalar") {
        var s = SeguidorOnda()
        // Marea: cuatro segundos hacia adentro y seis hacia afuera.
        let alEmpezar = correr(&s, segundos: 0.6, conMarea)
        try esperar(alEmpezar.viva && alEmpezar.amplitud < 0.2, "a los 0,6 s va en \(alEmpezar.amplitud)")
        // Mientras se inhala sube sin retroceder.
        var antes = alEmpezar.amplitud, retrocede: Double?
        _ = correr(&s, desde: 0.6, segundos: 3.3, conMarea) { senal, t in
            if t > 0.8 && senal.amplitud < antes - 1e-9 && retrocede == nil { retrocede = t }
            antes = senal.amplitud
        }
        try esperar(retrocede == nil, "a los \(retrocede ?? 0) s de inhalar, la onda baja")
        let llena = correr(&s, desde: 3.9, segundos: 0.2, conMarea)
        try esperar(llena.amplitud > 0.93, "con los pulmones llenos va en \(llena.amplitud)")
        let vacia = correr(&s, desde: 4.1, segundos: 5.9, conMarea)
        try esperar(vacia.amplitud < 0.1, "con los pulmones vacíos va en \(vacia.amplitud)")
        // Nunca queda del todo plana mientras suena.
        try esperar(vacia.amplitud >= SeguidorOnda.fondo * 0.95)
        // Y a la vuelta siguiente, lo mismo.
        try esperar(correr(&s, desde: 10, segundos: 4.1, conMarea).amplitud > 0.93)
    }

    prueba("La onda viaja hacia el punto mientras suena, y su comienzo queda sujeto al centro") {
        var s = SeguidorOnda()
        let uno = correr(&s, segundos: 1, conMarea)
        try cerca(uno.fase, 2 * Double.pi * SeguidorOnda.viaje, 1e-9)
        try cerca(uno.reloj, 1, 1e-9)
        try esperar(uno.ancla > 0.99)
        let muchos = correr(&s, desde: 1, segundos: 60, conMarea)
        try esperar(muchos.fase >= 0 && muchos.fase < 2 * Double.pi, "la fase se fue a \(muchos.fase)")
    }

    prueba("El punto late con cada nota de la guía, y cada nota suelta un aro que dura lo que dice") {
        // Antes de la primera nota no hay latido.
        try esperar(SeguidorOnda.notas(de: .marea, en: -0.1).notas.isEmpty)
        try igual(SeguidorOnda.notas(de: .marea, en: -0.1).golpe, 0)
        for guia in [Guia.marea, .suspiro, .caja] {
            let tope = Double(guia.notas.map(\.fuerza).max() ?? 1)
            for nota in guia.notas {
                // Tres centésimas después de cada nota, en la primera vuelta y en la cuarta.
                for vuelta in [0.0, 3.0] {
                    let t = vuelta * guia.patron.ciclo + nota.segundo
                    let despues = SeguidorOnda.notas(de: guia, en: t + 0.03)
                    let fuerza = Double(nota.fuerza) / tope
                    try esperar(despues.golpe > 0.85 * fuerza && despues.golpe <= fuerza + 1e-9,
                                "tras la nota del segundo \(nota.segundo), el latido va en \(despues.golpe) de \(fuerza)")
                    try esperar(despues.notas.contains { abs($0.edad - 0.03) < 1e-9 && abs($0.fuerza - fuerza) < 1e-9 })
                }
            }
            for (notas, golpe) in stride(from: 0.0, to: guia.patron.ciclo * 2, by: 0.01).map({ SeguidorOnda.notas(de: guia, en: $0) }) {
                try esperar(golpe >= 0 && golpe <= 1)
                try esperar(notas.allSatisfy { $0.edad >= 0 && $0.edad < SeguidorOnda.aro && $0.fuerza > 0 && $0.fuerza <= 1 })
            }
        }
        // Medio segundo después de una nota, sin otra encima, el latido ya casi no se ve.
        try esperar(SeguidorOnda.notas(de: .suspiro, en: 8.5).golpe < 0.2)
        // En la pausa del final de Suspiro no suena ninguna: pasado el aro de la última, no queda nada.
        try esperar(SeguidorOnda.notas(de: .suspiro, en: 9.95).notas.isEmpty)
        // La nota del final de una vuelta sigue soltando su aro al comenzar la siguiente.
        let alDarLaVuelta = SeguidorOnda.notas(de: .marea, en: 10.2)
        try esperar(alDarLaVuelta.notas.contains { abs($0.edad - 0.2) < 1e-9 } && alDarLaVuelta.notas.contains { abs($0.edad - 1.2) < 1e-9 })
        var s = SeguidorOnda()
        let senal = correr(&s, segundos: 2.05, conMarea)
        try esperar(senal.golpe > 0.6 && !senal.notas.isEmpty)
    }

    prueba("Sin guía, la onda sigue el nivel de lo que suena y lo que acompaña le riza el trazo") {
        var s = SeguidorOnda()
        let bandas = [Double](repeating: 0.5, count: 8)
        let bajo = correr(&s, segundos: 3) { _ in MomentoOnda(suena: true, nivel: 0.05, lento: 0, bandas: bandas) }
        try cerca(bajo.amplitud, SeguidorOnda.fondo + (1 - SeguidorOnda.fondo) * 0.12, 1e-3)
        let alto = correr(&s, segundos: 3) { _ in MomentoOnda(suena: true, nivel: 0.9, lento: 1, bandas: bandas) }
        try cerca(alto.amplitud, SeguidorOnda.fondo + (1 - SeguidorOnda.fondo) * 0.92, 1e-3)
        try igual(alto.nivel, 0.9)
        try igual(alto.bandas, bandas)
        try esperar(alto.notas.isEmpty && alto.golpe == 0)
        // Con casi nada sonando no hay rizo.
        try igual(correr(&s, segundos: 0.1) { _ in MomentoOnda(suena: true, nivel: 0.001, bandas: bandas) }.bandas, [])
    }

    /// La altura de la línea en 400 lugares de su largo. Con rizo o sin él la línea tiene distintos tramos:
    /// así se pueden comparar igual.
    func alturas(_ senal: SenalOnda, icono: Bool) -> [Double] {
        let p = puntos(de: DibujoOnda.figura(senal, icono: icono).trazo)
        let forma = DibujoMarca.formaBarra
        var i = 1
        return (0...400).map { n in
            let x = forma.desde + (forma.hasta - forma.desde) * CGFloat(n) / 400
            while i < p.count - 1 && p[i].x < x { i += 1 }
            let a = p[i - 1], b = p[i]
            let u = b.x > a.x ? max(0, min(1, (x - a.x) / (b.x - a.x))) : 0
            return Double(a.y + (b.y - a.y) * u)
        }
    }
    /// Cuánto se mueve el dibujo de un instante al siguiente: lo más que cambia la altura de un lugar de la línea.
    func mayorSalto(_ a: SenalOnda, _ b: SenalOnda, icono: Bool) -> Double {
        zip(alturas(a, icono: icono), alturas(b, icono: icono)).map { abs($0 - $1) }.max() ?? 0
    }

    prueba("Al parar, la onda se aplana, vuelve a levantarse como la marca y queda quieta") {
        var s = SeguidorOnda()
        _ = correr(&s, segundos: 3.5, conMarea)
        try esperar(s.senal.amplitud > 0.8 && s.senal.viva)
        var vioLaLinea = false, segundosViva = 0.0
        let fin = correr(&s, segundos: 3, { _ in MomentoOnda() }) { senal, t in
            if senal.viva { segundosViva = t }
            if senal.amplitud < 0.02 { vioLaLinea = true }
        }
        try esperar(vioLaLinea, "nunca llegó a ser una línea")
        try esperar(segundosViva > 0.2 && segundosViva < 0.6, "siguió viva \(segundosViva) s")
        try igual(fin, .quieta)
        try esperar(fin.enReposo)
    }

    prueba("De un cuadro al siguiente el dibujo nunca salta: al empezar, al sonar, al parar y al volver a empezar") {
        for icono in [false, true] {
            var s = SeguidorOnda()
            var antes = s.senal, peor = 0.0, cuando = 0.0
            let bandas = (0..<8).map { 0.8 * sin(Double($0)) }
            func mirar(_ senal: SenalOnda, _ t: Double) {
                let salto = mayorSalto(antes, senal, icono: icono)
                if salto > peor { peor = salto; cuando = t }
                antes = senal
            }
            // El nivel de lo que acompaña entra y sale de a poco, como lo entrega el oído.
            func nivel(_ t: Double) -> Double {
                if t < 20 { return 0.8 * min(1, t / 0.3) }
                if t < 20.5 { return 0.8 * exp(-(t - 20) / 0.25) }
                if t < 26.5 { return 0.8 - (0.8 - 0.8 * exp(-2)) * exp(-(t - 20.5) / 0.05) }
                return 0.8 * exp(-(t - 26.5) / 0.25)
            }
            let conMar: (Double) -> MomentoOnda = {
                MomentoOnda(suena: true, guia: .caja, tiempoGuia: $0 - 0.25, nivel: nivel($0), lento: 0.6, bandas: bandas)
            }
            let callando: (Double) -> MomentoOnda = { MomentoOnda(nivel: nivel($0), bandas: bandas) }
            _ = correr(&s, segundos: 20, conMar, cada: mirar)
            _ = correr(&s, desde: 20, segundos: 0.5, callando, cada: mirar)
            // Vuelve a sonar cuando todavía no terminaba de aquietarse, y después para del todo.
            _ = correr(&s, desde: 20.5, segundos: 6, conMar, cada: mirar)
            _ = correr(&s, desde: 26.5, segundos: 4, callando, cada: mirar)
            try igual(s.senal, .quieta)
            // La caja mide 16 de alto: menos de una unidad por cuadro es un movimiento seguido, no un salto.
            try esperar(peor < 1, "\(icono ? "en la barra" : "en la ventanita"), a los \(cuando) s el dibujo salta \(peor)")
        }
    }

    prueba("Con el movimiento reducido la onda no viaja, no late ni se riza, pero sigue la respiración") {
        var s = SeguidorOnda()
        let bandas = [Double](repeating: 1, count: 8)
        func quieto(_ t: Double) -> MomentoOnda {
            MomentoOnda(suena: true, guia: .marea, tiempoGuia: t, nivel: 1, lento: 1, bandas: bandas, sinMovimiento: true)
        }
        var amplitudes: [Double] = []
        _ = correr(&s, segundos: 10, quieto) { senal, _ in
            amplitudes.append(senal.amplitud)
            if senal.fase != 0 || senal.reloj != 0 || senal.golpe != 0 || !senal.notas.isEmpty || !senal.bandas.isEmpty || senal.nivel != 0 {
                amplitudes.append(-1)
            }
        }
        try esperar(!amplitudes.contains(-1), "algo se movió con el movimiento reducido")
        try esperar((amplitudes.max() ?? 0) > 0.93 && (amplitudes.last ?? 1) < 0.1)
    }

    // MARK: Qué se dibuja

    prueba("Quieta, la Onda es el dibujo de la marca, punto por punto") {
        for icono in [true, false] {
            let figura = DibujoOnda.figura(.quieta, icono: icono)
            let mios = puntos(de: figura.trazo), marca = puntos(de: DibujoMarca.ondaBarra())
            try igual(mios.count, marca.count)
            for (a, b) in zip(mios, marca) {
                try esperar(abs(a.x - b.x) < 1e-9 && abs(a.y - b.y) < 1e-9, "\(a) no es \(b)")
            }
            try igual(figura.punto.centro, DibujoMarca.puntoBarra.centro)
            try esperar(figura.aros.isEmpty)
        }
        try igual(DibujoOnda.figura(.quieta, icono: true).punto.radio, DibujoMarca.puntoBarra.radio)
        try igual(DibujoOnda.figura(.quieta, icono: false).punto.radio, DibujoOnda.radioPunto)
    }

    prueba("Viaje lo que viaje, la onda parte del centro y llega quieta al punto") {
        let forma = DibujoMarca.formaBarra
        for fase in stride(from: 0.0, to: 2 * Double.pi, by: 0.37) {
            for amplitud in [0.06, 0.5, 1.0] {
                let senal = SenalOnda(viva: true, amplitud: amplitud, fase: fase, ancla: 1, reloj: 12)
                let p = puntos(de: DibujoOnda.figura(senal, icono: false).trazo)
                try igual(p[0], CGPoint(x: forma.desde, y: forma.centro))
                try esperar(abs(p[p.count - 2].y - forma.centro) < 1e-9 && abs(p[p.count - 2].x - forma.quieta) < 1e-9)
                try igual(p[p.count - 1], CGPoint(x: forma.hasta, y: forma.centro))
                // Cerca del comienzo todavía no se aparta del centro: no hay un quiebre al partir.
                try esperar(abs(p[1].y - forma.centro) < 0.6, "el primer tramo ya va en \(p[1].y)")
                // Y avanza siempre hacia el punto.
                for i in 1..<p.count { try esperar(p[i].x > p[i - 1].x) }
            }
        }
    }

    prueba("Lo que acompaña riza el trazo: más fuerte, más rizo; en los extremos y en la barra, ninguno") {
        let bandas = [0.9, -0.4, 0.2, 1, 0, 0.6, -1, 0.3]
        let senal = SenalOnda(viva: true, amplitud: 0.4, fase: 1, ancla: 1, reloj: 7.3, nivel: 0.5, bandas: bandas)
        try igual(DibujoOnda.rizo(senal, en: 0), 0)
        try cerca(DibujoOnda.rizo(senal, en: 1), 0, 1e-12)
        var doble = senal
        doble.nivel = 1
        var mayor = 0.0
        for x in stride(from: 0.02, to: 1, by: 0.02) {
            try cerca(DibujoOnda.rizo(doble, en: x), 2 * DibujoOnda.rizo(senal, en: x), 1e-12)
            mayor = max(mayor, abs(DibujoOnda.rizo(doble, en: x)))
        }
        try esperar(mayor > 0.1 && mayor < 0.8, "el rizo más grande mide \(mayor) de una caja de 16")
        var sinBandas = senal
        sinBandas.bandas = []
        try igual(DibujoOnda.rizo(sinBandas, en: 0.4), 0)
        // En la barra, el trazo es el mismo con rizo o sin él.
        let conRizo = puntos(de: DibujoOnda.figura(senal, icono: true).trazo)
        try igual(conRizo, puntos(de: DibujoOnda.figura(sinBandas, icono: true).trazo))
        // En la ventanita, la línea del final también se riza: lleva más tramos.
        try esperar(puntos(de: DibujoOnda.figura(senal, icono: false).trazo).count > conRizo.count)
    }

    prueba("Con todo al máximo, el dibujo no se sale de su caja") {
        let caja = DibujoMarca.cajaBarra
        for icono in [true, false] {
            for reloj in stride(from: 0.0, to: 30, by: 0.173) {
                let bandas = (0..<8).map { _ in 1.0 }
                let senal = SenalOnda(viva: true, amplitud: 1, fase: reloj * 1.38, ancla: 1, reloj: reloj, golpe: 1,
                                      notas: [NotaViva(edad: 1.29, fuerza: 1)], nivel: 1, bandas: bandas)
                let figura = DibujoOnda.figura(senal, icono: icono)
                // En la barra no hay aire alrededor: la línea entera, con su grosor, tiene que caber.
                let medio = icono ? DibujoMarca.trazoBarra / 2 : 0
                for p in puntos(de: figura.trazo) {
                    try esperar(p.y - medio >= 0 && p.y + medio <= caja.height, "la línea llega a \(p.y)")
                    try esperar(p.x - medio >= 0 && p.x + medio <= caja.width)
                }
                let afuera = figura.punto.centro.x + max(figura.punto.radio, figura.aros.map(\.radio).max() ?? 0)
                // En la ventanita el dibujo va al 90 % de su lugar: le sobra un 5 % de la caja a cada lado.
                try esperar(afuera <= caja.width * (icono ? 1 : 1.05), "el punto y sus aros llegan a \(afuera)")
            }
        }
    }

    prueba("Los aros nacen junto al punto, crecen y se apagan; el punto late un cuarto más en la barra") {
        func aro(_ edad: Double, _ fuerza: Double) -> DibujoOnda.Aro? {
            DibujoOnda.figura(SenalOnda(viva: true, notas: [NotaViva(edad: edad, fuerza: fuerza)]), icono: false).aros.first
        }
        guard let nace = aro(0, 1), let medio = aro(0.65, 1), let muere = aro(1.29, 1), let suave = aro(0, 0.5) else {
            throw Falla(description: "una nota recién sonada no soltó su aro")
        }
        try cerca(Double(nace.radio), 1.75, 1e-9)
        try cerca(Double(nace.opacidad), 0.55, 1e-9)
        try esperar(medio.radio > nace.radio && muere.radio > medio.radio && muere.radio < 3.46)
        try esperar(medio.opacidad < nace.opacidad && muere.opacidad < 0.001)
        try cerca(Double(suave.opacidad), 0.275, 1e-9)
        try esperar(aro(1.3, 1) == nil && aro(5, 1) == nil)
        // El aro nace por fuera del punto, también cuando el punto está en lo más alto de su latido.
        let latiendo = DibujoOnda.figura(SenalOnda(viva: true, golpe: 1, notas: [NotaViva(edad: 0, fuerza: 1)]), icono: false)
        try esperar(latiendo.punto.radio <= latiendo.aros[0].radio, "el punto (\(latiendo.punto.radio)) tapa su aro")
        try cerca(Double(latiendo.punto.radio), Double(DibujoOnda.radioPunto) * 1.34, 1e-9)
        let enLaBarra = DibujoOnda.figura(SenalOnda(viva: true, golpe: 1, notas: [NotaViva(edad: 0, fuerza: 1)]), icono: true)
        try cerca(Double(enLaBarra.punto.radio), Double(DibujoMarca.puntoBarra.radio) * 1.26, 1e-9)
        try esperar(enLaBarra.aros.isEmpty, "en la barra no van aros")
        // Y cabe en la caja de la barra.
        try esperar(enLaBarra.punto.centro.x + enLaBarra.punto.radio <= DibujoMarca.cajaBarra.width)
    }

    prueba("El ícono sabe cuánto cambió su dibujo: quieto no cambia, y viajando cambia más cuanto más alta va la onda") {
        let llena = SenalOnda(viva: true, amplitud: 1, fase: 1, ancla: 1, reloj: 3)
        try igual(DibujoOnda.cambioEnLaBarra(de: llena, a: llena), 0)
        try igual(DibujoOnda.cambioEnLaBarra(de: .quieta, a: .quieta), 0)
        // Un cuarto de segundo de viaje.
        func viajada(_ s: SenalOnda) -> SenalOnda {
            var otra = s
            otra.fase += 0.25 * 2 * Double.pi * SeguidorOnda.viaje
            otra.reloj += 0.25
            return otra
        }
        let conLaOndaLlena = DibujoOnda.cambioEnLaBarra(de: llena, a: viajada(llena))
        try esperar(conLaOndaLlena > 1 && conLaOndaLlena < 3, "con la onda llena cambia \(conLaOndaLlena)")
        var baja = llena
        baja.amplitud = SeguidorOnda.fondo
        try cerca(DibujoOnda.cambioEnLaBarra(de: baja, a: viajada(baja)), conLaOndaLlena * SeguidorOnda.fondo, 1e-9)
        // Lo que acompaña no se dibuja en la barra: no cuenta como cambio.
        var rizada = llena
        rizada.nivel = 1
        rizada.bandas = [Double](repeating: 1, count: 8)
        try igual(DibujoOnda.cambioEnLaBarra(de: llena, a: rizada), 0)
        // Un latido entero del punto es un cambio que se ve; una respiración entera, mucho más.
        var latiendo = llena
        latiendo.golpe = 1
        try cerca(DibujoOnda.cambioEnLaBarra(de: llena, a: latiendo), Double(DibujoMarca.puntoBarra.radio) * 0.26, 1e-9)
        var plana = llena
        plana.amplitud = 0
        try esperar(DibujoOnda.cambioEnLaBarra(de: llena, a: plana) > 4)
        // Es lo mismo de ida que de vuelta.
        try igual(DibujoOnda.cambioEnLaBarra(de: plana, a: llena), DibujoOnda.cambioEnLaBarra(de: llena, a: plana))
    }

    prueba("El dibujo va centrado en su lugar: en la barra lo ocupa entero y en la ventanita deja aire") {
        let barra = CGRect(x: 0, y: 0, width: 20, height: 16)
        try cerca(Double(DibujoOnda.escala(en: barra, icono: true)), 20.0 / 24, 1e-12)
        try cerca(Double(DibujoOnda.grosor(escala: DibujoOnda.escala(en: barra, icono: true), icono: true)), 1.25, 1e-12)
        let lienzo = CGRect(x: 14, y: 32, width: 148, height: 132)
        let k = DibujoOnda.escala(en: lienzo, icono: false)
        try cerca(Double(k), 148.0 / 24 * 0.9, 1e-12)
        try esperar(DibujoMarca.cajaBarra.height * k < lienzo.height)
        let grosor = DibujoOnda.grosor(escala: k, icono: false)
        try esperar(grosor > 3 && grosor < 3.6, "en la ventanita la línea mide \(grosor) pt")
        // En un lienzo muy chico la línea no baja de un punto y medio.
        try igual(DibujoOnda.grosor(escala: 0.5, icono: false), 1.5)
    }

    // MARK: Dónde vive

    prueba("La ventanita parte abajo a la derecha, y se queda donde la dejaron mientras se vea") {
        let lado = CGSize(width: 176, height: 176)
        let principal = CGRect(x: 0, y: 70, width: 1_920, height: 985)          // sin el Dock ni la barra
        let otra = CGRect(x: 1_920, y: 0, width: 1_280, height: 1_000)
        let porDefecto = CGPoint(x: 1_920 - 20 - 176, y: 90)
        try igual(ubicarOnda(guardado: nil, pantallas: [principal, otra], principal: principal, tamano: lado), porDefecto)
        let elegido = CGPoint(x: 2_400, y: 500)
        try igual(ubicarOnda(guardado: elegido, pantallas: [principal, otra], principal: principal, tamano: lado), elegido)
        // Se desenchufó la pantalla donde estaba: vuelve a su lugar de siempre.
        try igual(ubicarOnda(guardado: elegido, pantallas: [principal], principal: principal, tamano: lado), porDefecto)
        // Asomada por el borde, con más de la mitad a la vista, se queda; con menos, no.
        let asomada = CGPoint(x: 1_920 - 100, y: 300)
        try igual(ubicarOnda(guardado: asomada, pantallas: [principal], principal: principal, tamano: lado), asomada)
        let casiAfuera = CGPoint(x: 1_920 - 60, y: 300)
        try igual(ubicarOnda(guardado: casiAfuera, pantallas: [principal], principal: principal, tamano: lado), porDefecto)
        // Un lugar guardado que no es un número no sirve.
        try igual(ubicarOnda(guardado: CGPoint(x: Double.nan, y: 0), pantallas: [principal], principal: principal, tamano: lado), porDefecto)
        // En una pantalla más chica que la ventanita queda adentro igual, desde su esquina.
        let minima = CGRect(x: 10, y: 10, width: 100, height: 100)
        try igual(ubicarOnda(guardado: nil, pantallas: [minima], principal: minima, tamano: lado), CGPoint(x: 10, y: 10))
    }

    // MARK: En "La ciencia"

    prueba("La tira de la onda en la figura de respirar es lo que hace el seguidor de la app") {
        for (guia, cuantos) in [(Guia.marea, 10), (Guia.suspiro, 10), (Guia.caja, 8)] {
            let patron = guia.patron
            // El ancho del dibujo en la ventana a su tamaño de siempre.
            let cuadros = Figuras.cuadrosOnda(patron, ancho: 496)
            try igual(cuadros, cuantos)
            let tira = Figuras.tiraOnda(patron, cuadros: cuadros)
            try igual(tira.count, cuadros)
            // Lo que hace el seguidor con esa guía, desde su primera nota, visto en esos mismos segundos.
            var seguidor = SeguidorOnda()
            let dt = 1.0 / 240
            var t = 0.0
            for (i, cuadro) in tira.enumerated() {
                try cerca(cuadro.segundo, patron.ciclo * (Double(i) + 0.5) / Double(cuadros), 1e-9)
                var real = SenalOnda.quieta
                while t < cuadro.segundo - dt / 2 {
                    t += dt
                    real = seguidor.paso(MomentoOnda(suena: true, guia: guia, tiempoGuia: t), dt: dt)
                }
                // El alto va apenas atrasado en el seguidor, que no salta; el viaje es el mismo.
                try esperar(abs(cuadro.senal.amplitud - real.amplitud) < 0.1,
                            "\(guia.archivo), segundo \(cuadro.segundo): \(cuadro.senal.amplitud) y \(real.amplitud)")
                try cerca(cos(cuadro.senal.fase), cos(real.fase), 1e-6)
                try cerca(sin(cuadro.senal.fase), sin(real.fase), 1e-6)
                try esperar(cuadro.senal.viva && cuadro.senal.ancla == 1 && cuadro.senal.golpe == 0 && cuadro.senal.bandas.isEmpty)
            }
            // Parte baja, llega arriba con el aire adentro y termina baja.
            let altos = tira.map(\.senal.amplitud)
            try esperar(altos[0] < 0.3 && altos[altos.count - 1] < 0.2 && (altos.max() ?? 0) > 0.9, "\(guia.archivo): \(altos)")
            let cima = altos.firstIndex(of: altos.max() ?? 0) ?? 0
            try esperar(patron.estado(en: tira[cima].segundo).lleno > 0.9)
        }
    }

    prueba("La tira muestra un dibujo por segundo si caben, y menos en una ventana angosta") {
        let marea = Guia.marea.patron, caja = Guia.caja.patron
        try igual(Figuras.cuadrosOnda(marea, ancho: 496), 10)
        // La ventana en su ancho mínimo todavía los muestra todos.
        try igual(Figuras.cuadrosOnda(marea, ancho: 436), 10)
        try igual(Figuras.cuadrosOnda(marea, ancho: 300), 5)
        try igual(Figuras.cuadrosOnda(caja, ancho: 436), 8)
        try igual(Figuras.cuadrosOnda(marea, ancho: 0), 0)
        try esperar(Figuras.tiraOnda(marea, cuadros: 0).isEmpty)
        for ancho in stride(from: 60.0, through: 900, by: 37) {
            for patron in [marea, caja, Guia.suspiro.patron] {
                let n = Figuras.cuadrosOnda(patron, ancho: ancho)
                try esperar(n >= 1 && Double(n) <= patron.ciclo)
                try esperar(n == 1 || ancho / Double(n) >= Figuras.anchoCuadroOnda, "\(n) dibujos en \(ancho) puntos")
            }
        }
    }

    prueba("Los movimientos que dibuja la guía muestran lo que dicen") {
        let m = Figuras.movimientosOnda
        try igual(m.count, Catalogo.movimientosOnda.count)
        try igual(m.count, 3)
        // Inhalas: la onda arriba, sin latido que distraiga.
        try esperar(m[0].amplitud > 0.9 && m[0].golpe == 0 && m[0].notas.isEmpty)
        // Exhalas: casi una línea.
        try esperar(m[1].amplitud < 0.15 && m[1].golpe == 0 && m[1].notas.isEmpty)
        // Suena una nota: el punto crecido y su aro recién salido.
        try esperar(m[2].golpe > 0.6 && m[2].notas.contains { $0.edad < 0.2 })
        try esperar(DibujoOnda.figura(m[2], icono: false).punto.radio > DibujoOnda.figura(m[0], icono: false).punto.radio * 1.2)
        try esperar(!DibujoOnda.figura(m[2], icono: false).aros.isEmpty && DibujoOnda.figura(m[0], icono: false).aros.isEmpty)
        // Ninguno lleva rizo: quieto y a ese tamaño no se alcanza a ver, y lo dice el texto.
        for s in m { try esperar(s.viva && s.nivel == 0 && s.bandas.isEmpty) }
        try esperar(Catalogo.notaOnda.contains("riza"))
    }
}
