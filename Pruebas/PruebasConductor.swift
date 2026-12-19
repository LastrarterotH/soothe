import Foundation

func pruebasConductor() {
    print("\nConductor (las reglas de la app)")
    let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)
    func t(_ s: Double) -> Date { t0.addingTimeInterval(s) }
    let entrada = Fundido.entrada, cambio = Fundido.cambio
    /// El nivel de cada sonido cuando suenan juntos los de esas filas.
    func nivel(_ f: Familia, con filas: [Familia]) -> Double { Mezcla.niveles(filas)[f] ?? -1 }

    prueba("Recién abierta está en silencio, con Marea conectada") {
        let c = Conductor()
        try esperar(!c.sonando && c.sesion == nil && c.aviso == nil)
        try igual(c.conectadas.map(\.id), ["marea"])
        try esperar(c.conectada("marea") && !c.conectada("arroyo") && c.puedeEmpezar)
        try igual(c.conectada(en: .respirar)?.id, "marea")
        try esperar(c.conectada(en: .agua) == nil)
        try igual(c.minutos, Pausa.porDefecto)
        try igual(c.volumen, Volumen.porDefecto)
        try igual(c.estado(en: t0), "En silencio")
        try igual(c.reloj(en: t0), "5:00")
        // En silencio no hay guía que seguir, aunque Marea esté conectada.
        try esperar(!c.respira && c.respiracion(en: t0) == nil)
    }

    prueba("Empezar hace sonar lo conectado") {
        var c = Conductor()
        let ordenes = c.alternar(en: t0)
        try igual(ordenes, [.volumen(Volumen.ganancia(Volumen.porDefecto)), .prepararCampana,
                            .sonar("marea", nivel: 1, fundido: entrada)])
        try esperar(c.sonando)
        try igual(c.sesion?.fin, t(300))
        try igual(c.reloj(en: t(48)), "4:12")
    }

    prueba("Parar lleva al silencio con un fundido corto y deja la mezcla como estaba") {
        var c = Conductor()
        _ = c.tocar("arroyo", en: t0)
        _ = c.alternar(en: t0)
        try igual(c.alternar(en: t(30)), [.callar(fundido: Fundido.parada)])
        try esperar(!c.sonando)
        try igual(c.conectadas.map(\.id), ["marea", "arroyo"])
        try igual(c.estado(en: t(31)), "En silencio")
        // Parar no hace sonar la campana, y el tiempo vuelve a mostrar la duración.
        try igual(c.tic(en: t(400)), [])
        try igual(c.reloj(en: t(31)), "5:00")
    }

    prueba("En silencio, tocar un sonido lo conecta o lo desconecta: no suena nada") {
        var c = Conductor()
        try igual(c.tocar("aves", en: t0), [])
        try igual(c.conectadas.map(\.id), ["marea", "aves"])
        try igual(c.tocar("marea", en: t0), [])
        try igual(c.conectadas.map(\.id), ["aves"])
        try esperar(!c.sonando)
        try igual(c.alternar(en: t0).last, .sonar("aves", nivel: 1, fundido: entrada))
    }

    prueba("Sin nada conectado, Empezar no hace nada") {
        var c = Conductor()
        _ = c.tocar("marea", en: t0)
        try esperar(c.conectadas.isEmpty && !c.puedeEmpezar)
        try igual(c.alternar(en: t0), [])
        try esperar(!c.sonando && c.aviso == nil)
        try igual(c.lectura, "Toca un sonido para conectarlo.")
    }

    prueba("De cada fila suena uno solo: conectar otro de la misma fila saca al anterior") {
        var c = Conductor()
        _ = c.tocar("arroyo", en: t0)
        _ = c.tocar("lluvia", en: t0)
        try igual(c.conectadas.map(\.id), ["marea", "lluvia"])
        try igual(c.conectada(en: .agua)?.id, "lluvia")
        // Y los conectados salen siempre en el orden de las filas, no en el que se tocaron.
        _ = c.tocar("cuenco", en: t0)
        _ = c.tocar("aves", en: t0)
        try igual(c.conectadas.map(\.familia), [.respirar, .agua, .bosque, .tonos])
        for f in Familia.allCases {
            try esperar(Catalogo.de(f).filter { c.conectada($0.id) }.count <= 1)
        }
    }

    prueba("Los niveles se reparten para que la mezcla suene como un sonido solo") {
        try igual(Mezcla.niveles([]), [:])
        for f in Familia.allCases { try igual(Mezcla.niveles([f]), [f: 1]) }
        // Cualquier combinación de filas: las potencias suman 1.
        for bits in 1..<(1 << Familia.allCases.count) {
            let filas = Familia.allCases.enumerated().filter { bits & (1 << $0.offset) != 0 }.map(\.element)
            let n = Mezcla.niveles(filas)
            try igual(n.count, filas.count)
            try cerca(n.values.reduce(0) { $0 + $1 * $1 }, 1, 1e-12)
            try esperar(n.values.allSatisfy { $0 > 0 && $0 <= 1 })
        }
        // Dos sonidos del mismo peso bajan 3 dB cada uno.
        try cerca(nivel(.agua, con: [.respirar, .agua]), 0.5.squareRoot(), 1e-12)
        // El ruido y los tonos van más atrás que el resto.
        let todo = Mezcla.niveles(Familia.allCases)
        try esperar(todo[.ruido]! < todo[.agua]! && todo[.tonos]! < todo[.ruido]!)
        try igual(todo[.respirar], todo[.bosque])
    }

    prueba("Cada fila tiene su volumen: en la marca suena como viene, arriba sube y abajo se apaga") {
        try igual(Mezcla.gananciaFila(Mezcla.volumenPorDefecto), 1)
        try igual(Mezcla.gananciaFila(0), 0)
        try cerca(20 * log10(Mezcla.gananciaFila(1)), 6.2, 0.1)              // al máximo, unos 6 dB más
        try cerca(Mezcla.gananciaFila(Mezcla.volumenPorDefecto / 2), 0.25, 1e-12)    // a medio camino hacia abajo, 12 dB menos
        // Sube siempre.
        var antes = -1.0
        for i in 0...100 {
            let g = Mezcla.gananciaFila(Double(i) / 100)
            try esperar(g > antes, "en \(i)")
            antes = g
        }
        // Fuera de rango se acota; un valor imposible deja la fila como viene.
        try igual(Mezcla.gananciaFila(7), Mezcla.gananciaFila(1))
        try igual(Mezcla.gananciaFila(-1), 0)
        try igual(Mezcla.gananciaFila(.nan), 1)
        try esperar(Mezcla.gananciaFila(1) <= Mezclador.nivelMaximo)
    }

    prueba("Subir o bajar una fila no mueve a las demás") {
        let filas: [Familia] = [.respirar, .agua, .tonos]
        let base = Mezcla.niveles(filas)
        let n = Mezcla.niveles(filas, volumenes: [.agua: Mezcla.volumenPorDefecto / 2, .tonos: 1])
        try igual(n[.respirar], base[.respirar])
        try cerca(n[.agua] ?? -1, (base[.agua] ?? 0) * 0.25, 1e-12)
        try cerca(n[.tonos] ?? -1, (base[.tonos] ?? 0) * Mezcla.gananciaFila(1), 1e-12)
        // El volumen de una fila sin conectar no pesa en el reparto.
        try igual(Mezcla.niveles([.respirar], volumenes: [.agua: 0]), [.respirar: 1])
        // Un sonido solo también obedece a su deslizador.
        try cerca(Mezcla.niveles([.bosque], volumenes: [.bosque: Mezcla.volumenPorDefecto / 2])[.bosque] ?? -1, 0.25, 1e-12)
        // Con todo en la marca, los niveles son los del reparto.
        try igual(Mezcla.niveles(Familia.allCases), Mezcla.reparto(Familia.allCases))
    }

    prueba("Mover el volumen de una fila con la pausa en curso cambia solo esa fila, al momento") {
        var c = Conductor()
        _ = c.conectar(["arroyo"], en: t0)
        try igual(c.volumen(de: .agua), Mezcla.volumenPorDefecto)
        // En silencio se recuerda y no le pide nada al sonido.
        try igual(c.fijarVolumen(de: .agua, 0.35), [])
        try igual(c.volumen(de: .agua), 0.35)
        // Al empezar, cada fila entra con su volumen.
        let filas: [Familia] = [.respirar, .agua]
        let alEmpezar = Mezcla.niveles(filas, volumenes: [.agua: 0.35])
        try igual(Array(c.alternar(en: t0).dropFirst(2)), [
            .sonar("marea", nivel: nivel(.respirar, con: filas), fundido: entrada),
            .sonar("arroyo", nivel: alEmpezar[.agua] ?? -1, fundido: entrada),
        ])
        // Sonando: una sola orden, para esa fila, y rápida.
        let arriba = Mezcla.niveles(filas, volumenes: [.agua: 1])
        try igual(c.fijarVolumen(de: .agua, 1), [.nivel(.agua, arriba[.agua] ?? -1, en: Mezcla.tiempoPerilla)])
        // El mismo valor otra vez no pide nada.
        try igual(c.fijarVolumen(de: .agua, 1), [])
        // Una fila sin nada conectado se recuerda, pero no suena.
        try igual(c.fijarVolumen(de: .bosque, 0.2), [])
        try igual(c.volumen(de: .bosque), 0.2)
        // Al conectar algo en esa fila entra con su volumen, y las demás se reacomodan sin perder el suyo.
        let tres = Mezcla.niveles([.respirar, .agua, .bosque], volumenes: [.agua: 1, .bosque: 0.2])
        try igual(c.tocar("aves", en: t(10)), [
            .nivel(.respirar, tres[.respirar] ?? -1, en: Mezcla.tiempoReparto),
            .nivel(.agua, tres[.agua] ?? -1, en: Mezcla.tiempoReparto),
            .sonar("aves", nivel: tres[.bosque] ?? -1, fundido: cambio),
        ])
        // Valores fuera de rango se acotan; uno imposible no cambia nada.
        try igual(c.fijarVolumen(de: .agua, 9), [])
        try igual(c.volumen(de: .agua), 1)
        try igual(c.fijarVolumen(de: .agua, .nan), [])
        try igual(c.volumen(de: .agua), 1)
        try igual(c.fijarVolumen(de: .agua, -3), [.nivel(.agua, 0, en: Mezcla.tiempoPerilla)])
        try igual(c.volumen(de: .agua), 0)
        try esperar(c.conectada("arroyo") && c.sonando, "una fila en cero sigue conectada")
        // El volumen general es otra cosa: no toca el de las filas.
        _ = c.fijarVolumen(0.3)
        try igual(c.volumen(de: .bosque), 0.2)
    }

    prueba("El volumen de cada fila se recuerda entre una apertura y otra") {
        var c = Conductor()
        _ = c.fijarVolumen(de: .agua, 0.4)
        _ = c.fijarVolumen(de: .tonos, 1)
        try igual(c.preferencias.filas, ["agua": 0.4, "tonos": 1])
        let vuelta = Conductor(Preferencias.cargar(de: c.preferencias.datos))
        try igual(vuelta, c)
        try igual(vuelta.volumen(de: .agua), 0.4)
        try igual(vuelta.volumen(de: .ruido), Mezcla.volumenPorDefecto)
        // Volver a la marca deja de guardarse.
        _ = c.fijarVolumen(de: .agua, Mezcla.volumenPorDefecto)
        try igual(c.preferencias.filas, ["tonos": 1])
        // Sin volúmenes movidos, lo guardado queda como antes de que existieran.
        try esperar(!String(decoding: Preferencias().datos, as: UTF8.self).contains("filas"))
        // Datos raros: filas que no existen y valores fuera de rango.
        let raro = Conductor(Preferencias(filas: ["no-existe": 0.2, "agua": 7, "bosque": -1, "ruido": .nan]))
        try igual(raro.volumen(de: .agua), 1)
        try igual(raro.volumen(de: .bosque), 0)
        try igual(raro.volumen(de: .ruido), Mezcla.volumenPorDefecto)
        try igual(raro.volumenes.count, 2)
        // Lo guardado antes de que existiera el volumen por fila se lee igual.
        let viejo = Preferencias.cargar(de: Data(#"{"mezcla":["mar"],"minutos":10,"volumen":0.5}"#.utf8))
        try igual(viejo, Preferencias(mezcla: ["mar"], minutos: 10, volumen: 0.5))
        // Y si las filas vienen con otro tipo, se ignoran sin perder lo demás.
        let mal = Preferencias.cargar(de: Data(#"{"mezcla":["mar"],"filas":"todas"}"#.utf8))
        try igual(mal, Preferencias(mezcla: ["mar"]))
    }

    prueba("Empezar con varios conectados hace sonar cada uno a su nivel") {
        var c = Conductor()
        _ = c.conectar(["arroyo", "rosa"], en: t0)
        let filas: [Familia] = [.respirar, .agua, .ruido]
        try igual(c.niveles, Mezcla.niveles(filas))
        try igual(Array(c.alternar(en: t0).dropFirst(2)), [
            .sonar("marea", nivel: nivel(.respirar, con: filas), fundido: entrada),
            .sonar("arroyo", nivel: nivel(.agua, con: filas), fundido: entrada),
            .sonar("rosa", nivel: nivel(.ruido, con: filas), fundido: entrada),
        ])
    }

    prueba("Con una pausa en curso, conectar otro lo suma y los demás le hacen lugar") {
        var c = Conductor()
        _ = c.alternar(en: t0)
        try igual(c.tocar("arroyo", en: t(60)), [
            .nivel(.respirar, nivel(.respirar, con: [.respirar, .agua]), en: Mezcla.tiempoReparto),
            .sonar("arroyo", nivel: nivel(.agua, con: [.respirar, .agua]), fundido: cambio),
        ])
        try esperar(c.sonando)
        try igual(c.sesion?.fin, t(300))                 // el reloj no se toca
        try igual(c.sesion?.inicioGuia, t0)              // ni el ritmo de la guía que ya sonaba
        try igual(c.estado(en: t(61)), "Inhala")
    }

    prueba("Con una pausa en curso, pasar a otro de la misma fila lo cambia sin tocar a los demás") {
        var c = Conductor()
        _ = c.tocar("arroyo", en: t0)
        _ = c.alternar(en: t0)
        let n = nivel(.agua, con: [.respirar, .agua])
        try igual(c.tocar("lluvia", en: t(60)), [.sonar("lluvia", nivel: n, fundido: cambio)])
        // Tocar lo que ya suena lo desconecta: es un interruptor.
        try igual(c.tocar("lluvia", en: t(70)), [.nivel(.respirar, 1, en: Mezcla.tiempoReparto), .quitar(.agua, fundido: cambio)])
        try igual(c.conectadas.map(\.id), ["marea"])
        try esperar(c.sonando)
    }

    prueba("Desconectar el último sonido termina la pausa, sin campana") {
        var c = Conductor()
        _ = c.alternar(en: t0)
        try igual(c.tocar("marea", en: t(20)), [.callar(fundido: Fundido.parada)])
        try esperar(!c.sonando && c.conectadas.isEmpty && c.aviso == nil)
        try igual(c.tic(en: t(900)), [])
        // Conectar algo después no empieza solo.
        try igual(c.tocar("mar", en: t(30)), [])
        try esperar(!c.sonando)
    }

    prueba("Un cable de un sonido a otro deja conectados los dos") {
        var c = Conductor()
        _ = c.tocar("marea", en: t0)
        try igual(c.conectar(["arroyo", "aves"], en: t0), [])
        try igual(c.conectadas.map(\.id), ["arroyo", "aves"])
        // Con una pausa en curso: el que ya sonaba se queda, y entra el otro.
        _ = c.alternar(en: t0)
        let filas: [Familia] = [.agua, .bosque, .tonos]
        try igual(c.conectar(["aves", "pulso"], en: t(10)), [
            .nivel(.agua, nivel(.agua, con: filas), en: Mezcla.tiempoReparto),
            .nivel(.bosque, nivel(.bosque, con: filas), en: Mezcla.tiempoReparto),
            .sonar("pulso", nivel: nivel(.tonos, con: filas), fundido: cambio),
        ])
        // Volver a tirar el mismo cable no cambia nada.
        try igual(c.conectar(["aves", "pulso"], en: t(11)), [])
        // De dos de la misma fila queda el último.
        _ = c.conectar(["alfa", "theta"], en: t(12))
        try igual(c.conectada(en: .tonos)?.id, "theta")
        try igual(c.conectar([], en: t(13)), [])
    }

    prueba("Un sonido que no existe no hace nada") {
        var c = Conductor()
        let antes = c
        try igual(c.tocar("inexistente", en: t0), [])
        try igual(c.conectar(["inexistente"], en: t0), [])
        try igual(c, antes)
        // En un cable, el que no existe se salta y el otro se conecta.
        _ = c.conectar(["inexistente", "fogata"], en: t0)
        try igual(c.conectadas.map(\.id), ["marea", "fogata"])
    }

    prueba("Al terminar el tiempo suena el cuenco una sola vez y todo se va despacio") {
        var c = Conductor()
        _ = c.conectar(["arroyo", "aves"], en: t0)
        _ = c.alternar(en: t0)
        try igual(c.tic(en: t(299.9)), [])
        try esperar(c.sonando)
        try igual(c.tic(en: t(300)), [.campana, .callar(fundido: Fundido.final)])
        try esperar(!c.sonando && c.aviso == nil)
        try igual(c.conectadas.count, 3)                 // la mezcla queda lista para la próxima
        try igual(c.tic(en: t(300.25)), [])
        try igual(c.tic(en: t(900)), [])
    }

    prueba("Una pausa sin fin no termina sola y cuenta hacia adelante") {
        var c = Conductor()
        c.fijarMinutos(0, en: t0)
        try igual(c.reloj(en: t0), "∞")
        _ = c.alternar(en: t0)
        try esperar(c.sesion?.fin == nil)
        try igual(c.tic(en: t(86_400)), [])
        try esperar(c.sonando)
        try igual(c.reloj(en: t(72.5)), "1:12")
    }

    prueba("Cambiar los minutos con una pausa en curso reinicia la cuenta") {
        var c = Conductor()
        _ = c.alternar(en: t0)
        c.fijarMinutos(10, en: t(120))
        try igual(c.sesion?.fin, t(120 + 600))
        try igual(c.reloj(en: t(120)), "10:00")
        c.fijarMinutos(0, en: t(130))
        try esperar(c.sesion?.fin == nil)
        try igual(c.reloj(en: t(140)), "0:10")
        c.fijarMinutos(3, en: t(200))
        try igual(c.tic(en: t(200 + 180)), [.campana, .callar(fundido: Fundido.final)])
        // Una duración que no existe vuelve a la de siempre.
        c.fijarMinutos(7, en: t(500))
        try igual(c.minutos, Pausa.porDefecto)
    }

    prueba("El volumen se queda entre 0 y 1 y se manda como ganancia") {
        var c = Conductor()
        try igual(c.fijarVolumen(0.5), [.volumen(Volumen.ganancia(0.5))])
        try igual(c.volumen, 0.5)
        try igual(c.fijarVolumen(7), [.volumen(1)])
        try igual(c.volumen, 1)
        try igual(c.fijarVolumen(-2), [.volumen(0)])
        try igual(c.volumen, 0)
        _ = c.fijarVolumen(0.3)
        _ = c.fijarVolumen(.nan)
        try igual(c.volumen, 0.3)
    }

    prueba("La guía de respiración se cuenta desde que el sonido de verdad empieza") {
        var c = Conductor()
        _ = c.alternar(en: t0)                       // Marea
        try esperar(c.respira)
        c.empezo("marea", en: t(0.4))                // el motor avisa: la guía entró 0,4 s después
        // Su primera nota llega un momento más tarde, y desde ahí se cuenta el ritmo.
        let primeraNota = t(0.4).addingTimeInterval(VozGuia.espera)
        try igual(c.sesion?.inicioGuia, primeraNota)
        try igual(c.sesion?.inicio, t0)
        // Antes de esa nota el panel ya dice qué viene, con los pulmones vacíos.
        try igual(c.estado(en: t(0.5)), "Inhala")
        try cerca(c.respiracion(en: t(0.5))?.lleno ?? -1, 0, 1e-9)
        try igual(c.estado(en: primeraNota.addingTimeInterval(2)), "Inhala")
        try cerca(c.respiracion(en: primeraNota.addingTimeInterval(2))?.lleno ?? -1, 0.5, 1e-9)
        try igual(c.estado(en: primeraNota.addingTimeInterval(3.9)), "Inhala")
        try igual(c.estado(en: primeraNota.addingTimeInterval(4.1)), "Exhala")
        // Que empiece otro sonido de la mezcla no mueve el ritmo de la guía.
        _ = c.tocar("arroyo", en: t(8))
        c.empezo("arroyo", en: t(8.3))
        try igual(c.sesion?.inicioGuia, primeraNota)
        // Pasar a otra guía sí: su ritmo parte de cero. El aviso de la guía anterior se ignora.
        _ = c.tocar("suspiro", en: t(20))
        c.empezo("marea", en: t(25))
        try igual(c.sesion?.inicioGuia, t(20))
        try igual(c.estado(en: t(22.5)), "Un poco más")
        // La caja sostiene el aire arriba y abajo.
        _ = c.tocar("caja", en: t(40))
        try igual((0..<4).map { c.estado(en: t(42 + 4 * Double($0))) }, ["Inhala", "Sostén", "Exhala", "Sostén"])
    }

    prueba("Sin guía conectada, la cabecera dice qué suena") {
        var c = Conductor()
        _ = c.tocar("marea", en: t0)
        _ = c.tocar("manto", en: t0)
        _ = c.alternar(en: t0)
        try esperar(!c.respira && c.respiracion(en: t(3)) == nil && c.guia == nil)
        try igual(c.estado(en: t(3)), "Suena Manto")
        _ = c.tocar("arroyo", en: t(4))
        try igual(c.estado(en: t(5)), "Suenan Arroyo y Manto")
        _ = c.tocar("cuenco", en: t(6))
        try igual(c.estado(en: t(7)), "Suenan 3 sonidos")
        try igual(c.nombres, "Arroyo, Manto y Cuenco")
        // Una guía conectada a mitad de pausa cuenta su ritmo desde ese momento.
        _ = c.tocar("marea", en: t(100))
        try igual(c.sesion?.inicioGuia, t(100))
        try igual(c.estado(en: t(105)), "Exhala")
    }

    prueba("La franja bajo el tablero dice la regla, y reconoce las mezclas que salen de estudios") {
        var c = Conductor()
        try igual(c.lectura, "Uno por fila. Arrastra un cable hasta otro y suenan juntos.")
        _ = c.tocar("rosa", en: t0)
        try igual(c.lectura, "Los conectados suenan juntos. Cada fila tiene su volumen.")
        _ = c.conectar(["arroyo", "aves"], en: t0)
        try esperar(c.lectura.hasPrefix("Arroyo con aves"))
        _ = c.tocar("mar", en: t0)                      // el mar no es lo que sonó en ese estudio
        try igual(c.lectura, "Los conectados suenan juntos. Cada fila tiene su volumen.")
        _ = c.tocar("theta", en: t0)
        try esperar(c.lectura.hasPrefix("Theta sobre ruido rosa"))
        try esperar(c.pideAudifonos)
        _ = c.tocar("pulso", en: t0)
        try esperar(!c.pideAudifonos)
        try igual(Mezcla.lista([]), "")
        try igual(Mezcla.lista(["Mar"]), "Mar")
    }

    prueba("Si un sonido falla, se desconecta con un aviso y lo demás sigue; una falla vieja se ignora") {
        var c = Conductor()
        _ = c.tocar("arroyo", en: t0)
        _ = c.alternar(en: t0)
        _ = c.tocar("mar", en: t(1))
        // Llega tarde la falla del arroyo, que ya no está conectado.
        try igual(c.fallo("arroyo", "Falta la grabación."), [])
        try esperar(c.sonando && c.aviso == nil)
        try igual(c.fallo("mar", "Falta la grabación."), [.nivel(.respirar, 1, en: Mezcla.tiempoReparto), .quitar(.agua, fundido: Fundido.corte)])
        try esperar(c.sonando)
        try igual(c.conectadas.map(\.id), ["marea"])
        try igual(c.aviso, "Falta la grabación.")
        try igual(c.sesion?.inicioGuia, t0)
        // Si era lo único que sonaba, la pausa termina.
        var d = Conductor()
        _ = d.tocar("marea", en: t0)
        _ = d.tocar("mar", en: t0)
        _ = d.alternar(en: t0)
        try igual(d.fallo("mar", "No pude leer la grabación."), [.callar(fundido: Fundido.corte)])
        try esperar(!d.sonando && d.conectadas.isEmpty)
        try igual(d.aviso, "No pude leer la grabación.")
        // Sin pausa, una falla no cambia nada.
        var e = Conductor()
        try igual(e.fallo("marea", "x"), [])
        try esperar(e.aviso == nil && e.conectada("marea"))
    }

    prueba("Si algo de afuera corta el sonido, la pausa termina sin campana y la mezcla queda") {
        var c = Conductor()
        _ = c.tocar("aves", en: t0)
        _ = c.alternar(en: t0)
        try igual(c.interrumpir("La salida de audio cambió."), [.apagar])
        try esperar(!c.sonando)
        try igual(c.aviso, "La salida de audio cambió.")
        try igual(c.conectadas.map(\.id), ["marea", "aves"])
        try igual(c.tic(en: t(900)), [])
        // Dormirse no deja aviso.
        var d = Conductor()
        _ = d.alternar(en: t0)
        try igual(d.interrumpir(), [.apagar])
        try esperar(d.aviso == nil && !d.sonando)
    }

    prueba("Sin pausa en curso también se manda apagar, pero no queda aviso") {
        // La pausa ya terminó y todavía suenan su final y el cuenco: si el Mac se duerme, eso también se corta.
        var c = Conductor()
        _ = c.alternar(en: t0)
        try igual(c.tic(en: t(300)), [.campana, .callar(fundido: Fundido.final)])
        try igual(c.interrumpir(), [.apagar])
        try esperar(c.aviso == nil && !c.sonando)
        try igual(c.interrumpir("La salida de audio cambió."), [.apagar])
        try esperar(c.aviso == nil, "dejó un aviso sin que hubiera una pausa que cortar")
        // Y no pisa el aviso que ya había.
        _ = c.alternar(en: t(400))
        _ = c.interrumpir("La salida de audio cambió.")
        try igual(c.interrumpir("otro"), [.apagar])
        try igual(c.aviso, "La salida de audio cambió.")
    }

    prueba("El aviso se va al volver a empezar o al tocar un sonido") {
        var c = Conductor()
        _ = c.alternar(en: t0)
        _ = c.interrumpir("Se cortó.")
        _ = c.tocar("suspiro", en: t(5))
        try esperar(c.aviso == nil)
        _ = c.alternar(en: t(6))
        _ = c.interrumpir("Se cortó.")
        _ = c.tocar("suspiro", en: t(6.5))               // también al desconectar
        try esperar(c.aviso == nil)
        _ = c.interrumpir("Se cortó.")
        _ = c.conectar(["mar"], en: t(6.8))
        _ = c.alternar(en: t(7))
        try esperar(c.aviso == nil && c.sonando)
    }

    prueba("Las preferencias van y vuelven enteras") {
        var c = Conductor()
        _ = c.conectar(["lluvia", "blanco", "theta"], en: t0)
        c.fijarMinutos(15, en: t0)
        _ = c.fijarVolumen(0.42)
        let guardadas = c.preferencias
        try igual(guardadas.mezcla, ["marea", "lluvia", "blanco", "theta"])
        let leidas = Preferencias.cargar(de: guardadas.datos)
        try igual(leidas, guardadas)
        try igual(Conductor(leidas), c)
        // La pausa en curso no se guarda: al abrir de nuevo, la app no suena sola.
        _ = c.alternar(en: t0)
        try esperar(!Conductor(Preferencias.cargar(de: c.preferencias.datos)).sonando)
        // Una mezcla vacía también se recuerda: no vuelve Marea por su cuenta.
        var vacio = Conductor(Preferencias(mezcla: []))
        try esperar(vacio.conectadas.isEmpty)
        try igual(Conductor(Preferencias.cargar(de: vacio.preferencias.datos)), vacio)
        _ = vacio.tocar("mar", en: t0)
        try igual(vacio.preferencias.mezcla, ["mar"])
    }

    prueba("La ventanita de la onda parte a la vista, y ocultarla se recuerda sin tocar el sonido") {
        var c = Conductor()
        try esperar(c.onda && Preferencias().onda)
        try igual(c.rotuloOnda, "Ocultar la onda")
        // Lo guardado antes de que existiera la onda no trae el dato: queda a la vista.
        let antigua = Data(#"{"mezcla":["suspiro"],"minutos":5,"volumen":1,"filas":{"ruido":0.35}}"#.utf8)
        try esperar(Preferencias.cargar(de: antigua).onda)
        try esperar(Preferencias.cargar(de: Data(#"{"onda":"si"}"#.utf8)).onda)
        _ = c.alternar(en: t0)
        let antes = c
        c.fijarOnda(false)
        try esperar(!c.onda && c.sonando && c.sesion == antes.sesion && c.conectadas == antes.conectadas)
        try igual(c.rotuloOnda, "Mostrar la onda")
        let leidas = Preferencias.cargar(de: c.preferencias.datos)
        try esperar(!leidas.onda && !Conductor(leidas).onda)
        c.fijarOnda(true)
        try igual(Preferencias.cargar(de: c.preferencias.datos), Preferencias())
        // A la vista no ocupa lugar en lo guardado.
        try esperar(!String(decoding: c.preferencias.datos, as: UTF8.self).contains("onda"))
    }

    prueba("El conductor dice qué guía suena y qué filas la acompañan") {
        var c = Conductor(Preferencias(mezcla: ["caja", "mar", "manto", "cuenco"]))
        try igual(c.guiaConectada, Guia.caja)
        try igual(c.acompanan, [.agua, .ruido, .tonos])
        _ = c.tocar("caja", en: t0)
        try esperar(c.guiaConectada == nil)
        try igual(c.acompanan, [.agua, .ruido, .tonos])
        try igual(Conductor(Preferencias(mezcla: ["marea"])).acompanan, [])
        try igual(Conductor(Preferencias(mezcla: ["suspiro"])).guiaConectada?.archivo, "guia-suspiro")
    }

    prueba("Preferencias rotas o con datos raros vuelven a lo de siempre") {
        try igual(Preferencias.cargar(de: nil), Preferencias())
        try igual(Preferencias.cargar(de: Data("no es json".utf8)), Preferencias())
        try igual(Preferencias().mezcla, [Catalogo.porDefecto])
        try esperar(Catalogo.calma(Catalogo.porDefecto) != nil)
        // Lo que falta o viene con otro tipo queda en su valor por defecto; lo demás se respeta.
        let parcial = Preferencias.cargar(de: Data(#"{"minutos":10,"volumen":"alto","otra":1}"#.utf8))
        try igual(parcial, Preferencias(mezcla: [Catalogo.porDefecto], minutos: 10, volumen: Volumen.porDefecto))
        // Sonidos que no existen se saltan, y de dos de la misma fila queda el primero.
        let c = Conductor(Preferencias(mezcla: ["no-existe", "mar", "arroyo", "cuenco", "mar"], minutos: 7, volumen: 9))
        try igual(c.conectadas.map(\.id), ["mar", "cuenco"])
        try igual(c.minutos, Pausa.porDefecto)
        try igual(c.volumen, 1)
        try igual(Conductor(Preferencias(volumen: .nan)).volumen, Volumen.porDefecto)
    }

    prueba("Lo guardado por la versión 1 se traduce: queda conectado el sonido que estaba elegido") {
        let v1 = #"{"familia":"naturaleza","elegidas":{"respirar":"suspiro","naturaleza":"lluvia","ruido":"rosa","tonos":"binaural"},"minutos":10,"volumen":0.55}"#
        let p = Preferencias.cargar(de: Data(v1.utf8))
        try igual(p, Preferencias(mezcla: ["lluvia"], minutos: 10, volumen: 0.55))
        // El binaural de la versión 1 ahora se llama Alfa.
        let tonos = v1.replacingOccurrences(of: #""familia":"naturaleza""#, with: #""familia":"tonos""#)
        try igual(Conductor(Preferencias.cargar(de: Data(tonos.utf8))).conectadas.map(\.id), ["alfa"])
        for (viejo, nuevo) in Catalogo.renombradas {
            try esperar(Catalogo.calma(viejo) == nil && Catalogo.calma(nuevo) != nil)
        }
        // Y lo que se guarda ahora ya no trae las claves viejas.
        let guardado = String(decoding: p.datos, as: UTF8.self)
        try esperar(guardado.contains("mezcla") && !guardado.contains("familia") && !guardado.contains("elegidas"))
    }

    prueba("El panel se ubica bajo el ícono, alineado a su derecha y dentro de la pantalla") {
        let visible = CGRect(x: 0, y: 0, width: 1440, height: 875)
        let icono = CGRect(x: 1100, y: 876, width: 28, height: 24)
        let r = ubicarPanel(icono: icono, visible: visible, tamano: CGSize(width: 400, height: 500))
        try igual(r, CGRect(x: 1128 - 400, y: 871 - 500, width: 400, height: 500))
        // Cerca del borde izquierdo no se sale.
        let izquierda = ubicarPanel(icono: CGRect(x: 60, y: 876, width: 28, height: 24), visible: visible,
                                    tamano: CGSize(width: 400, height: 500))
        try igual(izquierda.minX, 8)
        // Si el contenido no cabe a lo alto, se queda con el alto disponible.
        let alto = ubicarPanel(icono: icono, visible: visible, tamano: CGSize(width: 400, height: 2000))
        try igual(alto.height, 871 - 8)
        try igual(alto.minY, 8)
        // En una pantalla a la derecha de la principal, sigue al ícono.
        let otra = CGRect(x: 1440, y: 0, width: 1920, height: 1055)
        let enOtra = ubicarPanel(icono: CGRect(x: 3300, y: 1056, width: 28, height: 24), visible: otra,
                                 tamano: CGSize(width: 400, height: 500))
        try esperar(enOtra.maxX <= otra.maxX - 8 && enOtra.minX >= otra.minX + 8)
    }

    prueba("Un clic en el ícono abre el panel si estaba cerrado y lo cierra si estaba abierto") {
        try igual(PuertaPanel.clicEnIcono(abierto: false, haceCierre: nil), .abrir)
        try igual(PuertaPanel.clicEnIcono(abierto: true, haceCierre: nil), .cerrar)
        // Cerrado hace rato por un clic afuera: el clic en el ícono es otro clic, y abre.
        try igual(PuertaPanel.clicEnIcono(abierto: false, haceCierre: 3), .abrir)
        try igual(PuertaPanel.clicEnIcono(abierto: false, haceCierre: PuertaPanel.rebote), .abrir)
    }

    prueba("El clic en el ícono que ya cerró el panel por afuera no lo vuelve a abrir") {
        // El ícono lo dibuja otro proceso: el mismo clic llega como clic afuera y como clic en el ícono.
        try igual(PuertaPanel.clicEnIcono(abierto: false, haceCierre: 0.02), .nada)
        try igual(PuertaPanel.clicEnIcono(abierto: false, haceCierre: 0), .nada)
        // Un reloj que retrocede no deja el ícono sin responder.
        try igual(PuertaPanel.clicEnIcono(abierto: false, haceCierre: -5), .abrir)
    }

    prueba("Un clic fuera cierra el panel, salvo sobre el ícono o recién abierto") {
        let icono = CGRect(x: 1100, y: 876, width: 28, height: 24)
        let panel = ubicarPanel(icono: icono, visible: CGRect(x: 0, y: 0, width: 1440, height: 871),
                                tamano: CGSize(width: 540, height: 478))
        let lejos = CGPoint(x: 400, y: 300)
        func cierra(_ punto: CGPoint, hace: TimeInterval = 5) -> Bool {
            PuertaPanel.cierraClicAfuera(en: punto, icono: icono, panel: panel, haceApertura: hace)
        }
        try esperar(!panel.contains(lejos))
        try esperar(cierra(lejos))
        // Sobre el ícono, y en su borde, no: de ese clic se encarga el ícono.
        try esperar(!cierra(CGPoint(x: icono.midX, y: icono.midY)))
        try esperar(!cierra(CGPoint(x: icono.minX - 3, y: icono.maxY + 3)))
        // Al lado del ícono, en otro ícono de la barra, sí.
        try esperar(cierra(CGPoint(x: icono.maxX + 20, y: icono.midY)))
        // Recién abierto, el clic afuera es la otra copia del clic que lo abrió.
        try esperar(!cierra(lejos, hace: 0.05))
        try esperar(cierra(lejos, hace: PuertaPanel.rebote))
        try esperar(cierra(lejos, hace: -1))
    }

    prueba("Un clic que cae dentro del panel no lo cierra, aunque el sistema se lo haya dado a otra ventana") {
        // Pasó en macOS 27: un clic sobre el resalte de un sonido se iba a la app de atrás y llegaba como clic afuera.
        let icono = CGRect(x: 1100, y: 876, width: 28, height: 24)
        let panel = ubicarPanel(icono: icono, visible: CGRect(x: 0, y: 0, width: 1440, height: 871),
                                tamano: CGSize(width: 540, height: 478))
        func cierra(_ punto: CGPoint, hace: TimeInterval = 5) -> Bool {
            PuertaPanel.cierraClicAfuera(en: punto, icono: icono, panel: panel, haceApertura: hace)
        }
        // En el medio, sobre un sonido y pegado a cada borde por dentro.
        try esperar(!cierra(CGPoint(x: panel.midX, y: panel.midY)))
        try esperar(!cierra(CGPoint(x: panel.minX + 120, y: panel.maxY - 134)))
        try esperar(!cierra(CGPoint(x: panel.minX + 0.5, y: panel.minY + 0.5)))
        try esperar(!cierra(CGPoint(x: panel.maxX - 0.5, y: panel.maxY - 0.5)))
        // Tampoco con un reloj raro ni mucho después de abierto.
        try esperar(!cierra(CGPoint(x: panel.midX, y: panel.midY), hace: -1))
        try esperar(!cierra(CGPoint(x: panel.midX, y: panel.midY), hace: 3600))
        // Apenas afuera, por cada lado, sí.
        try esperar(cierra(CGPoint(x: panel.minX - 1, y: panel.midY)))
        try esperar(cierra(CGPoint(x: panel.maxX + 1, y: panel.midY)))
        try esperar(cierra(CGPoint(x: panel.midX, y: panel.minY - 1)))
        // Entre el panel y la barra de menús queda una franja que no es del panel: ahí también cierra.
        try esperar(cierra(CGPoint(x: panel.midX, y: panel.maxY + 2)))
    }
}
