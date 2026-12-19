import Foundation

// El mezclador no retiene las voces (en la app las guarda el motor): aquí cada voz pasa por `viva(_:)`,
// que la mantiene hasta que la prueba termina.

func pruebasMezclador() {
    print("\nMezclador")
    let f = frecuenciaDePrueba

    /// Un mezclador con el volumen ya asentado en 1. El volumen parte de 0 y sube suave: aquí no es lo que se mide.
    func mezcladorListo() -> Mezclador {
        let m = Mezclador(frecuencia: f)
        m.fijarVolumen(1)
        _ = mezclar(m, segundos: 1.5)
        return m
    }

    /// Una campana de prueba: un valor fijo durante `segundos`.
    func campanaDePrueba(_ valor: Double, segundos: Double) -> VozGolpe {
        viva(VozGolpe(muestra: muestraDePrueba(cuadros: Int(segundos * f)) { _ in valor }))
    }

    prueba("Empieza callado y en silencio") {
        let m = Mezclador(frecuencia: f)
        try esperar(m.callado)
        let (a, b) = mezclar(m, segundos: 0.1)
        try esperar(a.allSatisfy { $0 == 0 } && b.allSatisfy { $0 == 0 })
    }

    prueba("Una voz entra con su fundido y llega a pleno") {
        let m = mezcladorListo()
        let voz = viva(VozFija(0.5))
        m.sonar(voz, fundido: 1)
        try esperar(!m.callado)
        let (a, _) = mezclar(m, segundos: 1.5)
        try esperar(abs(a[0]) < 0.005, "arranca en \(a[0])")
        // A mitad del fundido, igual potencia: sen(45°).
        try cerca(Double(a[Int(0.5 * f)]), 0.5 * 0.7071, 0.01)
        try cerca(Double(a[a.count - 1]), 0.5, 0.0001)
        // Sube sin retroceder.
        for i in stride(from: 512, to: Int(1.0 * f), by: 512) { try esperar(a[i] >= a[i - 512] - 1e-4) }
    }

    prueba("El paso de una voz a otra conserva la potencia") {
        let m = mezcladorListo()
        let una = viva(VozFija(0.5, 0)), otra = viva(VozFija(0, 0.5))      // una en cada lado, para medirlas por separado
        m.sonar(una, fundido: 0.2)
        _ = mezclar(m, segundos: 1)
        m.sonar(otra, fundido: 1)
        let (a, b) = mezclar(m, segundos: 1.2)
        for i in stride(from: 0, to: a.count, by: 100) {
            let potencia = Double(a[i] * a[i] + b[i] * b[i]) / 0.25
            try esperar(abs(potencia - 1) < 0.01, "potencia \(potencia) en el cuadro \(i)")
        }
        try esperar(a[a.count - 1] < 0.0005 && b[b.count - 1] > 0.4995)
    }

    prueba("Una voz que trae su propio comienzo entra de inmediato; lo que sonaba sale con su fundido") {
        let m = mezcladorListo()
        let fondo = viva(VozFija(0.5, 0)), golpes = viva(VozFija(0, 0.5, entraSola: true))
        m.sonar(fondo, fundido: 0.05)
        _ = mezclar(m, segundos: 0.5)
        m.sonar(golpes, fundido: 1)
        let (a, b) = mezclar(m, segundos: 0.1)
        try esperar(b[Int(0.03 * f)] > 0.4995, "a los 30 ms la voz nueva va en \(b[Int(0.03 * f)])")
        // No entra de golpe: sube en unos milisegundos.
        var mayor: Float = 0
        for i in 1..<b.count { mayor = max(mayor, abs(b[i] - b[i - 1])) }
        try esperar(mayor < 0.01, "salto de \(mayor)")
        // La que sale sigue su fundido de 1 s: a la décima de segundo va en sen(81°).
        try cerca(Double(a[a.count - 1]), 0.5 * 0.9877, 0.005)
    }

    prueba("El primer toque de un cuenco suena a pleno aunque el fundido de entrada sea largo") {
        let m = mezcladorListo()
        let muestra = muestraDePrueba(cuadros: Int(1.0 * f)) { _ in 0.5 }
        let golpes = viva(VozGolpes(muestra: muestra, cadaMinimo: 10, cadaMaximo: 12, frecuencia: f, semilla: 3))
        m.sonar(golpes, fundido: Fundido.entrada)
        let (a, _) = mezclar(m, segundos: 1)
        // El primer toque llega a los 0,25 s con fuerza entre 0,62 y 1: con el fundido de entrada encima iría en menos de 0,1.
        let v = a[Int(0.3 * f)]
        try esperar(v >= 0.31 - 0.001 && v <= 0.5 + 0.001, "el primer toque va en \(v)")
    }

    prueba("Callar lleva al silencio y suelta la voz") {
        let m = mezcladorListo()
        let voz = viva(VozFija(0.5))
        m.sonar(voz, fundido: 0.1)
        _ = mezclar(m, segundos: 0.5)
        try esperar(m.usa(voz) && !m.callado)
        m.callar(fundido: 0.5)
        let (a, _) = mezclar(m, segundos: 0.25)
        try cerca(Double(a[a.count - 1]), 0.5 * 0.7071, 0.015)      // a mitad de la salida
        try esperar(m.usa(voz) && !m.callado)
        let (b, _) = mezclar(m, segundos: 0.5)
        try esperar(b[b.count - 1] == 0)
        try esperar(!m.usa(voz), "sigue usando la voz")
        try esperar(m.callado, "no avisa que calló")
    }

    prueba("Cuando ya calló, a la voz no se le piden más cuadros") {
        let m = mezcladorListo()
        let voz = viva(VozFija(0.5))
        m.sonar(voz, fundido: 0.05)
        _ = mezclar(m, segundos: 0.2)
        m.callar(fundido: 0.05)
        _ = mezclar(m, segundos: 0.3)
        let antes = voz.pedidos
        _ = mezclar(m, segundos: 0.3)
        try igual(voz.pedidos, antes)
    }

    prueba("Una voz pedida que el hilo de audio todavía no vio queda protegida") {
        let m = Mezclador(frecuencia: f)
        let una = viva(VozFija(0.8)), otra = viva(VozFija(0.5))
        m.sonar(una, fundido: 1)
        try esperar(m.usa(una))
        // Se pide otra antes de que el hilo de audio pase: la primera nunca llegó a sonar y se puede soltar.
        m.sonar(otra, fundido: 1)
        try esperar(!m.usa(una))
        try esperar(m.usa(otra))
        m.fijarVolumen(1)
        let (a, _) = mezclar(m, segundos: 1.5)
        try cerca(Double(a[a.count - 1]), 0.5, 0.005)
        try igual(una.pedidos, 0)
    }

    prueba("Varios cambios seguidos terminan en la última voz y sueltan las demás") {
        let m = mezcladorListo()
        let voces = (1...6).map { viva(VozFija(Float($0) / 10)) }
        var mayor: Float = 0
        for v in voces {
            m.sonar(v, fundido: 0.5)
            let (a, _) = mezclar(m, segundos: 0.05)           // mucho menos que el fundido: se apilan saliendo
            mayor = max(mayor, a.max() ?? 0)
        }
        let (a, _) = mezclar(m, segundos: 1.5)
        try cerca(Double(a[a.count - 1]), 0.6, 0.005)
        for v in voces.dropLast() { try esperar(!m.usa(v), "no soltó una voz que ya salió") }
        try esperar(m.usa(voces[5]))
        // Mientras se apilan, el nivel nunca se dispara.
        try esperar(max(mayor, a.max() ?? 0) < 1.0)
    }

    prueba("El volumen cambia suave y llega a su meta") {
        let m = mezcladorListo()
        m.sonar(viva(VozFija(0.8)), fundido: 0.05)
        let (antes, _) = mezclar(m, segundos: 1)
        try cerca(Double(antes[antes.count - 1]), 0.8, 0.0001)
        m.fijarVolumen(0.25)
        let (a, _) = mezclar(m, segundos: 1)
        var mayor: Float = 0
        for i in 1..<a.count { mayor = max(mayor, abs(a[i] - a[i - 1])) }
        try esperar(mayor < 0.001, "salto de \(mayor)")
        try cerca(Double(a[a.count - 1]), 0.8 * 0.25, 0.001)
        // A los 80 ms ya recorrió cerca del 63 % del camino.
        try cerca(Double(a[Int(0.08 * f)]), 0.8 * (1 - 0.75 * 0.632), 0.04)
        // Desde cero también sube suave: el volumen no entra de golpe al empezar.
        let nuevo = Mezclador(frecuencia: f)
        nuevo.fijarVolumen(1)
        nuevo.sonar(viva(VozFija(0.8, 0.8, entraSola: true)), fundido: 0.05)
        let (b, _) = mezclar(nuevo, segundos: 1.5)
        try esperar(abs(b[0]) < 0.001)
        try cerca(Double(b[Int(0.08 * f)]), 0.8 * 0.632, 0.04)
        try cerca(Double(b[b.count - 1]), 0.8, 0.0001)
    }

    prueba("La campana suena encima, sigue al volumen y callar no la corta") {
        let m = Mezclador(frecuencia: f)
        m.fijarVolumen(0.5)
        let fondo = viva(VozFija(0.2))
        m.sonar(fondo, fundido: 0.05)
        _ = mezclar(m, segundos: 0.5)
        let campana = campanaDePrueba(0.4, segundos: 1)
        m.tocar(campana)
        try esperar(m.usa(campana))
        let (a, _) = mezclar(m, segundos: 0.2)
        try cerca(Double(a[a.count - 1]), (0.2 + 0.4) * 0.5, 0.005)
        m.callar(fundido: 0.1)
        let (b, _) = mezclar(m, segundos: 0.5)
        try cerca(Double(b[b.count - 1]), 0.4 * 0.5, 0.005)      // el fondo ya salió, la campana sigue
        try esperar(!m.callado && m.usa(campana) && !m.usa(fondo))
        let (c, _) = mezclar(m, segundos: 0.5)
        try esperar(c[c.count - 1] == 0)
        try esperar(m.callado && !m.usa(campana))
    }

    prueba("Apagar lleva todo al silencio, también la campana, y sin salto") {
        let m = mezcladorListo()
        let fondo = viva(VozFija(0.2))
        m.sonar(fondo, fundido: 0.05)
        _ = mezclar(m, segundos: 0.5)
        let campana = campanaDePrueba(0.4, segundos: 5)
        m.tocar(campana)
        let (antes, _) = mezclar(m, segundos: 0.2)
        try cerca(Double(antes[antes.count - 1]), 0.6, 0.005)
        m.apagar(fundido: 0.05)
        let (a, _) = mezclar(m, segundos: 0.2)
        try cerca(Double(a[0]), 0.6, 0.01)                          // sale desde donde estaba
        for i in 1..<a.count { try esperar(a[i] <= a[i - 1] + 1e-6, "sube en el cuadro \(i)") }
        try cerca(Double(a[Int(0.025 * f)]), 0.6 * 0.7071, 0.03)    // a mitad de la salida
        try esperar(a[Int(0.08 * f)] == 0, "a los 80 ms sigue sonando \(a[Int(0.08 * f)])")
        try esperar(m.callado, "no avisa que calló")
        try esperar(!m.usa(campana) && !m.usa(fondo))
        // El volumen no se tocó: lo próximo que suene sale a su nivel.
        let otra = viva(VozFija(0.3))
        m.sonar(otra, fundido: 0.05)
        let (b, _) = mezclar(m, segundos: 0.3)
        try cerca(Double(b[b.count - 1]), 0.3, 0.003)
    }

    prueba("Una campana pedida y apagada antes de sonar nunca suena") {
        let m = mezcladorListo()
        let campana = campanaDePrueba(0.4, segundos: 1)
        m.tocar(campana)
        try esperar(m.usa(campana) && !m.callado)
        m.apagar(fundido: 0.05)
        try esperar(!m.usa(campana))
        let (a, _) = mezclar(m, segundos: 0.2)
        try esperar(a.allSatisfy { $0 == 0 })
        try esperar(m.callado)
    }

    prueba("Una campana nueva releva a la que sonaba, que sale en un instante") {
        let m = mezcladorListo()
        let primera = campanaDePrueba(0.4, segundos: 5)
        m.tocar(primera)
        _ = mezclar(m, segundos: 0.2)
        let segunda = campanaDePrueba(0.1, segundos: 5)
        m.tocar(segunda)
        try esperar(m.usa(primera) && m.usa(segunda))
        let (a, _) = mezclar(m, segundos: 0.3)
        try cerca(Double(a[0]), 0.5, 0.01)                          // las dos juntas al comienzo
        for i in 1..<a.count { try esperar(abs(a[i] - a[i - 1]) < 0.002, "salto en el cuadro \(i)") }
        try cerca(Double(a[a.count - 1]), 0.1, 0.001)               // queda solo la nueva
        try esperar(!m.usa(primera) && m.usa(segunda))
    }

    prueba("La salida nunca llega a recortar, y lo que no es un pico pasa intacto") {
        let m = mezcladorListo()
        // Dos voces fuertes que se cruzan: a mitad del fundido suman 1,34.
        let una = viva(VozFija(0.95)), otra = viva(VozFija(0.95))
        m.sonar(una, fundido: 0.05)
        _ = mezclar(m, segundos: 0.5)
        m.sonar(otra, fundido: 0.5)
        let (a, _) = mezclar(m, segundos: 1)
        try esperar((a.max() ?? 0) < 1, "llegó a \(a.max() ?? 0)")
        try esperar((a.max() ?? 0) > 0.99)                  // el pico se redondea, no se borra
        for i in 1..<a.count { try esperar(abs(a[i] - a[i - 1]) < 0.001, "salto en el cuadro \(i)") }
        // Lo mismo hacia abajo.
        let m2 = mezcladorListo()
        let abajo = viva(VozFija(-0.95)), abajo2 = viva(VozFija(-0.95))
        m2.sonar(abajo, fundido: 0.05)
        _ = mezclar(m2, segundos: 0.5)
        m2.sonar(abajo2, fundido: 0.5)
        let (b, _) = mezclar(m2, segundos: 1)
        try esperar((b.min() ?? 0) > -1 && (b.min() ?? 0) < -0.99)
        // Hasta 0,9 no toca nada: la mezcla es la suma exacta.
        let m3 = mezcladorListo()
        let fondo = viva(VozFija(0.5))
        m3.sonar(fondo, fundido: 0.05)
        _ = mezclar(m3, segundos: 0.5)
        m3.tocar(campanaDePrueba(0.4, segundos: 2))
        let (c, _) = mezclar(m3, segundos: 0.5)
        try cerca(Double(c[c.count - 1]), 0.9, 0.0001)
    }

    prueba("El mezclador cuenta lo que mezcla y recuerda el pico hasta que se le pregunta") {
        let m = mezcladorListo()
        _ = mezclar(m, cuadros: 1)                      // lo anotado se publica al empezar el pedido siguiente
        let base = m.medidas()
        try igual(base.pico, 0)
        m.sonar(viva(VozFija(0.5, -0.7)), fundido: 0.05)
        _ = mezclar(m, segundos: 1)
        _ = mezclar(m, cuadros: 1)
        let medido = m.medidas()
        let contados = Int(medido.cuadros - base.cuadros)
        try esperar(abs(contados - Int(f)) <= 2, "contó \(contados) cuadros en un segundo")
        try cerca(Double(medido.pico), 0.7, 0.0001)
        // Preguntar borra el pico, no la cuenta.
        _ = mezclar(m, cuadros: 1)
        try esperar(m.medidas().pico > 0.69)
        m.callar(fundido: 0.05)
        _ = mezclar(m, segundos: 0.5)
        _ = m.medidas()
        _ = mezclar(m, segundos: 0.2)
        let callado = m.medidas()
        try igual(callado.pico, 0)
        try esperar(callado.cuadros > medido.cuadros)
    }

    prueba("Reiniciar lo deja como al principio") {
        let m = mezcladorListo()
        let voz = viva(VozFija(0.5))
        m.sonar(voz, fundido: 0.1)
        _ = mezclar(m, segundos: 0.3)
        m.reiniciar()
        try esperar(m.callado && !m.usa(voz))
        let (a, _) = mezclar(m, segundos: 0.1)
        try esperar(a.allSatisfy { $0 == 0 })
        // Y vuelve a servir: el volumen parte de cero y sube.
        m.sonar(voz, fundido: 0.1)
        let (b, _) = mezclar(m, segundos: 1.5)
        try esperar(abs(b[0]) < 0.005)
        try cerca(Double(b[b.count - 1]), 0.5, 0.0001)
    }

    prueba("Pedidos más largos que el bloque interno salen completos") {
        let m = mezcladorListo()
        m.sonar(viva(VozFija(0.5)), fundido: 0.01)
        _ = mezclar(m, segundos: 1)
        let (a, _) = mezclar(m, cuadros: 3 * Mezclador.bloqueMaximo + 17, bloque: 3 * Mezclador.bloqueMaximo + 17)
        try esperar(a.allSatisfy { abs($0 - 0.5) < 0.0001 })
    }

    // MARK: Varias pistas

    prueba("Las pistas suenan juntas, cada una a su nivel") {
        let m = mezcladorListo()
        let una = viva(VozFija(0.2, 0)), otra = viva(VozFija(0, 0.4))      // una en cada lado, para medirlas por separado
        m.sonar(una, pista: 0, nivel: 1, fundido: 0.1)
        m.sonar(otra, pista: 3, nivel: 0.5, fundido: 0.1)
        let (a, b) = mezclar(m, segundos: 0.5)
        try cerca(Double(a[a.count - 1]), 0.2, 1e-4)
        try cerca(Double(b[b.count - 1]), 0.2, 1e-4)                      // 0,4 a la mitad de nivel
        try esperar(m.usa(una) && m.usa(otra) && !m.callado)
        // Las dos en el mismo lado se suman.
        let tercera = viva(VozFija(0.1, 0))
        m.sonar(tercera, pista: 5, fundido: 0.1)
        let (c, _) = mezclar(m, segundos: 0.5)
        try cerca(Double(c[c.count - 1]), 0.3, 1e-4)
    }

    prueba("Cambiar la voz de una pista no toca a las demás") {
        let m = mezcladorListo()
        let fondo = viva(VozFija(0.3, 0)), antes = viva(VozFija(0, 0.2)), despues = viva(VozFija(0, 0.4))
        m.sonar(fondo, pista: 0, fundido: 0.05)
        m.sonar(antes, pista: 1, fundido: 0.05)
        _ = mezclar(m, segundos: 0.5)
        m.sonar(despues, pista: 1, fundido: 0.5)
        let (a, b) = mezclar(m, segundos: 1)
        try esperar(a.allSatisfy { abs($0 - 0.3) < 1e-4 }, "la otra pista se movió")
        try cerca(Double(b[b.count - 1]), 0.4, 1e-4)
        try esperar(!m.usa(antes) && m.usa(despues) && m.usa(fondo))
        // Al fondo se le siguió pidiendo sonido todo el rato, sin saltarse un cuadro.
        try igual(fondo.pedidos, Int(1.5 * f))
    }

    prueba("Callar una pista deja sonando a las demás y suelta su voz") {
        let m = mezcladorListo()
        let fondo = viva(VozFija(0.3, 0)), otra = viva(VozFija(0, 0.2))
        m.sonar(fondo, pista: 0, fundido: 0.05)
        m.sonar(otra, pista: 4, fundido: 0.05)
        _ = mezclar(m, segundos: 0.5)
        m.callar(pista: 4, fundido: 0.2)
        let (a, b) = mezclar(m, segundos: 0.5)
        try esperar(a.allSatisfy { abs($0 - 0.3) < 1e-4 })
        try esperar(abs(b[b.count - 1]) < 1e-6)
        for i in stride(from: 512, to: b.count, by: 512) { try esperar(b[i] <= b[i - 512] + 1e-5, "al salir, sube") }
        try esperar(!m.usa(otra) && m.usa(fondo) && !m.callado)
        // Callar una pista vacía no molesta a nadie.
        m.callar(pista: 2, fundido: 0.2)
        let (c, _) = mezclar(m, segundos: 0.3)
        try esperar(c.allSatisfy { abs($0 - 0.3) < 1e-4 } && !m.callado)
        // Y cuando se calla la última, el mezclador queda callado.
        m.callar(pista: 0, fundido: 0.05)
        _ = mezclar(m, segundos: 0.3)
        try esperar(m.callado && !m.usa(fondo))
    }

    prueba("El nivel de una pista cambia sin saltos y llega a su meta") {
        let m = mezcladorListo()
        let voz = viva(VozFija(0.5))
        m.sonar(voz, pista: 2, nivel: 1, fundido: 0.01)
        _ = mezclar(m, segundos: 0.5)
        m.fijarNivel(pista: 2, 0.25)
        let (a, _) = mezclar(m, segundos: 4)
        try cerca(Double(a[a.count - 1]), 0.125, 1e-4)
        var salto: Float = 0
        for i in 1..<a.count { salto = max(salto, abs(a[i] - a[i - 1])) }
        try esperar(salto < 0.0005, "salta \(salto) de un cuadro al otro")
        // Persigue la meta con una constante de 0,35 s: a ese tiempo le queda un 37 % del camino.
        try cerca(Double(a[Int(0.35 * f)]), 0.125 + 0.375 * exp(-1), 0.01)
        // Y vuelve a subir igual de suave.
        m.fijarNivel(pista: 2, 1)
        let (b, _) = mezclar(m, segundos: 4)
        try cerca(Double(b[b.count - 1]), 0.5, 1e-4)
        for i in stride(from: 512, to: b.count, by: 512) { try esperar(b[i] >= b[i - 512] - 1e-6) }
        // El nivel de una pista no cambia el de otra.
        let otra = viva(VozFija(0, 0.3))
        m.sonar(otra, pista: 3, fundido: 0.01)
        m.fijarNivel(pista: 2, 0)
        let (c, d) = mezclar(m, segundos: 4)
        try esperar(abs(c[c.count - 1]) < 1e-4)
        try cerca(Double(d[d.count - 1]), 0.3, 1e-4)
        try esperar(m.usa(voz), "una pista a nivel cero sigue ocupada")
    }

    prueba("La voz que entra a una pista trae su nivel; la que sale se va con el que tenía") {
        let m = mezcladorListo()
        let antes = viva(VozFija(0.4, 0)), despues = viva(VozFija(0, 0.4))
        m.sonar(antes, pista: 1, nivel: 1, fundido: 0.01)
        _ = mezclar(m, segundos: 0.3)
        m.sonar(despues, pista: 1, nivel: 0.5, fundido: 0.5)
        let (a, b) = mezclar(m, segundos: 1)
        // La que sale no baja de golpe a la mitad: a los 50 ms todavía va casi entera.
        try esperar(a[Int(0.05 * f)] > 0.38, "la que sale cayó a \(a[Int(0.05 * f)])")
        try esperar(abs(a[a.count - 1]) < 1e-6)
        // La que entra llega a su nivel sin pasarse.
        try cerca(Double(b[b.count - 1]), 0.2, 1e-4)
        try esperar((b.max() ?? 1) <= 0.2001)
        // Un nivel pedido mientras la voz no ha entrado se respeta cuando entra.
        let m2 = mezcladorListo()
        let voz = viva(VozFija(0.4))
        m2.sonar(voz, pista: 0, nivel: 1, fundido: 0.01)
        m2.fijarNivel(pista: 0, 0.25)
        let (c, _) = mezclar(m2, segundos: 3)
        try cerca(Double(c[c.count - 1]), 0.1, 1e-4)
    }

    prueba("Callar y apagar alcanzan a todas las pistas") {
        let m = mezcladorListo()
        let voces = (0..<Mezclador.pistas).map { _ in viva(VozFija(0.1)) }
        for (p, v) in voces.enumerated() { m.sonar(v, pista: p, fundido: 0.01) }
        let (a, _) = mezclar(m, segundos: 0.3)
        try cerca(Double(a[a.count - 1]), 0.1 * Double(Mezclador.pistas), 1e-4)
        m.callar(fundido: 0.1)
        let (b, _) = mezclar(m, segundos: 0.5)
        try esperar(abs(b[b.count - 1]) < 1e-6 && m.callado)
        for v in voces { try esperar(!m.usa(v)) }
        for (p, v) in voces.enumerated() { m.sonar(v, pista: p, fundido: 0.01) }
        _ = mezclar(m, segundos: 0.3)
        m.apagar(fundido: 0.01)
        let (c, _) = mezclar(m, segundos: 0.3)
        try esperar(abs(c[c.count - 1]) < 1e-6 && m.callado)
        for v in voces { try esperar(!m.usa(v)) }
    }

    prueba("Una pista que no existe se ignora, y un nivel imposible se acota") {
        let m = mezcladorListo()
        let voz = viva(VozFija(0.5))
        m.sonar(voz, pista: Mezclador.pistas, fundido: 0.1)
        m.sonar(voz, pista: -1, fundido: 0.1)
        m.fijarNivel(pista: 99, 0.5)
        m.callar(pista: -3, fundido: 0.1)
        try esperar(m.callado && !m.usa(voz))
        let (a, _) = mezclar(m, segundos: 0.2)
        try esperar(a.allSatisfy { $0 == 0 })
        // Un nivel sobre el máximo queda en el máximo (una fila con su volumen arriba pasa de 1, pero no de ahí).
        let baja = viva(VozFija(0.1))
        m.sonar(baja, pista: 0, nivel: 70, fundido: 0.01)
        let (b, _) = mezclar(m, segundos: 0.3)
        try cerca(Double(b[b.count - 1]), 0.1 * Mezclador.nivelMaximo, 1e-4)
        m.fijarNivel(pista: 0, -2)
        let (c, _) = mezclar(m, segundos: 4)
        try esperar(abs(c[c.count - 1]) < 1e-4)
        m.fijarNivel(pista: 0, .nan)
        let (d, _) = mezclar(m, segundos: 4)
        try cerca(Double(d[d.count - 1]), 0.1, 1e-4)
    }

    prueba("El nivel de una pista sigue a un deslizador más rápido que al reparto") {
        let m = mezcladorListo()
        let voz = viva(VozFija(0.5))
        m.sonar(voz, pista: 1, nivel: 1, fundido: 0.01)
        _ = mezclar(m, segundos: 0.5)
        m.fijarNivel(pista: 1, 0.25, en: Mezcla.tiempoPerilla)
        let (a, _) = mezclar(m, segundos: 1)
        // A los 0,08 s le queda un 37 % del camino, y no salta de un cuadro al otro.
        try cerca(Double(a[Int(Mezcla.tiempoPerilla * f)]), 0.125 + 0.375 * exp(-1), 0.012)
        try cerca(Double(a[a.count - 1]), 0.125, 1e-4)
        var salto: Float = 0
        for i in 1..<a.count { salto = max(salto, abs(a[i] - a[i - 1])) }
        try esperar(salto < 0.002, "salta \(salto) de un cuadro al otro")
        // Un tiempo imposible vuelve al de siempre.
        m.fijarNivel(pista: 1, 1, en: .nan)
        let (b, _) = mezclar(m, segundos: 4)
        try cerca(Double(b[Int(0.35 * f)]), 0.5 - 0.375 * exp(-1), 0.012)
        try cerca(Double(b[b.count - 1]), 0.5, 1e-4)
    }

    prueba("Una fila con su volumen al máximo pasa de 1 y no se recorta en seco") {
        let m = mezcladorListo()
        let g = Mezcla.gananciaFila(1)
        let voz = viva(VozFija(0.3))
        m.sonar(voz, pista: 0, nivel: g, fundido: 0.01)
        let (a, _) = mezclar(m, segundos: 0.5)
        try cerca(Double(a[a.count - 1]), 0.3 * g, 1e-4)             // 0,61: bajo el techo, pasa intacto
        // Un sonido más fuerte choca con el techo suave: se redondea y nunca llega a 1.
        let fuerte = viva(VozFija(0.6))
        m.sonar(fuerte, pista: 0, nivel: g, fundido: 0.01)
        let (b, _) = mezclar(m, segundos: 0.5)
        try esperar(b[b.count - 1] > 0.9 && b[b.count - 1] < 1, "quedó en \(b[b.count - 1])")
    }

    prueba("Con más cambios de los que caben saliendo, nada queda colgado ni se dispara el nivel") {
        let m = mezcladorListo()
        var voces: [VozFija] = []
        var mayor: Float = 0
        // Veinte cambios con fundidos de 2 s repartidos en cinco pistas: quince voces saliendo no caben a la vez.
        for _ in 0..<4 {
            for p in 0..<5 {
                let v = viva(VozFija(0.02))
                voces.append(v)
                m.sonar(v, pista: p, fundido: 2)
                let (a, _) = mezclar(m, cuadros: 4800)
                mayor = max(mayor, a.max() ?? 0)
            }
        }
        let (a, _) = mezclar(m, segundos: 3)
        try cerca(Double(a[a.count - 1]), 0.1, 1e-4)                       // quedan las cinco últimas, enteras
        try igual(voces.filter { m.usa($0) }.count, 5)
        for v in voces.suffix(5) { try esperar(m.usa(v)) }
        // Cinco sonando y ocho saliendo, todas de 0,02: nunca más que eso.
        try esperar(max(mayor, a.max() ?? 0) <= 0.26 + 1e-4, "llegó a \(max(mayor, a.max() ?? 0))")
    }

    prueba("La primera nota de la guía suena casi entera aunque la pausa parta del silencio") {
        // Como en la app: el mezclador viene callado, se le da el volumen y la guía en el mismo momento.
        // El volumen general tarda unas décimas en abrirse; la guía espera un cuarto de segundo antes de su primera nota.
        let m = Mezclador(frecuencia: f)
        let golpe = muestraDePrueba(cuadros: 96_000) { _ in 0.5 }
        m.fijarVolumen(1)
        m.sonar(viva(VozGuia(muestra: golpe, ciclo: 48_000, frecuencia: f)), pista: Familia.respirar.pista, fundido: Fundido.entrada)
        let (a, _) = mezclar(m, segundos: 1)
        let espera = Int(VozGuia.espera * f)
        try esperar(a[0..<espera].allSatisfy { $0 == 0 })
        try esperar(a[espera] > 0.5 * 0.93, "la primera nota entra a \(a[espera] / 0.5) de su fuerza")
        try esperar(a[espera + 4800] > 0.5 * 0.98)
        // Sin esa espera, una voz que entra sola empezaría a sonar con el volumen todavía cerrado.
        let otro = Mezclador(frecuencia: f)
        otro.fijarVolumen(1)
        otro.sonar(viva(VozFija(0.5, 0.5, entraSola: true)), pista: Familia.respirar.pista, fundido: Fundido.entrada)
        let (b, _) = mezclar(otro, segundos: 1)
        try esperar(b[240] < 0.5 * 0.2, "a los 5 ms ya va en \(b[240] / 0.5)")
    }

    prueba("Cuando entra una guía, la que sonaba en su fila ya calló al sonar su primera nota") {
        let espera = Int(VozGuia.espera * f)
        let pista = Familia.respirar.pista
        func guia(_ valor: Double) -> VozGuia {
            viva(VozGuia(muestra: muestraDePrueba(cuadros: 96_000) { _ in valor }, ciclo: 48_000, frecuencia: f))
        }
        // Tres caminos: una guía reemplaza a otra; se sacó la guía y enseguida se conectó otra; se paró y se volvió a empezar.
        // Y cada uno con bloques chicos, corrientes y los más largos que admite el mezclador.
        let caminos: [(nombre: String, antes: (Mezclador) -> Void, fundido: Double)] = [
            ("reemplazo", { _ in }, Fundido.cambio),
            ("se sacó y entró otra", { $0.callar(pista: pista, fundido: Fundido.cambio) }, Fundido.cambio),
            ("Parar y Empezar", { $0.callar(fundido: Fundido.parada) }, Fundido.entrada),
        ]
        for camino in caminos {
            for bloque in [64, 512, Mezclador.bloqueMaximo] {
                let donde = "\(camino.nombre), bloque \(bloque)"
                let m = mezcladorListo()
                m.sonar(guia(0.5), pista: pista, fundido: Fundido.entrada)
                _ = mezclar(m, segundos: 1, bloque: bloque)
                camino.antes(m)
                let (previo, _) = mezclar(m, segundos: 0.3, bloque: bloque)
                try esperar((previo.last ?? 0) > 0.4, "\(donde): la anterior ya no sonaba")
                // El fundido que se pide es el de siempre: lo acorta la propia guía, que necesita su fila despejada.
                m.sonar(guia(-0.25), pista: pista, fundido: camino.fundido)
                let (a, _) = mezclar(m, segundos: 1, bloque: bloque)
                // La anterior se va sin saltos y sin volver a subir (el margen es el redondeo de la rampa)...
                try esperar(abs(a[0] - (previo.last ?? 0)) < 0.002, "\(donde): salta al empezar el cambio")
                for i in 1..<espera {
                    try esperar(a[i] <= a[i - 1] + 1e-5 && a[i - 1] - a[i] < 0.002, "\(donde): salto en el cuadro \(i), de \(a[i - 1]) a \(a[i])")
                }
                // ...y cuando suena la primera nota de la nueva ya no queda nada de ella.
                try igual(a[espera - 1], 0)
                try cerca(Double(a[espera]), -0.25, 1e-4)
            }
        }
    }

    prueba("El despeje de una guía no apura a las demás filas ni a las voces que no lo piden") {
        let espera = Int(VozGuia.espera * f)
        // Un agua que se está yendo con su fundido largo sigue a su ritmo cuando entra una guía en la fila de respirar.
        let m = mezcladorListo()
        m.sonar(viva(VozFija(0.3)), pista: Familia.agua.pista, fundido: 0.05)
        _ = mezclar(m, segundos: 1)
        m.callar(pista: Familia.agua.pista, fundido: Fundido.cambio)
        m.sonar(viva(VozGuia(muestra: muestraDePrueba(cuadros: 96_000) { _ in 0 }, ciclo: 48_000, frecuencia: f)),
                pista: Familia.respirar.pista, fundido: Fundido.cambio)
        let (a, _) = mezclar(m, segundos: 1)
        try esperar(a[espera] > 0.3 * 0.95, "a los \(VozGuia.espera) s del agua quedaba \(a[espera])")
        // Y en una misma fila, una voz que no pide despeje (el cuenco que reemplaza a un tono) deja salir lo anterior
        // en el fundido pedido.
        let otro = mezcladorListo()
        otro.sonar(viva(VozFija(0.5)), pista: Familia.tonos.pista, fundido: 0.05)
        _ = mezclar(otro, segundos: 1)
        let golpes = viva(VozFija(0, 0, entraSola: true))
        try esperar(golpes.despeje == nil && VozFija(0.1).despeje == nil)
        otro.sonar(golpes, pista: Familia.tonos.pista, fundido: Fundido.cambio)
        let (b, _) = mezclar(otro, segundos: 1)
        try esperar(b[espera] > 0.5 * 0.95, "a los \(VozGuia.espera) s del tono quedaba \(b[espera])")
        // La guía es la única voz que lo pide, y pide menos de lo que espera antes de su primera nota.
        let guia = VozGuia(muestra: Muestra(cuadros: 0), ciclo: 1, frecuencia: f)
        try igual(guia.despeje, Fundido.relevoGuia)
        try esperar(Fundido.relevoGuia < VozGuia.espera)
    }

    prueba("Una mezcla de sonidos suena tan fuerte como uno solo") {
        // Las voces de verdad, cada una en la pista de su fila y al nivel que le da la mezcla.
        func sonoridad(_ voces: [(Familia, Voz)]) -> Double {
            let m = mezcladorListo()
            let niveles = Mezcla.niveles(voces.map(\.0))
            for (fila, voz) in voces { m.sonar(viva(voz), pista: fila.pista, nivel: niveles[fila] ?? 1, fundido: 0.05) }
            _ = mezclar(m, segundos: 1)
            let (a, b) = mezclar(m, segundos: 60)
            return Sonoridad.lufs(izq: a, der: b)
        }
        // La guía de respirar es una grabación: se lee la de Marea, la misma que suena en la app.
        let grabacion = try Muestra.cargar(URL(fileURLWithPath: "Recursos/Sonidos/\(Guia.marea.archivo).m4a"), frecuencia: f)
        let marea: () -> Voz = { VozGuia(muestra: grabacion, ciclo: Int(Guia.marea.patron.ciclo * f), frecuencia: f) }
        let rosa: () -> Voz = { VozRuido(color: .rosa, frecuencia: f, semilla: 5) }
        let manto: () -> Voz = { VozRuido(color: .manto, frecuencia: f, semilla: 9) }
        let pulso: () -> Voz = { VozMonoaural(pulso: 10, desde: 110, hasta: 220, tramo: 60, frecuencia: f) }
        let alfa: () -> Voz = { VozBinaural(izquierda: 200, derecha: 209.3, frecuencia: f) }
        let sola = sonoridad([(.ruido, rosa())])
        try cerca(sola, Sonoridad.objetivo, 0.5)
        // El agua y el bosque son grabaciones: aquí hacen su papel otros ruidos, que suenan igual de fuerte.
        let mezclas: [(String, [(Familia, Voz)])] = [
            ("guía y ruido", [(.respirar, marea()), (.ruido, rosa())]),
            ("ruido y tono", [(.ruido, manto()), (.tonos, alfa())]),
            ("tres filas", [(.respirar, marea()), (.agua, rosa()), (.tonos, pulso())]),
            ("las cinco", [(.respirar, marea()), (.agua, rosa()), (.bosque, manto()), (.ruido, VozRuido(color: .blanco, frecuencia: f, semilla: 3)),
                           (.tonos, pulso())]),
        ]
        for (nombre, voces) in mezclas {
            let l = sonoridad(voces)
            try esperar(abs(l - sola) <= 1, "\(nombre): \(l) LUFS frente a \(sola) de un sonido solo")
        }
        // Con el volumen de una fila al máximo, un sonido solo sube unos 6 dB y sus picos no llegan al tope.
        let arriba = mezcladorListo()
        arriba.sonar(viva(marea()), pista: Familia.respirar.pista,
                     nivel: Mezcla.niveles([.respirar], volumenes: [.respirar: 1])[.respirar] ?? 1, fundido: 0.05)
        _ = mezclar(arriba, segundos: 1)
        let (ai, ad) = mezclar(arriba, segundos: 60)
        try cerca(Sonoridad.lufs(izq: ai, der: ad), sola + 20 * log10(Mezcla.gananciaFila(1)), 1)
        try esperar((ai.map(abs).max() ?? 1) < 0.95, "pico \(ai.map(abs).max() ?? 1)")
        // Y con una fila abajo, la mezcla baja: las demás no suben para compensar.
        func conAgua(_ volumen: Double) -> Double {
            let m = mezcladorListo()
            let n = Mezcla.niveles([.respirar, .agua], volumenes: [.agua: volumen])
            m.sonar(viva(marea()), pista: Familia.respirar.pista, nivel: n[.respirar] ?? 1, fundido: 0.05)
            m.sonar(viva(rosa()), pista: Familia.agua.pista, nivel: n[.agua] ?? 1, fundido: 0.05)
            _ = mezclar(m, segundos: 1)
            let (a, b) = mezclar(m, segundos: 60)
            return Sonoridad.lufs(izq: a, der: b)
        }
        try cerca(conAgua(0), sola - 3, 1)                                  // queda la guía sola, a su nivel de mezcla
        try esperar(conAgua(0.35) < conAgua(Mezcla.volumenPorDefecto) - 1)

        // Sin repartir los niveles, cinco sonidos juntos sonarían mucho más fuerte.
        let m = mezcladorListo()
        for (p, voz) in [marea(), rosa(), manto(), VozRuido(color: .blanco, frecuencia: f, semilla: 3), pulso()].enumerated() {
            m.sonar(viva(voz), pista: p, fundido: 0.05)
        }
        _ = mezclar(m, segundos: 1)
        let (a, b) = mezclar(m, segundos: 30)
        try esperar(Sonoridad.lufs(izq: a, der: b) > sola + 5)
    }

    prueba("Dos hilos y varias pistas: lo que el mezclador da por soltado no se vuelve a pedir") {
        let m = mezcladorListo()
        let voces = (0..<600).map { _ in viva(VozVigilada(0.05)) }
        let seguir = Compartido(true)
        let peor = Compartido(Float(0))
        let listo = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .userInteractive).async {
            var mayor: Float = 0
            while seguir.leer() {
                let (a, b) = mezclar(m, cuadros: 256, bloque: 256)
                for x in a { mayor = max(mayor, abs(x)) }
                for x in b { mayor = max(mayor, abs(x)) }
            }
            peor.cambiar { $0 = mayor }
            listo.signal()
        }
        var guardadas: [VozVigilada] = []
        for (i, v) in voces.enumerated() {
            guardadas.append(v)
            let pista = i % 5
            switch i % 11 {
            case 3: m.callar(pista: pista, fundido: 0.002)
            case 6: m.fijarNivel(pista: pista, Double(i % 4) / 3)
            case 9: m.callar(fundido: 0.002)
            case 10: m.tocar(v)
            default: m.sonar(v, pista: pista, nivel: Double(i % 3 + 1) / 3, fundido: i % 2 == 0 ? 0.001 : 0.02)
            }
            guardadas.removeAll { voz in
                if m.usa(voz) { return false }
                voz.soltar()
                return true
            }
            if i % 3 == 0 { usleep(200) }
        }
        m.apagar(fundido: 0.002)
        let limite = Date().addingTimeInterval(3)
        while !m.callado && Date() < limite { usleep(500) }
        seguir.cambiar { $0 = false }
        listo.wait()
        try esperar(m.callado, "no llegó al silencio")
        for v in voces {
            try esperar(!m.usa(v), "al final sigue usando una voz")
            try igual(v.pedidosDespues, 0)
        }
        try esperar(voces.filter { $0.pedidos > 0 }.count > 30)
        // Seis pistas, ocho capas saliendo y una campana, todas de 0,05 como mucho.
        try esperar(peor.leer() <= 0.05 * Float(Mezclador.pistas + 8 + 1) + 1e-4, "nivel de \(peor.leer())")
    }

    prueba("Dos hilos a la vez: lo que el mezclador da por soltado no se vuelve a pedir") {
        let m = mezcladorListo()
        let voces = (0..<400).map { _ in viva(VozVigilada(0.1)) }
        let seguir = Compartido(true)
        let peor = Compartido(Float(0))
        let mezclados = Compartido(0)
        let listo = DispatchSemaphore(value: 0)
        _ = mezclar(m, cuadros: 1)                      // publica lo que se mezcló al prepararlo
        let base = m.medidas().cuadros
        DispatchQueue.global(qos: .userInteractive).async {
            // El "hilo de audio": mezcla sin parar mientras el otro pide.
            var mayor: Float = 0, hechos = 0
            while seguir.leer() {
                let (a, b) = mezclar(m, cuadros: 256, bloque: 256)
                hechos += 256
                for x in a { mayor = max(mayor, abs(x)) }
                for x in b { mayor = max(mayor, abs(x)) }
            }
            peor.cambiar { $0 = mayor }
            mezclados.cambiar { $0 = hechos }
            listo.signal()
        }
        var guardadas: [VozVigilada] = []
        var picoMedido: Float = 0
        for (i, v) in voces.enumerated() {
            guardadas.append(v)
            switch i % 9 {
            case 4: m.callar(fundido: 0.002)
            case 7: m.apagar(fundido: 0.002)
            case 8: m.tocar(v)
            default: m.sonar(v, fundido: i % 2 == 0 ? 0.001 : 0.02)
            }
            m.fijarVolumen(Double(i % 5) / 4)
            picoMedido = max(picoMedido, m.medidas().pico)
            // Lo mismo que hace el motor: deja de guardar solo lo que el mezclador ya no usa.
            guardadas.removeAll { voz in
                if m.usa(voz) { return false }
                voz.soltar()
                return true
            }
            if i % 3 == 0 { usleep(200) }
        }
        m.apagar(fundido: 0.002)
        let limite = Date().addingTimeInterval(3)
        while !m.callado && Date() < limite { usleep(500) }
        seguir.cambiar { $0 = false }
        listo.wait()
        try esperar(m.callado, "no llegó al silencio")
        for v in voces {
            try esperar(!m.usa(v), "al final sigue usando una voz")
            try igual(v.pedidosDespues, 0)
        }
        let sonaron = voces.filter { $0.pedidos > 0 }.count
        try esperar(sonaron > 20, "el hilo de audio solo llegó a pedirle a \(sonaron) voces")
        // Voces de 0,1 con fundidos de milésimas: la que suena, las pocas que alcanzan a ir saliendo y una campana.
        // Más que eso sería sonido inventado.
        try esperar(peor.leer() <= 0.51, "nivel de \(peor.leer()) con voces de 0,1")
        // Las medidas se leyeron mientras el otro hilo mezclaba: no se perdió ningún cuadro y el pico es el que salió.
        _ = mezclar(m, cuadros: 1)
        let fin = m.medidas()
        picoMedido = max(picoMedido, fin.pico)
        try igual(Int(fin.cuadros - base), mezclados.leer() + 1)
        try cerca(Double(picoMedido), Double(peor.leer()), 0.000_001)
    }
}
