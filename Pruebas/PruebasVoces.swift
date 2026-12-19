import Foundation

func pruebasVoces() {
    print("\nVoces sintetizadas")
    let f = frecuenciaDePrueba

    prueba("El ruido blanco tiene la misma energía en cada hercio") {
        let (a, _) = generar(VozRuido(color: .blanco, frecuencia: f), segundos: 30)
        try cerca(Sonoridad.pendiente(a, desde: 125, hasta: 8000, frecuencia: f), 0, 0.3)
    }

    prueba("El ruido rosa cae 3 dB por octava") {
        let (a, _) = generar(VozRuido(color: .rosa, frecuencia: f), segundos: 30)
        try cerca(Sonoridad.pendiente(a, desde: 125, hasta: 8000, frecuencia: f), -3.01, 0.3)
    }

    prueba("El manto baja 5 dB por banda de octava entre 125 y 8000 Hz (Hongisto y cols., 2017)") {
        let (a, _) = generar(VozRuido(color: .manto, frecuencia: f), segundos: 40)
        let e = Sonoridad.espectro(a)
        let base = Sonoridad.nivelOctava(e, centro: 1000, frecuencia: f)
        for (centro, esperado) in [(125.0, 15.0), (250, 10), (500, 5), (2000, -5), (4000, -10), (8000, -15)] {
            let n = Sonoridad.nivelOctava(e, centro: centro, frecuencia: f) - base
            try esperar(abs(n - esperado) <= 1.2, "la banda de \(Int(centro)) Hz está a \(n) dB y se esperaban \(esperado)")
        }
        // Bajo 125 Hz deja de subir: el espectro de referencia no pide más graves.
        let n63 = Sonoridad.nivelOctava(e, centro: 63, frecuencia: f) - base
        let n125 = Sonoridad.nivelOctava(e, centro: 125, frecuencia: f) - base
        try esperar(n63 < n125 + 1, "la banda de 63 Hz (\(n63)) sigue subiendo sobre la de 125 (\(n125))")
    }

    prueba("Cada voz sintetizada queda a 1 dB de la sonoridad objetivo") {
        let voces: [(String, Voz, Double)] = [
            ("blanco", VozRuido(color: .blanco, frecuencia: f), 30),
            ("rosa", VozRuido(color: .rosa, frecuencia: f), 30),
            ("manto", VozRuido(color: .manto, frecuencia: f), 30),
            ("alfa", VozBinaural(izquierda: 200, derecha: 209.3, frecuencia: f), 30),
            ("theta", VozBinaural(izquierda: 250, derecha: 256, frecuencia: f), 30),
            ("pulso", VozMonoaural(pulso: 10, desde: 110, hasta: 220, tramo: 60, frecuencia: f), 120),
        ]
        for (nombre, voz, segundos) in voces {
            let (a, b) = generar(voz, segundos: segundos)
            let l = Sonoridad.lufs(izq: a, der: b)
            try esperar(abs(l - Sonoridad.objetivo) <= 1, "\(nombre) está a \(l) LUFS")
            let p = Sonoridad.pico(izq: a, der: b)
            try esperar(p < 0.6, "\(nombre) llega a \(p) de pico")
        }
    }

    prueba("Los dos lados del ruido comparten cerca del 30 %") {
        for color in ColorRuido.allCases {
            let (a, b) = generar(VozRuido(color: color, frecuencia: f), segundos: 20)
            let c = Sonoridad.correlacion(izq: a, der: b)
            try esperar(abs(c - 0.3) <= 0.06, "\(color.rawValue): correlación \(c)")
        }
    }

    prueba("El ruido no arrastra componente continua") {
        for color in ColorRuido.allCases {
            let (a, _) = generar(VozRuido(color: color, frecuencia: f), segundos: 20)
            let media = a.reduce(0.0) { $0 + Double($1) } / Double(a.count)
            let eficaz = pow(10, nivel(a) / 20)
            try esperar(abs(media) < eficaz * 0.05, "\(color.rawValue): media \(media) con valor eficaz \(eficaz)")
        }
    }

    prueba("Con la misma semilla el ruido sale idéntico; con otra, distinto") {
        let (a, _) = generar(VozRuido(color: .rosa, frecuencia: f, semilla: 7), segundos: 1)
        let (b, _) = generar(VozRuido(color: .rosa, frecuencia: f, semilla: 7), segundos: 1)
        let (c, _) = generar(VozRuido(color: .rosa, frecuencia: f, semilla: 8), segundos: 1)
        try esperar(a == b)
        try esperar(a != c)
    }

    prueba("El binaural pone 200 Hz en el oído izquierdo y 209,3 en el derecho") {
        let (a, b) = generar(VozBinaural(izquierda: 200, derecha: 209.3, frecuencia: f), segundos: 10)
        let tono = Double(Calibracion.binauralTono)
        try cerca(amplitud(de: a, en: 200), tono, tono * 0.03)
        try cerca(amplitud(de: b, en: 209.3), tono, tono * 0.03)
        // Cada tono va solo en su lado: en el otro oído no queda más que el fondo.
        try esperar(amplitud(de: a, en: 209.3) < tono * 0.02)
        try esperar(amplitud(de: b, en: 200) < tono * 0.02)
    }

    prueba("El fondo del binaural queda muy por debajo de los tonos") {
        let (a, _) = generar(VozBinaural(izquierda: 200, derecha: 209.3, frecuencia: f), segundos: 10)
        // Sin el tono, lo que queda es el fondo: se resta el seno ajustado en fase y amplitud.
        var re = 0.0, im = 0.0
        let w = 2 * Double.pi * 200 / f
        for (n, v) in a.enumerated() { re += Double(v) * cos(w * Double(n)); im += Double(v) * sin(w * Double(n)) }
        re *= 2 / Double(a.count); im *= 2 / Double(a.count)
        var resto = a
        for n in 0..<resto.count { resto[n] -= Float(re * cos(w * Double(n)) + im * sin(w * Double(n))) }
        try esperar(nivel(resto) < nivel(a) - 15, "el fondo está a \(nivel(resto) - nivel(a)) dB del total")
    }

    prueba("El pulso monoaural pone los dos tonos en los dos oídos y late 10 veces por segundo") {
        // Con el tono quieto en 165 Hz: un seno en 160 y otro en 170, los dos en cada lado.
        let (a, b) = generar(VozMonoaural(pulso: 10, desde: 165, hasta: 165, tramo: 60, frecuencia: f), segundos: 10)
        let tono = Double(Calibracion.monoauralTono)
        for lado in [a, b] {
            try cerca(amplitud(de: lado, en: 160), tono, tono * 0.03)
            try cerca(amplitud(de: lado, en: 170), tono, tono * 0.03)
        }
        // Lo que difiere entre un oído y el otro es solo el fondo, que va muy por debajo de los tonos.
        let diferencia = zip(a, b).map { $0 - $1 }
        try esperar(nivel(diferencia) < nivel(a) - 12, "los lados difieren en \(nivel(diferencia) - nivel(a)) dB")
        try cerca(Sonoridad.correlacion(izq: a, der: b), 1, 0.03)
        // El latido existe en el aire: el volumen sube y baja 10 veces por segundo (cumbres en 0, 0,1, 0,2… s).
        func ventana(_ centro: Double) -> Double { nivel(a, desde: Int((centro - 0.01) * f), hasta: Int((centro + 0.01) * f)) }
        for k in 10..<30 {
            let cumbre = ventana(Double(k) * 0.1), valle = ventana(Double(k) * 0.1 + 0.05)
            try esperar(cumbre > valle + 10, "a los \(Double(k) * 0.1) s: cumbre \(cumbre) dB, valle \(valle) dB")
        }
    }

    prueba("El tono del pulso sube durante un minuto y baja durante el siguiente, como en el estudio") {
        func centro(_ t: Double) -> Double { VozMonoaural.centro(en: t, desde: 110, hasta: 220, tramo: 60) }
        try cerca(centro(0), 110, 1e-9)
        try cerca(centro(30), 165, 1e-9)
        try cerca(centro(60), 220, 1e-9)
        try cerca(centro(90), 165, 1e-9)
        try cerca(centro(120), 110, 1e-9)
        try cerca(centro(150), 165, 1e-9)
        try cerca(centro(-30), 165, 1e-9)
        var t = 0.0
        while t < 240 {
            try esperar(abs(centro(t + 0.01) - centro(t)) < 0.02 && centro(t) >= 110 && centro(t) <= 220)
            t += 0.01
        }
        try cerca(VozMonoaural.centro(en: 5, desde: 110, hasta: 220, tramo: 0), 110, 1e-9)
        // Y así suena: al principio los tonos van por 105 y 115 Hz; al minuto, por 215 y 225.
        let (a, _) = generar(VozMonoaural(pulso: 10, desde: 110, hasta: 220, tramo: 60, frecuencia: f), segundos: 61)
        let tono = Double(Calibracion.monoauralTono)
        let principio = Array(a[0..<Int(0.5 * f)]), minuto = Array(a[Int(59.75 * f)..<Int(60.25 * f)])
        try esperar(amplitud(de: principio, en: 105.5) > tono * 0.5 && amplitud(de: principio, en: 115.5) > tono * 0.5)
        try esperar(amplitud(de: principio, en: 215) < tono * 0.1 && amplitud(de: principio, en: 225) < tono * 0.1)
        try esperar(amplitud(de: minuto, en: 214.8) > tono * 0.5 && amplitud(de: minuto, en: 224.8) > tono * 0.5)
        try esperar(amplitud(de: minuto, en: 105) < tono * 0.1 && amplitud(de: minuto, en: 115) < tono * 0.1)
    }

    prueba("Pedir bloques de otro tamaño no cambia el sonido") {
        let (a, _) = generar(VozRuido(color: .manto, frecuencia: f, semilla: 3), cuadros: 6000, bloque: 512)
        let (b, _) = generar(VozRuido(color: .manto, frecuencia: f, semilla: 3), cuadros: 6000, bloque: 97)
        try esperar(a == b)
        let (c, _) = generar(VozBinaural(izquierda: 200, derecha: 209.3, frecuencia: f), cuadros: 6000, bloque: 512)
        let (d, _) = generar(VozBinaural(izquierda: 200, derecha: 209.3, frecuencia: f), cuadros: 6000, bloque: 1)
        try esperar(c == d)
        let (g, _) = generar(VozMonoaural(pulso: 10, desde: 110, hasta: 220, tramo: 60, frecuencia: f), cuadros: 6000, bloque: 512)
        let (h, _) = generar(VozMonoaural(pulso: 10, desde: 110, hasta: 220, tramo: 60, frecuencia: f), cuadros: 6000, bloque: 7)
        try esperar(g == h)
    }
}

func pruebasGrabaciones() {
    print("\nGrabaciones")
    let f = frecuenciaDePrueba

    prueba("El bucle se repite cada periodo, cuadro por cuadro") {
        var azar = Azar(semilla: 99)
        let m = muestraDePrueba(cuadros: 20_000) { _ in Double(azar.ruido()) * 0.5 }
        let voz = VozBucle(muestra: m, cruce: 2000)
        try igual(voz.periodo, 18_000)
        let (a, _) = generar(voz, cuadros: 60_000)
        // Desde que termina el primer cruce, todo se repite con el periodo del bucle.
        for i in stride(from: 2000, to: 40_000, by: 7) {
            try esperar(a[i] == a[i + 18_000], "el cuadro \(i) no se repite")
        }
    }

    prueba("El empalme conserva el nivel de la grabación") {
        var azar = Azar(semilla: 5)
        let m = muestraDePrueba(cuadros: 48_000) { _ in Double(azar.ruido()) * 0.5 }
        let (a, _) = generar(VozBucle(muestra: m, cruce: 9600), cuadros: 96_000)
        let fuera = nivel(a, desde: 10_000, hasta: 30_000)
        let empalme = nivel(a, desde: 38_400, hasta: 48_000)
        try cerca(empalme, fuera, 0.5)
    }

    prueba("El empalme no salta") {
        // Un seno lento: cualquier corte en el empalme se vería como un salto entre dos cuadros seguidos.
        let m = muestraDePrueba(cuadros: 48_000) { 0.5 * sin(2 * Double.pi * 100 * Double($0) / f) }
        let (a, _) = generar(VozBucle(muestra: m, cruce: 4800), cuadros: 150_000)
        var mayor: Float = 0
        for i in 1..<a.count { mayor = max(mayor, abs(a[i] - a[i - 1])) }
        try esperar(mayor < 0.0125, "salto de \(mayor)")
    }

    prueba("El bucle empieza donde se le pide") {
        let m = muestraDePrueba(cuadros: 1000) { Double($0) / 2000 }
        let (a, _) = generar(VozBucle(muestra: m, cruce: 100, desde: 400), cuadros: 10)
        try cerca(Double(a[0]), 0.2, 0.001)
        try cerca(Double(a[9]), 0.2045, 0.001)
    }

    prueba("Un bucle sin cruce da la vuelta entero") {
        let m = muestraDePrueba(cuadros: 100) { Double($0) / 200 }
        let (a, _) = generar(VozBucle(muestra: m, cruce: 0), cuadros: 250)
        try esperar(a[0] == a[100] && a[37] == a[237])
    }

    prueba("La guía espera un cuarto de segundo, toca su primer ciclo una vez y después repite solo el segundo") {
        // Dos ciclos de 1000 cuadros: el primero vale siempre lo mismo y el segundo sube en rampa.
        let ciclo = 1000
        let m = muestraDePrueba(cuadros: 2 * ciclo) { $0 < ciclo ? 0.1 : 0.2 + 0.3 * Double($0 - ciclo) / Double(ciclo) }
        let voz = VozGuia(muestra: m, ciclo: ciclo, frecuencia: f)
        try esperar(voz.entraSola)
        try igual(voz.periodo, ciclo)
        let espera = Int(VozGuia.espera * f)
        try igual(espera, 12_000)
        let (a, b) = generar(voz, cuadros: espera + 5 * ciclo)
        try esperar(a[0..<espera].allSatisfy { $0 == 0 }, "suena antes de tiempo")
        for i in 0..<ciclo { try igual(a[espera + i], Float(m.izq[i]) * m.ganancia) }
        for vuelta in 1..<5 {
            for i in 0..<ciclo { try igual(a[espera + vuelta * ciclo + i], Float(m.izq[ciclo + i]) * m.ganancia) }
        }
        try esperar(a == b)
        // Pedirla de a bloques de otro tamaño no cambia nada.
        let (c, _) = generar(VozGuia(muestra: m, ciclo: ciclo, frecuencia: f), cuadros: espera + 5 * ciclo, bloque: 97)
        try esperar(a == c)
    }

    prueba("Una guía con una grabación más corta que su ciclo la repite entera, y vacía no falla") {
        let espera = Int(VozGuia.espera * f)
        let corta = VozGuia(muestra: muestraDePrueba(cuadros: 300) { Double($0) / 1000 }, ciclo: 1000, frecuencia: f)
        try igual(corta.periodo, 300)
        let (a, _) = generar(corta, cuadros: espera + 900)
        for i in stride(from: 0, to: 300, by: 11) { try esperar(a[espera + i] == a[espera + 300 + i] && a[espera + i] == a[espera + 600 + i]) }
        let (b, _) = generar(VozGuia(muestra: Muestra(cuadros: 0), ciclo: 1000, frecuencia: f), cuadros: espera + 500)
        try esperar(b.allSatisfy { $0 == 0 })
        // Un ciclo de cero cuadros tampoco la rompe: se queda en el último cuadro.
        let rara = VozGuia(muestra: muestraDePrueba(cuadros: 50) { _ in 0.5 }, ciclo: 0, frecuencia: f)
        try igual(rara.periodo, 1)
        let (c, _) = generar(rara, cuadros: espera + 200)
        try esperar(c[espera...].allSatisfy { abs($0 - 0.5) < 0.001 })
    }

    prueba("Una grabación vacía suena a silencio y no falla") {
        let (a, _) = generar(VozBucle(muestra: Muestra(cuadros: 0), cruce: 100), cuadros: 500)
        try esperar(a.allSatisfy { $0 == 0 })
        let (b, _) = generar(VozBucle(muestra: Muestra(cuadros: 1), cruce: 100), cuadros: 500)
        try esperar(b.allSatisfy { $0 == 0 })
        let golpe = VozGolpe(muestra: Muestra(cuadros: 0))
        try esperar(golpe.terminada)
    }

    prueba("El golpe suena una vez, a su nivel, y avisa cuando termina") {
        let m = muestraDePrueba(cuadros: 300) { _ in 0.5 }
        let voz = VozGolpe(muestra: m, nivel: 0.8)
        try esperar(!voz.terminada)
        let (a, _) = generar(voz, cuadros: 500, bloque: 64)
        try cerca(Double(a[0]), 0.4, 0.001)
        try cerca(Double(a[299]), 0.4, 0.001)
        try esperar(a[300] == 0 && a[499] == 0)
        try esperar(voz.terminada)
    }

    prueba("Los toques llegan cada tanto, dentro de lo pedido, y con fuerza variable") {
        // Una grabación de un solo cuadro: cada toque se ve como un cuadro distinto de cero.
        let m = muestraDePrueba(cuadros: 1) { _ in 1 }
        let (a, _) = generar(VozGolpes(muestra: m, cadaMinimo: 2, cadaMaximo: 3, frecuencia: f), segundos: 60)
        let toques = a.indices.filter { a[$0] != 0 }
        try esperar(toques.count >= 20 && toques.count <= 31, "\(toques.count) toques en un minuto")
        try cerca(Double(toques[0]) / f, 0.25, 0.01)
        for i in 1..<toques.count {
            let espera = Double(toques[i] - toques[i - 1]) / f
            try esperar(espera >= 1.999 && espera <= 3.001, "espera de \(espera) s")
        }
        let fuerzas = toques.map { a[$0] }
        try esperar(fuerzas.allSatisfy { $0 >= 0.61 && $0 <= 1.001 })
        try esperar((fuerzas.max() ?? 0) - (fuerzas.min() ?? 0) > 0.1, "todos los toques suenan igual")
    }

    prueba("Las colas de los toques se superponen sin cortarse") {
        // Cada toque dura 2,5 s y llega uno por segundo: suenan tres a la vez y ninguno se corta antes.
        let largo = Int(2.5 * f)
        let m = muestraDePrueba(cuadros: largo) { _ in 0.1 }
        let (a, _) = generar(VozGolpes(muestra: m, cadaMinimo: 1, cadaMaximo: 1, frecuencia: f), segundos: 12)
        // Con todos los toques enteros, la suma se mueve solo cuando entra o sale uno: los cambios de nivel
        // coinciden con el comienzo o el final de un toque, nunca a mitad.
        var cambios: [Int] = []
        for i in 1..<a.count where abs(a[i] - a[i - 1]) > 1e-6 { cambios.append(i) }
        let comienzo = Int(0.25 * f), cada = Int(1 * f)
        for c in cambios {
            let enComienzo = (c - comienzo) % cada == 0
            let enFinal = (c - comienzo - largo) % cada == 0 && c >= comienzo + largo
            try esperar(enComienzo || enFinal, "el nivel cambia en el cuadro \(c), a mitad de un toque")
        }
        try esperar(a.max() ?? 0 <= 0.3001)
    }
}
