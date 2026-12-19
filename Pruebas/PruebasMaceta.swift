import CoreGraphics
import Foundation

/// Un dibujo hecho en memoria, a un píxel por punto y sobre blanco, para comparar lo que queda pintado.
private func pintar(ancho: Int, alto: Int, _ dibujo: (CGContext) -> Void) throws -> [UInt8] {
    guard let ctx = CGContext(data: nil, width: ancho, height: alto, bitsPerComponent: 8, bytesPerRow: ancho * 4,
                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
          let datos = ctx.data else { throw Falla(description: "no se pudo crear el lienzo") }
    ctx.setFillColor(DibujoMaceta.papel)
    ctx.fill(CGRect(x: 0, y: 0, width: ancho, height: alto))
    dibujo(ctx)
    return Array(UnsafeBufferPointer(start: datos.assumingMemoryBound(to: UInt8.self), count: ancho * alto * 4))
}

/// Cuántos píxeles cambian entre dos dibujos del mismo tamaño.
private func distintos(_ a: [UInt8], _ b: [UInt8], tolerancia: Int = 6) -> Int {
    var n = 0
    for i in stride(from: 0, to: min(a.count, b.count), by: 4)
    where abs(Int(a[i]) - Int(b[i])) > tolerancia || abs(Int(a[i + 1]) - Int(b[i + 1])) > tolerancia
        || abs(Int(a[i + 2]) - Int(b[i + 2])) > tolerancia { n += 1 }
    return n
}

/// Los píxeles que no son blancos: dónde hay tinta o rojo.
private func pintados(_ a: [UInt8], ancho: Int) -> (cuantos: Int, minX: Int, maxX: Int, minFila: Int, maxFila: Int) {
    var n = 0, minX = Int.max, maxX = -1, minF = Int.max, maxF = -1
    for i in stride(from: 0, to: a.count, by: 4) where a[i] < 250 || a[i + 1] < 250 || a[i + 2] < 250 {
        let x = (i / 4) % ancho, fila = (i / 4) / ancho
        n += 1
        minX = min(minX, x); maxX = max(maxX, x); minF = min(minF, fila); maxF = max(maxF, fila)
    }
    return (n, minX, maxX, minF, maxF)
}

func pruebasMaceta() {
    print("\nLa maceta")
    let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)
    func t(_ s: Double) -> Date { t0.addingTimeInterval(s) }

    // MARK: Qué cuenta como una pausa

    prueba("Recién abierta no lleva pausas; la cuenta guardada vuelve como estaba") {
        try igual(Conductor().pausas, 0)
        try igual(Conductor(Preferencias(), pausas: 37).pausas, 37)
        try igual(Conductor(Preferencias(), pausas: -4).pausas, 0)
    }

    prueba("Una pausa que llega a su cuenco suma una, y solo una") {
        var c = Conductor(Preferencias(), pausas: 8)
        _ = c.alternar(en: t0)
        try igual(c.tic(en: t(299)), [])
        try igual(c.pausas, 8)
        try igual(c.tic(en: t(300)), [.campana, .callar(fundido: Fundido.final)])
        try igual(c.pausas, 9)
        try igual(c.tic(en: t(301)), [])
        try igual(c.pausas, 9)
    }

    prueba("Parar antes del cuenco no suma, por larga que fuera la pausa") {
        var c = Conductor(Preferencias(minutos: 15))
        _ = c.alternar(en: t0)
        _ = c.alternar(en: t(14 * 60))
        try esperar(!c.sonando)
        try igual(c.pausas, 0)
    }

    prueba("Cambiar los minutos reinicia la pausa: cuenta cuando llega al cuenco nuevo") {
        var c = Conductor()
        _ = c.alternar(en: t0)
        c.fijarMinutos(3, en: t(200))
        try igual(c.tic(en: t(300)), [])
        try igual(c.pausas, 0)
        try igual(c.tic(en: t(380)), [.campana, .callar(fundido: Fundido.final)])
        try igual(c.pausas, 1)
    }

    prueba("Una pausa sin fin suma si la paran después de tres minutos, y no antes") {
        try igual(Maceta.minimoSinFin, 180)
        var c = Conductor(Preferencias(minutos: 0))
        _ = c.alternar(en: t0)
        try igual(c.tic(en: t(3600)), [])
        try igual(c.pausas, 0)
        _ = c.alternar(en: t(3600))
        try igual(c.pausas, 1)
        _ = c.alternar(en: t(4000))
        _ = c.alternar(en: t(4179))
        try igual(c.pausas, 1)
        _ = c.alternar(en: t(5000))
        _ = c.alternar(en: t(5180))
        try igual(c.pausas, 2)
    }

    prueba("Sin fin, desconectar el último sonido vale como parar; uno que falla no suma") {
        var c = Conductor(Preferencias(minutos: 0))
        _ = c.alternar(en: t0)
        _ = c.tocar("marea", en: t(200))
        try esperar(!c.sonando)
        try igual(c.pausas, 1)
        var d = Conductor(Preferencias(minutos: 0))
        _ = d.alternar(en: t0)
        _ = d.fallo("marea", "No pude leer la grabación.")
        try esperar(!d.sonando)
        try igual(d.pausas, 0)
    }

    prueba("Una pausa que se corta sola no suma: ni la sin fin ni la que iba a terminar") {
        var c = Conductor(Preferencias(minutos: 0))
        _ = c.alternar(en: t0)
        _ = c.interrumpir("La salida de audio cambió.")
        try esperar(!c.sonando)
        try igual(c.pausas, 0)
        var d = Conductor()
        _ = d.alternar(en: t0)
        _ = d.interrumpir()
        try igual(d.tic(en: t(400)), [])
        try igual(d.pausas, 0)
    }

    prueba("La cuenta no viaja con las preferencias: se guarda aparte") {
        var c = Conductor(Preferencias(), pausas: 5)
        _ = c.alternar(en: t0)
        _ = c.tic(en: t(300))
        try igual(c.pausas, 6)
        let texto = String(decoding: c.preferencias.datos, as: UTF8.self)
        try esperar(!texto.contains("pausas"), texto)
        try esperar(Maceta.clave != Preferencias.clave)
        try esperar(Maceta.clavePorVer != Maceta.clave && Maceta.clavePorVer != Preferencias.clave)
        // Las mismas preferencias con otra cuenta son otro estado: quien mira el conductor nota la hoja nueva.
        try esperar(Conductor(c.preferencias, pausas: 6) != Conductor(c.preferencias, pausas: 7))
    }

    // MARK: Lo que se dibuja con cada cuenta

    prueba("Sin pausas hay un macetero con su yema; cada pausa suma una hoja y con la 14 florece") {
        try igual(Maceta.estado(pausas: 0), Maceta.Estado())
        try igual(Maceta.estado(pausas: -3), Maceta.Estado())
        try igual(Maceta.hojas, DibujoMaceta.ranuras.count)
        for n in 1...Maceta.hojas {
            let e = Maceta.estado(pausas: n)
            try igual(e.hoja, n)
            try igual(e.indice, 0)
            try igual(e.repisa, 0)
            try cerca(e.hojas, Double(n), 1e-9)
            try cerca(e.flor, n == Maceta.hojas ? 1 : 0, 1e-9)
            try cerca(e.vieja, 0, 1e-9)
            try cerca(e.entra, 1, 1e-9)
        }
    }

    prueba("La pausa 15 siembra otra maceta y la florecida pasa a la repisa") {
        let antes = Maceta.estado(pausas: 15, avance: 0), despues = Maceta.estado(pausas: 15)
        try igual(despues.hoja, 1)
        try igual(despues.indice, 1)
        try igual(despues.repisa, 1)
        // Al empezar se ve entera la que floreció y todavía no asoma en la repisa; al terminar, al revés.
        try cerca(antes.vieja, 1, 1e-9)
        try cerca(antes.entra, 0, 1e-9)
        try cerca(antes.hojas, 0, 1e-9)
        try cerca(despues.vieja, 0, 1e-9)
        try cerca(despues.entra, 1, 1e-9)
        try cerca(despues.hojas, 1, 1e-9)
        // La florecida termina de irse antes de que la hoja nueva termine de salir.
        try cerca(Maceta.estado(pausas: 15, avance: 0.4).vieja, 0, 1e-9)
        try esperar(Maceta.estado(pausas: 15, avance: 0.4).hojas < 0.5)
    }

    prueba("A medio brote la hoja va saliendo, y la flor abre en la segunda mitad") {
        try cerca(Maceta.estado(pausas: 9, avance: 0).hojas, 8, 1e-9)
        try cerca(Maceta.estado(pausas: 9, avance: 0.5).hojas, 8.5, 1e-9)
        try cerca(Maceta.estado(pausas: 9, avance: 1).hojas, 9, 1e-9)
        try cerca(Maceta.estado(pausas: 14, avance: 0.45).flor, 0, 1e-9)
        try esperar(Maceta.estado(pausas: 14, avance: 0.7).flor > 0.3)
        try cerca(Maceta.estado(pausas: 14, avance: 1).flor, 1, 1e-9)
        // Un avance fuera de rango, o que no es un número, no rompe nada.
        try igual(Maceta.estado(pausas: 9, avance: 7), Maceta.estado(pausas: 9))
        try igual(Maceta.estado(pausas: 9, avance: -2), Maceta.estado(pausas: 9, avance: 0))
        try igual(Maceta.estado(pausas: 9, avance: .nan), Maceta.estado(pausas: 9))
    }

    prueba("No hay una última maceta: la cuenta sigue y la repisa crece") {
        let e = Maceta.estado(pausas: 14 * 1000 + 3)
        try igual(e.indice, 1000)
        try igual(e.repisa, 1000)
        try igual(e.hoja, 3)
        try igual(Maceta.estado(pausas: 28).repisa, 1)
        try igual(Maceta.estado(pausas: 29).repisa, 2)
    }

    // MARK: Lo que dice

    prueba("La ventanita dice cuántas pausas van; la repisa, cuántas macetas guarda") {
        try igual(Maceta.cuenta(0), "Sin pausas todavía")
        try igual(Maceta.cuenta(1), "1 pausa")
        try igual(Maceta.cuenta(2), "2 pausas")
        try igual(Maceta.cuenta(1500), "1500 pausas")
        try igual(Maceta.total(repisa: 1), "1 maceta · 14 pausas")
        try igual(Maceta.total(repisa: 14), "14 macetas · 196 pausas")
        try esperar(Maceta.repisaVacia.contains("pausa 15"))
        try igual(Maceta.descripcion(0), "Sin hojas todavía.")
        try igual(Maceta.descripcion(9), "Hoja 9 de 14.")
        try igual(Maceta.descripcion(14), "Floreció.")
        try igual(Maceta.descripcion(15), "Hoja 1 de 14. Hay 1 maceta en la repisa.")
        try igual(Maceta.descripcion(37), "Hoja 9 de 14. Hay 2 macetas en la repisa.")
        for texto in [Maceta.repisaVacia, Maceta.descripcion(0), Maceta.descripcion(37)] {
            try revisarForma(texto, donde: "maceta")
        }
        for texto in [Maceta.cuenta(0), Maceta.cuenta(9), Maceta.total(repisa: 3)] {
            try revisarForma(texto, donde: "maceta", punto: false)
        }
    }

    prueba("Con dos sonidos, la cabecera tiene una frase corta para cuando no cabe la larga") {
        var c = Conductor(Preferencias(mezcla: ["fogata", "cuenco"]))
        try igual(c.estadoBreve(en: t0), "En silencio")
        _ = c.alternar(en: t0)
        try igual(c.estado(en: t(1)), "Suenan Fogata y Cuenco")
        try igual(c.estadoBreve(en: t(1)), "Suenan 2 sonidos")
        // En los demás casos es la misma frase.
        var d = Conductor(Preferencias(mezcla: ["marea", "arroyo"]))
        _ = d.alternar(en: t0)
        try igual(d.estadoBreve(en: t(1)), d.estado(en: t(1)))
        var e = Conductor(Preferencias(mezcla: ["arroyo", "aves", "rosa"]))
        _ = e.alternar(en: t0)
        try igual(e.estadoBreve(en: t(1)), "Suenan 3 sonidos")
    }

    // MARK: Dónde va cada cosa

    prueba("En la cabecera se ven hasta cinco macetas florecidas; de las demás habla un número") {
        let c = Maceta.Cabecera.self
        try igual([0, 3, 5, 9].map(c.chicas), [0, 3, 5, 5])
        try igual([0, 5, 6, 107].map(c.demas), [0, 0, 1, 102])
        try esperar(c.rotuloDemas(5) == nil)
        try igual(c.rotuloDemas(6), "+1")
        try igual(c.rotuloDemas(107), "+102")
        // El grupo crece con la repisa y deja de crecer cuando ya no entran más a la vista.
        try igual(c.ancho(repisa: 0), c.planta)
        let anchos = (0...6).map(c.ancho)
        try esperar(anchos == anchos.sorted() && Set(anchos).count == anchos.count, "\(anchos)")
        try igual(c.ancho(repisa: 6), c.ancho(repisa: 14))
        try esperar(c.ancho(repisa: 15) > c.ancho(repisa: 14))
        // Las chicas no pisan el lugar de la que crece, ni se pisan entre sí, ni se salen del grupo.
        let ancho = c.ancho(repisa: 5)
        try esperar(c.centroChica(0, ancho: ancho) + 7 <= ancho - c.planta)
        try cerca(c.centroChica(0, ancho: ancho) - c.centroChica(1, ancho: ancho), c.paso, 1e-9)
        try esperar(c.paso >= 14 && c.centroChica(4, ancho: ancho) - 7 >= 0)
        // El número queda entero dentro del grupo: siete puntos por signo alcanzan.
        let conNumero = c.ancho(repisa: 107)
        try esperar(c.bordeDemas(ancho: conNumero) - 7 * 4 >= 0)
        try esperar(c.bordeDemas(ancho: conNumero) < c.centroChica(4, ancho: conNumero) - 7)
        try cerca(c.escala, 0.626, 0.001)
    }

    prueba("A la izquierda del grupo cabe la frase más larga de la cabecera hasta con 14 macetas guardadas") {
        // Medido con la letra del panel (12,5): el logotipo mide 135 puntos y "Suenan Fogata y Cuenco", 146.
        // Van separados por 8 puntos al menos, y la frase queda a 8 del grupo.
        let logotipo = 135.0, frase = 146.0, panel = 540.0, margen = 22.0
        for repisa in 0...14 {
            let libre = panel - 2 * margen - logotipo - 8 - 8 - Double(Maceta.Cabecera.ancho(repisa: repisa))
            try esperar(libre >= frase, "con \(repisa) macetas quedan \(libre) puntos")
        }
    }

    prueba("En la repisa van seis macetas por tabla; vacía, se ve una tabla") {
        try igual([0, 1, 6, 7, 12, 14].map(Maceta.Repisa.tablas), [1, 1, 1, 2, 2, 3])
        try igual(Maceta.Repisa.porTabla, 6)
        // Una maceta completa, a la escala de la repisa, cabe en el alto de una tabla y en su sexto del ancho.
        try esperar(DibujoMaceta.caja.height * Maceta.Repisa.escala <= Maceta.Repisa.altoTabla)
        try esperar(DibujoMaceta.caja.width * Maceta.Repisa.escala <= 460 / 6)
    }

    // MARK: El dibujo

    prueba("Las hojas salen de a una, hasta 14, y la planta completa cabe en su caja con flor y todo") {
        try igual(DibujoMaceta.hojas(0, indice: 0).count, 0)
        try igual(DibujoMaceta.hojas(8.3, indice: 0).count, 9)
        try igual(DibujoMaceta.hojas(14, indice: 0).count, 14)
        try igual(DibujoMaceta.hojas(40, indice: 0).count, 14)
        let caja = DibujoMaceta.caja
        for indice in 0..<30 {
            for h in DibujoMaceta.hojas(14, indice: indice) {
                let x = Double(h.punta.x) + Double(h.rumbo.dx) * h.largo, y = Double(h.punta.y) + Double(h.rumbo.dy) * h.largo
                try esperar(abs(x) <= caja.width / 2 && y >= 0 && y <= caja.height, "maceta \(indice): una hoja llega a (\(x), \(y))")
            }
            // La flor: su centro más lo que abren los pétalos.
            let cima = DibujoMaceta.altoFlor(1, indice: indice) + 2.4 * 1.22 * (1.28 + 0.86)
            try esperar(cima <= caja.height, "maceta \(indice): la flor llega a \(cima)")
            let m = DibujoMaceta.macetero(indice)
            try esperar(m.borde <= caja.width / 2 && m.abajo < m.arriba && m.arriba < m.borde)
        }
    }

    prueba("Una hoja brota chica, con un pequeño rebote, y termina de crecer en las cuatro pausas que siguen") {
        try cerca(DibujoMaceta.rebote(0), 0, 1e-9)
        try cerca(DibujoMaceta.rebote(1), 1, 1e-9)
        try esperar((1...9).contains { DibujoMaceta.rebote(Double($0) / 10) > 1 })
        let recien = DibujoMaceta.hojas(8.03, indice: 0)[8], nueva = DibujoMaceta.hojas(9, indice: 0)[8]
        let madura = DibujoMaceta.hojas(13, indice: 0)[8]
        try esperar(recien.largo < 2 && nueva.largo > 8, "\(recien.largo), \(nueva.largo)")
        try cerca(nueva.madura, 0.25, 1e-9)
        try cerca(madura.madura, 1, 1e-9)
        try esperar(madura.largo > nueva.largo)
        // Lo que ya creció no cambia cuando sale la siguiente.
        try igual(DibujoMaceta.hojas(14, indice: 0)[0], DibujoMaceta.hojas(13, indice: 0)[0])
    }

    prueba("Los tres maceteros se turnan y cada maceta sale espejada respecto de la anterior") {
        try igual(DibujoMaceta.maceteros.count, 3)
        try esperar(DibujoMaceta.macetero(0) != DibujoMaceta.macetero(1) && DibujoMaceta.macetero(1) != DibujoMaceta.macetero(2))
        try igual(DibujoMaceta.macetero(3), DibujoMaceta.macetero(0))
        try esperar(DibujoMaceta.hojas(14, indice: 0)[0].punta.x < 0 && DibujoMaceta.hojas(14, indice: 1)[0].punta.x > 0)
        // Dos macetas con el mismo macetero no son idénticas: las hojas cambian un poco de lugar.
        try esperar(DibujoMaceta.hojas(14, indice: 0) != DibujoMaceta.hojas(14, indice: 6))
    }

    prueba("El borde del macetero mide puntos enteros a todo tamaño, para verse nítido en cualquier pantalla") {
        for k in [0.3, 0.5, Maceta.Cabecera.escala, 0.953, 1.2, 2] as [CGFloat] {
            let g = DibujoMaceta.grosor(k)
            try esperar(g >= 1 && g == g.rounded(), "a escala \(k) mide \(g)")
        }
        // A la escala de la cabecera, la fila de abajo del macetero es tinta pura de lado a lado, no un gris.
        let datos = try pintar(ancho: 40, alto: 30) { ctx in
            DibujoMaceta.dibujar(en: ctx, base: CGPoint(x: 20, y: 0), escala: Maceta.Cabecera.escala, hojas: 0, flor: 0, indice: 0, sube: 1)
        }
        // La fila de más abajo del dibujo es la última del arreglo.
        let fila = 29, m = DibujoMaceta.macetero(0)
        let medio = Int((CGFloat(m.abajo) * Maceta.Cabecera.escala).rounded(.down)) - 1
        for x in (20 - medio)..<(20 + medio) {
            let i = (fila * 40 + x) * 4
            try esperar(datos[i] < 40 && datos[i + 1] < 40 && datos[i + 2] < 40, "el píxel \(x) vale \(datos[i])")
        }
    }

    prueba("La maceta se dibuja igual hacia arriba que hacia abajo, y una florecida trae rojo") {
        let alto = 110, ancho = 140
        let arriba = try pintar(ancho: ancho, alto: alto) { ctx in
            DibujoMaceta.dibujar(en: ctx, base: CGPoint(x: 70, y: 4), escala: 1, hojas: 14, flor: 1, indice: 0, sube: 1)
        }
        let abajo = try pintar(ancho: ancho, alto: alto) { ctx in
            // El mismo dibujo con el contexto dado vuelta, como los de SwiftUI.
            ctx.translateBy(x: 0, y: CGFloat(alto))
            ctx.scaleBy(x: 1, y: -1)
            DibujoMaceta.dibujar(en: ctx, base: CGPoint(x: 70, y: CGFloat(alto) - 4), escala: 1, hojas: 14, flor: 1, indice: 0, sube: -1)
        }
        try igual(distintos(arriba, abajo), 0)
        let p = pintados(arriba, ancho: ancho)
        try esperar(p.cuantos > 1500 && p.minX >= 4 && p.maxX <= 135, "\(p)")
        let rojos = stride(from: 0, to: arriba.count, by: 4).filter { arriba[$0] > 200 && arriba[$0 + 1] < 90 && arriba[$0 + 2] < 90 }.count
        try esperar(rojos > 40, "\(rojos) píxeles rojos")
    }

    // MARK: El final de la pausa en la ventanita

    prueba("El final dura lo que tarda la línea en bajar más el brote, y con movimiento reducido es más corto") {
        try cerca(Maceta.Final.movimiento, Maceta.Final.baja + Maceta.brote, 1e-9)
        try cerca(Maceta.Final.despedida, Maceta.Final.aquieta + Maceta.Final.movimiento + Maceta.Final.queda, 1e-9)
        try esperar(Maceta.Final.despedidaQuieta < Maceta.Final.despedida && Maceta.Final.despedidaQuieta >= 2)
        try esperar(Maceta.Final.despedida < 7, "la ventanita no se queda más de unos segundos")
    }

    let caja = CGRect(x: 0, y: 0, width: 148, height: 132)
    func final(_ pausas: Int, a segundos: Double, quieto: Bool = false) throws -> [UInt8] {
        try pintar(ancho: 148, alto: 132) { ctx in
            DibujoMaceta.final(en: ctx, caja: caja, pausas: pausas, a: segundos, sinMovimiento: quieto)
        }
    }

    prueba("El final parte exactamente de la onda cuando ya es una línea: la misma línea y el mismo punto") {
        // Al parar, la onda se aplana y el seguidor la deja así, sin vida, un instante antes de volver a la marca.
        var seguidor = SeguidorOnda()
        var senal = seguidor.paso(MomentoOnda(suena: true, lento: 0.6), dt: 1.0 / 30)
        for _ in 0..<40 where senal.viva { senal = seguidor.paso(MomentoOnda(suena: false), dt: 1.0 / 30) }
        try esperar(!senal.viva && senal.amplitud < 0.015, "\(senal)")
        // Con esa amplitud la onda se levanta menos de un píxel: a la vista es la línea plana de la que parte el final.
        let casi = try pintar(ancho: 148, alto: 132) { ctx in
            DibujoOnda.dibujar(senal, en: ctx, caja: caja, icono: false, tinta: DibujoMarca.tinta, rojo: DibujoMarca.rojo)
        }
        let plana = try pintar(ancho: 148, alto: 132) { ctx in
            DibujoOnda.dibujar(SenalOnda(viva: false, amplitud: 0), en: ctx, caja: caja, icono: false,
                               tinta: DibujoMarca.tinta, rojo: DibujoMarca.rojo)
        }
        try esperar(distintos(casi, plana, tolerancia: 128) == 0)
        for pausas in [1, 9, 14, 15] { try igual(distintos(plana, try final(pausas, a: 0)), 0) }
    }

    prueba("Al terminar, el final queda quieto, y es el mismo cuadro que con el movimiento reducido") {
        let fin = Maceta.Final.movimiento
        for pausas in [1, 9, 14, 15, 43] {
            let ultimo = try final(pausas, a: fin)
            try igual(distintos(ultimo, try final(pausas, a: fin + 5)), 0)
            try igual(distintos(ultimo, try final(pausas, a: 0, quieto: true)), 0)
            try igual(distintos(ultimo, try final(pausas, a: 1.3, quieto: true)), 0)
        }
    }

    prueba("En el final la maceta queda apoyada en el suelo, centrada y dentro de la caja de la onda") {
        let m = DibujoMaceta.medidasFinal(en: caja)
        try igual(m.base, CGPoint(x: 74, y: 20))
        try cerca(Double(m.escala), 0.953, 0.001)
        try igual(m.suelo.desde, 20)
        try igual(m.suelo.hasta, 128)
        // La línea del suelo, de tres puntos, termina justo donde se apoya el macetero.
        try cerca(Double(m.suelo.y) + 1.5, Double(m.base.y), 1e-9)
        let p = pintados(try final(14, a: Maceta.Final.movimiento), ancho: 148)
        // Nada toca los bordes, y lo de más abajo es el suelo (las filas se cuentan desde arriba).
        try esperar(p.minX >= 6 && p.maxX <= 141 && p.minFila >= 6, "\(p)")
        try igual(p.maxFila, 132 - 17 - 1)
    }

    prueba("La hoja nueva sale después de que la maceta llegó: antes se ve la planta como estaba") {
        // Al terminar de bajar la línea, la maceta de la pausa 9 tiene ocho hojas; al final, nueve.
        let llego = try final(9, a: Maceta.Final.baja), fin = try final(9, a: Maceta.Final.movimiento)
        let ocho = try final(8, a: Maceta.Final.movimiento)
        try igual(distintos(llego, ocho), 0)
        try esperar(distintos(llego, fin) > 30)
        // La pausa 15 muestra primero la que floreció y termina con el macetero nuevo y su primera hoja.
        try igual(distintos(try final(15, a: Maceta.Final.baja), try final(14, a: Maceta.Final.movimiento)), 0)
        let sembrada = pintados(try final(15, a: Maceta.Final.movimiento), ancho: 148).cuantos
        let florecida = pintados(try final(14, a: Maceta.Final.movimiento), ancho: 148).cuantos
        try esperar(sembrada < florecida / 3, "\(sembrada) y \(florecida)")
    }
}
