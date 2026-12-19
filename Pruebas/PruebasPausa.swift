import Foundation

func pruebasPausa() {
    print("\nPausa, volumen y reloj")

    prueba("Las duraciones que no existen vuelven a la de siempre") {
        try igual(Pausa.valida(10), 10)
        try igual(Pausa.valida(0), 0)
        try igual(Pausa.valida(7), Pausa.porDefecto)
        try igual(Pausa.valida(-3), Pausa.porDefecto)
        try esperar(Pausa.opciones.contains(Pausa.porDefecto))
    }

    prueba("Los minutos se leen bien, también sin fin") {
        try igual(Pausa.rotulo(5), "5")
        try igual(Pausa.rotulo(0), "∞")
        try igual(Pausa.descripcion(0), "Sin fin")
        try igual(Pausa.descripcion(1), "1 minuto")
        try igual(Pausa.descripcion(15), "15 minutos")
    }

    prueba("El volumen sigue una curva pareja en decibeles") {
        try igual(Volumen.ganancia(0), 0)
        try cerca(Volumen.ganancia(1), 1, 1e-9)
        try cerca(20 * log10(Volumen.ganancia(0.5)), -Volumen.rango / 2, 1e-6)
        try cerca(20 * log10(Volumen.ganancia(0.75)), -Volumen.rango / 4, 1e-6)
        // Nunca baja al subir el deslizador, y fuera de rango se queda en los extremos.
        var anterior = -1.0
        for i in 0...100 {
            let g = Volumen.ganancia(Double(i) / 100)
            try esperar(g >= anterior)
            anterior = g
        }
        try igual(Volumen.ganancia(-1), 0)
        try cerca(Volumen.ganancia(4), 1, 1e-9)
        try esperar(Volumen.porDefecto > 0 && Volumen.porDefecto <= 1)
    }

    prueba("El reloj cuenta hacia atrás redondeando hacia arriba") {
        try igual(Reloj.cuentaAtras(300), "5:00")
        try igual(Reloj.cuentaAtras(247), "4:07")
        try igual(Reloj.cuentaAtras(246.2), "4:07")
        try igual(Reloj.cuentaAtras(0.2), "0:01")
        try igual(Reloj.cuentaAtras(0), "0:00")
        try igual(Reloj.cuentaAtras(-5), "0:00")
        try igual(Reloj.cuentaAtras(900), "15:00")
    }

    prueba("El reloj sin fin cuenta hacia adelante como un cronómetro") {
        try igual(Reloj.transcurrido(0), "0:00")
        try igual(Reloj.transcurrido(59.9), "0:59")
        try igual(Reloj.transcurrido(247.9), "4:07")
        try igual(Reloj.transcurrido(3725), "62:05")
    }

    prueba("Una pausa sabe cuánto le queda y cuándo terminó") {
        let t0 = Date(timeIntervalSinceReferenceDate: 1000)
        let s = Sesion(inicio: t0, fin: t0.addingTimeInterval(300), inicioGuia: t0)
        try igual(s.restante(en: t0.addingTimeInterval(48)), 252)
        try igual(s.reloj(en: t0.addingTimeInterval(48)), "4:12")
        try esperar(!s.termino(en: t0.addingTimeInterval(299.9)))
        try esperar(s.termino(en: t0.addingTimeInterval(300)))
        try igual(s.restante(en: t0.addingTimeInterval(400)), 0)
        // Si el reloj del Mac retrocede, no se rompe.
        try igual(s.transcurrido(en: t0.addingTimeInterval(-10)), 0)
    }

    prueba("Una pausa sin fin no termina y muestra lo que lleva") {
        let t0 = Date(timeIntervalSinceReferenceDate: 1000)
        let s = Sesion(inicio: t0, fin: nil, inicioGuia: t0)
        try esperar(s.restante(en: t0.addingTimeInterval(5000)) == nil)
        try esperar(!s.termino(en: t0.addingTimeInterval(1e7)))
        try igual(s.reloj(en: t0.addingTimeInterval(72.5)), "1:12")
    }

    prueba("Los fundidos van de lo breve a lo largo y nunca son de golpe") {
        try esperar(Fundido.corte > 0 && Fundido.corte < Fundido.salida && Fundido.salida < Fundido.parada)
        try esperar(Fundido.parada <= Fundido.cambio && Fundido.cambio <= Fundido.entrada && Fundido.entrada < Fundido.final)
        // De una guía de respirar a otra: la que sale termina antes de que la nueva toque su primera nota,
        // aunque el sonido se pida en los bloques más largos que admite el mezclador.
        try esperar(Fundido.relevoGuia > Fundido.corte && Fundido.relevoGuia < Fundido.parada)
        try esperar(Fundido.relevoGuia + Double(Mezclador.bloqueMaximo) / frecuenciaDePrueba < VozGuia.espera)
    }
}

func pruebasRespiracion() {
    print("\nRespiración")

    prueba("Marea son seis respiraciones por minuto: 4 segundos adentro y 6 afuera") {
        let p = PatronRespiracion.lenta(inhalar: 4, exhalar: 6)
        try igual(p.ciclo, 10)
        try igual(p.porMinuto, 6)
        try igual(p.estado(en: 0).rotulo, "Inhala")
        try cerca(p.estado(en: 0).lleno, 0, 1e-9)
        try cerca(p.estado(en: 2).lleno, 0.5, 1e-9)
        try igual(p.estado(en: 3.99).tipo, .inhalar)
        try igual(p.estado(en: 4).tipo, .exhalar)
        try igual(p.estado(en: 4).rotulo, "Exhala")
        try cerca(p.estado(en: 4).lleno, 1, 1e-9)
        try cerca(p.estado(en: 7).lleno, 0.5, 1e-9)
        try cerca(p.estado(en: 9.999).lleno, 0, 1e-5)
    }

    prueba("El ciclo se repite, también con tiempos negativos") {
        let p = PatronRespiracion.lenta(inhalar: 4, exhalar: 6)
        try igual(p.estado(en: 12.5), p.estado(en: 2.5))
        try igual(p.estado(en: 1000 + 6), p.estado(en: 6))
        try igual(p.estado(en: -3).tipo, .exhalar)
        try cerca(p.estado(en: -3).lleno, p.estado(en: 7).lleno, 1e-9)
    }

    prueba("El suspiro inhala en dos tiempos y exhala largo") {
        let p = PatronRespiracion.suspiro(primera: 2, segunda: 1, exhalar: 6, descanso: 1)
        try igual(p.ciclo, 10)
        try igual(p.estado(en: 1).rotulo, "Inhala")
        try igual(p.estado(en: 2.5).rotulo, "Un poco más")
        try igual(p.estado(en: 2.5).tipo, .inhalar)
        try esperar(p.estado(en: 2.5).lleno > 0.72 && p.estado(en: 2.5).lleno < 1)
        try igual(p.estado(en: 3).rotulo, "Exhala")
        try cerca(p.estado(en: 3).lleno, 1, 1e-9)
        try igual(p.estado(en: 9.5).rotulo, "Exhala")
        try cerca(p.estado(en: 9.5).lleno, 0, 1e-9)
        // La exhalación dura más que las dos inhalaciones juntas.
        try esperar(p.tramos[2].segundos > p.tramos[0].segundos + p.tramos[1].segundos)
    }

    prueba("La caja son cuatro partes iguales: inhalar, sostener, exhalar y sostener") {
        let p = PatronRespiracion.caja(lado: 4)
        try igual(p.ciclo, 16)
        try cerca(p.porMinuto, 3.75, 1e-9)
        try igual(p.tramos.map(\.segundos), [4, 4, 4, 4])
        try igual(p.tramos.map(\.tipo), [.inhalar, .sostener, .exhalar, .sostener])
        try igual(p.estado(en: 2).rotulo, "Inhala")
        try cerca(p.estado(en: 2).lleno, 0.5, 1e-9)
        try igual(p.estado(en: 4).rotulo, "Sostén")
        for t in [4.0, 6, 7.99] { try cerca(p.estado(en: t).lleno, 1, 1e-9) }
        try igual(p.estado(en: 10).rotulo, "Exhala")
        try cerca(p.estado(en: 10).lleno, 0.5, 1e-9)
        try igual(p.estado(en: 12).rotulo, "Sostén")
        for t in [12.0, 14, 15.99] { try cerca(p.estado(en: t).lleno, 0, 1e-9) }
        try igual(p.estado(en: 16).rotulo, "Inhala")
        // Con otro lado, lo mismo a otra velocidad.
        try igual(PatronRespiracion.caja(lado: 5).ciclo, 20)
    }

    prueba("El llenado nunca salta, ni entre tramos ni al dar la vuelta") {
        for p in [PatronRespiracion.lenta(inhalar: 4, exhalar: 6), .suspiro(primera: 2, segunda: 1, exhalar: 6, descanso: 1),
                  .caja(lado: 4)] {
            var t = 0.0
            while t < p.ciclo * 2 {
                let a = p.estado(en: t).lleno, b = p.estado(en: t + 0.01).lleno
                try esperar(abs(a - b) < 0.02, "salta de \(a) a \(b) a los \(t) s")
                try esperar(a >= 0 && a <= 1)
                t += 0.01
            }
        }
    }

    prueba("Un patrón vacío no rompe nada") {
        let p = PatronRespiracion(tramos: [])
        try cerca(p.estado(en: 3).lleno, 0, 1e-9)
        let q = PatronRespiracion(tramos: [TramoRespiracion(tipo: .inhalar, segundos: 0, desde: 0, hasta: 1)])
        _ = q.estado(en: 5)
    }
}
