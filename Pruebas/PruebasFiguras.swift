import Foundation

// Las figuras de "La ciencia" se dibujan con lo mismo que suena. Aquí se comprueba que sus datos sigan
// coincidiendo con el sonido: si cambia una grabación o un ruido, hay que volver a correr herramientas/figuras.sh.

func pruebasFiguras() {
    print("\nLas figuras de La ciencia")
    let f = frecuenciaDePrueba

    prueba("La curva de cada guía de respiración sale de su patrón: parte vacía, se llena y vuelve") {
        for calma in Catalogo.de(.respirar) {
            guard case .respiracion(let guia) = calma.fuente else { throw Falla(description: "\(calma.id) no es de respirar") }
            let patron = guia.patron
            let curva = Figuras.respiracion(patron, segundos: patron.ciclo, puntos: 241)
            try igual(curva.count, 241)
            try cerca(curva[0], 0, 1e-9)
            try cerca(curva.max() ?? 0, 1, 1e-3)
            try esperar(curva.allSatisfy { $0 >= 0 && $0 <= 1 })
            // Los tramos cubren el ciclo entero, uno tras otro.
            let tramos = Figuras.tramos(patron)
            try cerca(tramos.reduce(0) { $0 + $1.segundos }, patron.ciclo, 1e-9)
            var t = 0.0
            for tramo in tramos {
                try cerca(tramo.desde, t, 1e-9)
                try esperar(!tramo.rotulo.isEmpty && tramo.segundos > 0)
                t += tramo.segundos
            }
        }
        // Marea: dos tramos. Caja: cuatro. Suspiro: los 2, 1 y 6 segundos que dice su ficha, y el descanso como una pausa.
        try igual(Figuras.tramos(.lenta(inhalar: 4, exhalar: 6)).map(\.segundos), [4, 6])
        try igual(Figuras.tramos(.caja(lado: 4)).map(\.rotulo), ["Inhala", "Sostén", "Exhala", "Sostén"])
        let suspiro = Figuras.tramos(.suspiro(primera: 2, segunda: 1, exhalar: 6, descanso: 1))
        try igual(suspiro.map(\.rotulo), ["Inhala", "Un poco más", "Exhala", "Pausa"])
        try igual(suspiro.map(\.segundos), [2, 1, 6, 1])
        try igual(Figuras.respiracion(.caja(lado: 4), segundos: 0, puntos: 10), [])
    }

    prueba("La figura de cada guía marca sus notas sobre la curva, cada una en el segundo en que suena") {
        for guia in Catalogo.guias {
            let marcas = Figuras.notas(guia)
            try igual(marcas.map(\.segundo), guia.notas.map(\.segundo))
            try esperar(marcas.allSatisfy { $0.lleno >= 0 && $0.lleno <= 1 })
        }
        // Marea: la primera con los pulmones vacíos, la del segundo 4 arriba del todo y las del medio, por el camino.
        let marea = Figuras.notas(.marea)
        try igual(marea.count, 10)
        try cerca(marea[0].lleno, 0, 1e-9)
        try cerca(marea[2].lleno, 0.5, 1e-9)
        try cerca(marea[4].lleno, 1, 1e-9)
        try esperar(marea[9].lleno > 0 && marea[9].lleno < 0.1)
        // Caja: las cuatro de sostener arriba van en lo alto de la curva, y las cuatro de abajo, en el piso.
        let caja = Figuras.notas(.caja)
        try igual(caja.count, 16)
        try igual(caja[4...7].map(\.lleno), [1, 1, 1, 1])
        try igual(caja[12...15].map(\.lleno), [0, 0, 0, 0])
    }

    prueba("En la ventana de las figuras, Alfa late tres veces y Theta dos") {
        let puntos = 2001
        func maximos(_ x: [Double]) -> Int {
            var n = 0
            for i in 1..<(x.count - 1) where x[i] > x[i - 1] && x[i] >= x[i + 1] && x[i] > 0.99 { n += 1 }
            return n
        }
        func ceros(_ x: [Double]) -> Int {
            var n = 0
            for i in 1..<(x.count - 1) where x[i] < x[i - 1] && x[i] <= x[i + 1] && x[i] < 0.01 { n += 1 }
            return n
        }
        guard case .binaural(let ai, let ad)? = Catalogo.calma("alfa")?.fuente,
              case .binaural(let ti, let td)? = Catalogo.calma("theta")?.fuente else { throw Falla(description: "faltan los binaurales") }
        let alfa = Figuras.latido(diferencia: ad - ai, segundos: Figuras.ventanaTonos, puntos: puntos)
        let theta = Figuras.latido(diferencia: td - ti, segundos: Figuras.ventanaTonos, puntos: puntos)
        // Entre un latido y el siguiente los dos tonos se anulan una vez.
        try igual(ceros(alfa), 3)
        try igual(ceros(theta), 2)
        try igual(maximos(alfa), 3)                    // además del que cae justo al comienzo
        try cerca(alfa[0], 1, 1e-12)
        try cerca(theta[0], 1, 1e-12)
        try cerca(theta[puntos - 1], 1, 1e-9)          // el de Theta cierra justo al final de la ventana
        try esperar(alfa.allSatisfy { $0 >= 0 && $0 <= 1 })
    }

    prueba("La suma de los dos tonos de Pulso late como dice su latido") {
        guard case .monoaural(let pulso, let desde, _, _)? = Catalogo.calma("pulso")?.fuente else { throw Falla(description: "Pulso no es monoaural") }
        let puntos = 4001
        let suma = Figuras.suma(desde - pulso / 2, desde + pulso / 2, segundos: Figuras.ventanaTonos, puntos: puntos)
        let latido = Figuras.latido(diferencia: pulso, segundos: Figuras.ventanaTonos, puntos: puntos)
        // La suma nunca se sale de su envolvente, y la toca.
        var toca = 0
        for i in 0..<puntos {
            try esperar(abs(suma[i]) <= latido[i] + 1e-9, "en \(i): \(suma[i]) frente a \(latido[i])")
            if latido[i] > 0.9 && abs(suma[i]) > latido[i] - 0.02 { toca += 1 }
        }
        try esperar(toca > 20, "la suma toca su envolvente \(toca) veces")
        // Un tono solo va de −1 a 1 y cruza por cero al comienzo.
        let tono = Figuras.tono(200, segundos: 0.01, puntos: 201)
        try cerca(tono[0], 0, 1e-12)
        try cerca(tono.max() ?? 0, 1, 1e-3)
        try cerca(tono.min() ?? 0, -1, 1e-3)
        try igual(Figuras.tono(200, segundos: 1, puntos: 1), [])
    }

    prueba("El espectro guardado de cada ruido es el que se mide al generarlo") {
        try igual(Figuras.octavas.count, 7)
        try igual(Figuras.octavas[3], 1000)
        for color in ColorRuido.allCases {
            let guardado = Figuras.bandas(color)
            try igual(guardado.count, Figuras.octavas.count)
            let medido = Figuras.bandas(de: color, frecuencia: f)
            for (a, b) in zip(guardado, medido) { try cerca(a, b, 0.05) }
            try cerca(guardado[3], 0, 1e-9)
        }
        // Manto cae 5 dB por octava, el rosa es parejo y el blanco sube 3: lo que dicen sus textos.
        try cerca(Figuras.pendiente(Figuras.bandas(.manto)), -5, 0.3)
        try cerca(Figuras.pendiente(Figuras.bandas(.rosa)), 0, 0.3)
        try cerca(Figuras.pendiente(Figuras.bandas(.blanco)), 3, 0.3)
        try esperar(Catalogo.calma("manto")!.queEs.contains("baja 5 decibeles por octava"))
        try esperar(Catalogo.calma("rosa")!.queEs.contains("la misma energía en cada octava"))
        try igual(Figuras.pendiente([]), 0)
        try cerca(Figuras.pendiente([0, 2, 4, 6]), 2, 1e-12)
    }

    prueba("La silueta guardada de cada grabación es la de su archivo") {
        try igual(Set(FigurasMedidas.siluetas.keys), Set(Catalogo.grabaciones.map(\.archivo)))
        for g in Catalogo.grabaciones {
            let muestra = try Muestra.cargar(URL(fileURLWithPath: "Recursos/Sonidos/\(g.archivo).m4a"), frecuencia: f)
            let medida = Figuras.silueta(de: muestra, frecuencia: f)
            let guardada = FigurasMedidas.siluetas[g.archivo] ?? []
            try igual(guardada.count, Figuras.barrasSilueta)
            try igual(medida.count, guardada.count)
            // El decodificador puede variar en el último bit de un sistema a otro: se acepta una diferencia mínima.
            for (a, b) in zip(guardada, medida) { try esperar(abs(Int(a) - Int(b)) <= 3, "\(g.archivo): \(a) frente a \(b)") }
            try igual(guardada.max(), 255)
            let dibujo = Figuras.silueta(g.archivo)
            try igual(dibujo.count, Figuras.barrasSilueta)
            try esperar(dibujo.allSatisfy { $0 >= 0 && $0 <= 1 })
        }
        try igual(Figuras.silueta("no-existe"), [])
        // El cuenco es un golpe: parte arriba y se apaga antes de que termine la ventana.
        let cuenco = Figuras.silueta(Catalogo.archivoCuenco)
        try esperar(cuenco[0] > 0.9 && cuenco[cuenco.count - 1] == 0)
        // El mar va y viene: tiene tramos casi en silencio y tramos a pleno. El arroyo es parejo: nunca se apaga.
        let mar = Figuras.silueta("mar"), arroyo = Figuras.silueta("arroyo")
        try esperar((mar.min() ?? 1) < 0.1 && (arroyo.min() ?? 0) > 0.15)
    }

    prueba("Una silueta resumida conserva los picos") {
        let x: [Double] = [0, 0.2, 1, 0.1, 0.3, 0.4, 0, 0.9]
        try igual(Figuras.resumir(x, a: 4), [0.2, 1, 0.4, 0.9])
        try igual(Figuras.resumir(x, a: 8), x)
        try igual(Figuras.resumir(x, a: 20), x)
        try igual(Figuras.resumir(x, a: 0), x)
        try igual(Figuras.resumir(x, a: 1), [1])
        let resumida = Figuras.resumir(Figuras.silueta("fogata"), a: 28)
        try igual(resumida.count, 28)
        try cerca(resumida.max() ?? 0, 1, 1e-9)
    }

    prueba("Una silueta sale del pico de cada tramo, y una grabación corta deja el resto vacío") {
        let cuadros = Int(0.5 * f)
        let m = muestraDePrueba(cuadros: cuadros) { i in i < cuadros / 2 ? 0.5 : 0.25 }
        let s = Figuras.silueta(de: m, segundos: 1, barras: 4, frecuencia: f)
        try igual(s, [255, 128, 0, 0])
        try igual(Figuras.silueta(de: muestraDePrueba(cuadros: 100) { _ in 0 }, segundos: 1, barras: 3, frecuencia: f), [0, 0, 0])
        try igual(Figuras.silueta(de: m, segundos: 1, barras: 0, frecuencia: f), [])
    }

    prueba("El minuto de cuenco que se dibuja trae sus toques y se apaga entre uno y otro") {
        guard case .toques(let archivo, let minimo, let maximo)? = Catalogo.calma("cuenco")?.fuente else { throw Falla(description: "Cuenco no es de toques") }
        let figura = Figuras.toques(archivo, cadaMinimo: minimo, cadaMaximo: maximo)
        try igual(figura.silueta.count, 150)
        try esperar((3...4).contains(figura.momentos.count), "\(figura.momentos.count) toques en un minuto")
        try esperar(figura.silueta.allSatisfy { $0 >= 0 && $0 <= 1 })
        // Justo en cada toque la silueta sube, y poco antes del siguiente ya va muy abajo.
        for (i, momento) in figura.momentos.enumerated() {
            let barra = Int(momento / 60 * 150)
            try esperar(figura.silueta[barra] > 0.55, "toque \(i): \(figura.silueta[barra])")
            if i > 0 { try esperar(figura.silueta[barra - 2] < 0.2, "antes del toque \(i): \(figura.silueta[barra - 2])") }
        }
        try igual(Figuras.toques(archivo, cadaMinimo: minimo, cadaMaximo: maximo, barras: 0).silueta, [])
    }

    prueba("Los números se escriben con coma y sin decimales de sobra") {
        try igual(Figuras.numero(9.3), "9,3")
        try igual(Figuras.numero(6), "6")
        try igual(Figuras.numero(209.3), "209,3")
        try igual(Figuras.numero(9.299999999999983), "9,3")
        try igual(Figuras.numero(3.75, decimales: 2), "3,75")
        try igual(Figuras.numero(3.75, decimales: 0), "4")
        try igual(Figuras.numero(-5.05), "-5,1")
        try igual(Figuras.numero(0.04), "0")
    }

    prueba("Los toques del cuenco que se dibujan son los que suenan") {
        guard case .toques(_, let minimo, let maximo)? = Catalogo.calma("cuenco")?.fuente else { throw Falla(description: "Cuenco no es de toques") }
        let segundos = 90.0
        let plan = VozGolpes.toques(cadaMinimo: minimo, cadaMaximo: maximo, frecuencia: f, hasta: segundos)
        try esperar(plan.count >= 4 && plan.count <= 6, "\(plan.count) toques en \(segundos) s")
        try cerca(plan[0].segundo, 0.25, 1e-9)
        for i in 1..<plan.count {
            let entre = plan[i].segundo - plan[i - 1].segundo
            try esperar(entre >= minimo && entre <= maximo, "\(entre) s entre dos toques")
        }
        try esperar(plan.allSatisfy { $0.nivel >= 0.62 && $0.nivel <= 1 })
        // La voz de verdad, con un golpe de un solo cuadro: cada toque deja un cuadro encendido justo donde dice el plan.
        let golpe = muestraDePrueba(cuadros: 1) { _ in 0.5 }
        let voz = viva(VozGolpes(muestra: golpe, cadaMinimo: minimo, cadaMaximo: maximo, frecuencia: f))
        let (a, _) = generar(voz, segundos: segundos)
        let encendidos = a.indices.filter { a[$0] != 0 }
        try igual(encendidos.count, plan.count)
        for (cuadro, toque) in zip(encendidos, plan) {
            try igual(cuadro, Int((toque.segundo * f).rounded()))
            try cerca(Double(a[cuadro]) / (0.5 * Double(golpe.ganancia) * 32_768), toque.nivel, 1e-3)
        }
    }
}
