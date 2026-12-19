import Foundation
import AVFoundation

// Las grabaciones que la app trae, leídas con el mismo cargador que usa al sonar.
// Se corren desde la carpeta del proyecto (lo hace probar.sh).

func pruebasArchivos() {
    print("\nLas grabaciones de la app")
    let f = frecuenciaDePrueba

    func ruta(_ nombre: String) -> URL { URL(fileURLWithPath: "Recursos/Sonidos/\(nombre).m4a") }

    var leidas: [String: Muestra] = [:]
    func muestra(_ nombre: String) throws -> Muestra {
        if let m = leidas[nombre] { return m }
        let m = try Muestra.cargar(ruta(nombre), frecuencia: f)
        leidas[nombre] = m
        return m
    }

    /// Un tramo de la grabación tal como suena: en ±1, con su ganancia.
    func tramo(_ m: Muestra, desde: Int = 0, cuadros: Int? = nil) -> (izq: [Float], der: [Float]) {
        let n = max(0, min(m.cuadros - desde, cuadros ?? (m.cuadros - desde)))
        var a = [Float](repeating: 0, count: n), b = a
        for i in 0..<n {
            a[i] = Float(m.izq[desde + i]) * m.ganancia
            b[i] = Float(m.der[desde + i]) * m.ganancia
        }
        return (a, b)
    }

    /// Nivel de los dos lados juntos, en decibeles.
    func nivelDeAmbos(_ t: (izq: [Float], der: [Float])) -> Double {
        var suma = 0.0
        for i in 0..<t.izq.count { suma += Double(t.izq[i]) * Double(t.izq[i]) + Double(t.der[i]) * Double(t.der[i]) }
        return suma > 0 ? 10 * log10(suma / Double(2 * max(1, t.izq.count))) : -.infinity
    }

    let bucles = Catalogo.calmas.compactMap { calma -> String? in
        if case .grabacion(let archivo) = calma.fuente { return archivo }
        return nil
    }

    prueba("Cada grabación se lee entera: todos los cuadros que anuncia, a 48 kHz y en dos canales") {
        try igual(bucles.count, 5)
        for g in Catalogo.grabaciones {
            let m = try muestra(g.archivo)
            let archivo = try AVAudioFile(forReading: ruta(g.archivo))
            try igual(m.cuadros, Int(archivo.length))
            try igual(archivo.processingFormat.sampleRate, f)
            try igual(Int(archivo.processingFormat.channelCount), 2)
        }
    }

    prueba("Los bucles duran más de dos minutos y no traen silencio en las puntas") {
        let empalme = Int(Fundido.empalme * f)
        for nombre in bucles {
            let m = try muestra(nombre)
            try esperar(Double(m.cuadros) / f >= 120, "\(nombre) dura \(Double(m.cuadros) / f) s")
            let general = nivelDeAmbos(tramo(m))
            for (donde, desde) in [("comienzo", 0), ("final", m.cuadros - empalme)] {
                let n = nivelDeAmbos(tramo(m, desde: desde, cuadros: empalme))
                try esperar(n > general - 15, "\(nombre): el \(donde) va \(general - n) dB bajo el resto")
            }
            // Ni un cuarto de segundo de silencio digital en toda la grabación.
            let ventana = Int(0.25 * f)
            var i = 0
            while i + ventana <= m.cuadros {
                var hay = false
                for k in stride(from: i, to: i + ventana, by: 16) where m.izq[k] != 0 || m.der[k] != 0 { hay = true; break }
                try esperar(hay, "\(nombre): silencio a los \(Double(i) / f) s")
                i += ventana
            }
        }
    }

    prueba("Los bucles suenan a la par de las voces sintetizadas y ninguno llega al tope") {
        for nombre in bucles {
            let m = try muestra(nombre)
            let t = tramo(m)
            let sonoridad = Sonoridad.lufs(izq: t.izq, der: t.der)
            if nombre == "fogata" {
                // Va unos 5 dB más abajo a propósito: sus crujidos son golpes, y a la par del resto sonaría más fuerte.
                try esperar(sonoridad > -29.5 && sonoridad < -27.5, "fogata: \(sonoridad) LUFS")
            } else {
                try cerca(sonoridad, Sonoridad.objetivo, 0.5)
            }
            let pico = Sonoridad.pico(izq: t.izq, der: t.der)
            try esperar(pico < 0.95, "\(nombre): pico de \(pico)")
        }
    }

    prueba("El empalme de cada bucle sigue donde debe y no deja hueco ni golpe de nivel") {
        let empalme = Int(Fundido.empalme * f), previo = Int(1 * f), despues = Int(2 * f)
        let ventana = Int(0.5 * f)
        for nombre in bucles {
            let m = try muestra(nombre)
            let inicio = m.cuadros - empalme - previo
            let (a, b) = generar(VozBucle(muestra: m, cruce: empalme, desde: inicio), cuadros: previo + empalme + despues)
            // Antes del empalme sale la grabación tal cual; después sigue desde donde terminó de entrar el comienzo.
            for i in stride(from: 0, to: previo, by: 997) {
                try igual(a[i], Float(m.izq[inicio + i]) * m.ganancia)
            }
            for i in stride(from: 0, to: despues, by: 997) {
                try igual(a[previo + empalme + i], Float(m.izq[empalme + i]) * m.ganancia)
                try igual(b[previo + empalme + i], Float(m.der[empalme + i]) * m.ganancia)
            }
            // Dentro del empalme, por tramos de medio segundo, el nivel queda entre el de la cola y el del comienzo.
            for v in 0..<(empalme / ventana) {
                let sale = nivelDeAmbos(tramo(m, desde: m.cuadros - empalme + v * ventana, cuadros: ventana))
                let entra = nivelDeAmbos(tramo(m, desde: v * ventana, cuadros: ventana))
                let desde = previo + v * ventana
                let mezcla = nivelDeAmbos((Array(a[desde..<(desde + ventana)]), Array(b[desde..<(desde + ventana)])))
                try esperar(mezcla > min(sale, entra) - 4 && mezcla < max(sale, entra) + 4,
                            "\(nombre), tramo \(v): mezcla \(mezcla) dB entre \(sale) y \(entra)")
            }
        }
    }

    // MARK: Las guías de respirar

    /// Los dos lados de una grabación mezclados, en ±1: para medir qué nota suena.
    func mono(_ m: Muestra) -> [Float] {
        (0..<m.cuadros).map { (Float(m.izq[$0]) + Float(m.der[$0])) * 0.5 * m.ganancia }
    }

    prueba("Cada guía de respirar trae dos ciclos exactos de su patrón, sin pérdida, a 48 kHz y en dos canales") {
        try igual(Catalogo.guias.map(\.archivo), ["guia-marea", "guia-suspiro", "guia-caja"])
        for guia in Catalogo.guias {
            let m = try muestra(guia.archivo)
            let archivo = try AVAudioFile(forReading: ruta(guia.archivo))
            try igual(m.cuadros, Int(archivo.length))
            try igual(archivo.processingFormat.sampleRate, f)
            try igual(Int(archivo.processingFormat.channelCount), 2)
            try igual(m.cuadros, 2 * Int(guia.patron.ciclo * f))
            // Con un códec con pérdida el comienzo se corre unos cuadros y el ciclo dejaría de calzar con el ritmo.
            try esperar(archivo.fileFormat.streamDescription.pointee.mFormatID == kAudioFormatAppleLossless, "\(guia.archivo) no va sin pérdida")
        }
    }

    prueba("En cada guía suena cada nota donde está escrita y con su altura, y entre nota y nota no entra ninguna otra") {
        let ventana = Int(0.15 * f), margen = Int(0.01 * f)
        let escala = Set(Catalogo.guias.flatMap { $0.notas.map(\.nota) }).sorted()
        try igual(escala, [53, 55, 57, 60, 62, 65, 69])
        func decibeles(_ a: Double) -> Double { a > 0 ? 20 * log10(a) : -200 }
        for guia in Catalogo.guias {
            let x = mono(try muestra(guia.archivo))
            let ciclo = Int(guia.patron.ciclo * f)
            for vuelta in 0..<2 {
                for nota in guia.notas {
                    let golpe = vuelta * ciclo + Int(nota.segundo * f)
                    let hz = Guia.hercios(nota.nota)
                    let despues = decibeles(parcial(x, hercios: hz, desde: golpe + margen, cuadros: ventana))
                    let donde = "\(guia.archivo), vuelta \(vuelta + 1), nota \(nota.nota) a los \(nota.segundo) s"
                    try esperar(despues > -30, "\(donde): suena a \(despues) dB")
                    // Justo antes del golpe esa nota sonaba mucho menos, o nada.
                    if golpe >= ventana + margen {
                        let antes = decibeles(parcial(x, hercios: hz, desde: golpe - margen - ventana, cuadros: ventana))
                        try esperar(despues > antes + 6, "\(donde): sube solo \(despues - antes) dB")
                    }
                }
            }
            // En el ciclo que se repite, cada medio segundo donde no hay nota escrita: nada que se oiga sube.
            let escritos = Set(guia.notas.map { Int(($0.segundo * 2).rounded()) })
            for medio in 0..<Int(guia.patron.ciclo * 2) where !escritos.contains(medio) {
                let punto = ciclo + medio * Int(f) / 2
                for nota in escala {
                    let hz = Guia.hercios(nota)
                    let despues = decibeles(parcial(x, hercios: hz, desde: punto + margen, cuadros: ventana))
                    let antes = decibeles(parcial(x, hercios: hz, desde: punto - margen - ventana, cuadros: ventana))
                    try esperar(despues < -60 || despues < antes + 3,
                                "\(guia.archivo): a los \(Double(medio) / 2) s entra la nota \(nota) sin estar escrita")
                }
            }
        }
    }

    prueba("La guía y el cuenco están afinados entre sí: comparten el fa") {
        // El fa central de Marea suena solo entre el segundo 2 y el 4 de cada ciclo.
        let marea = mono(try muestra(Guia.marea.archivo))
        let ciclo = Int(Guia.marea.patron.ciclo * f)
        let fa = frecuenciaMayor(marea, cerca: Guia.fa, margen: 7, desde: ciclo + Int(2.05 * f), cuadros: Int(1.9 * f))
        try esperar(abs(centesimas(fa, de: Guia.fa)) < 4, "el fa de la guía está en \(fa) Hz")
        // El cuenco, pasado el golpe, queda cantando en su nota.
        let cuenco = mono(try muestra(Catalogo.archivoCuenco))
        let suFa = frecuenciaMayor(cuenco, cerca: Guia.fa, margen: 7, desde: Int(2 * f), cuadros: Int(6 * f))
        try esperar(abs(centesimas(suFa, de: Guia.fa)) < 4, "el cuenco canta en \(suFa) Hz")
        try esperar(abs(centesimas(fa, de: suFa)) < 4, "la guía está a \(centesimas(fa, de: suFa)) centésimas del cuenco")
        // Y las demás notas, cada una en su altura (la la del segundo 3 y el fa grave del segundo 9).
        for (nota, segundo) in [(69, 3.05), (53, 9.05)] {
            let medida = frecuenciaMayor(marea, cerca: Guia.hercios(nota), margen: 6, desde: ciclo + Int(segundo * f), cuadros: Int(0.9 * f))
            try esperar(abs(centesimas(medida, de: Guia.hercios(nota))) < 4, "la nota \(nota) está en \(medida) Hz")
        }
    }

    prueba("Cada guía empieza con su primera nota y su ciclo se repite sin costura") {
        for guia in Catalogo.guias {
            let m = try muestra(guia.archivo)
            let ciclo = Int(guia.patron.ciclo * f)
            try igual(m.cuadros, 2 * ciclo)
            let t = tramo(m)
            // Antes del primer golpe no hay nada, y el golpe llega enseguida.
            try esperar(abs(Int(m.izq[0])) <= 2 && abs(Int(m.der[0])) <= 2, "\(guia.archivo) no empieza en silencio")
            let umbral = Sonoridad.pico(izq: t.izq, der: t.der) * 0.0316                 // 30 dB bajo el pico
            let comienzo = (0..<m.cuadros).first { abs(t.izq[$0]) > umbral || abs(t.der[$0]) > umbral } ?? m.cuadros
            try esperar(Double(comienzo) / f < 0.005, "\(guia.archivo): la primera nota llega a los \(1000 * Double(comienzo) / f) ms")
            // El final del primer ciclo y el del segundo son el mismo sonido, cuadro por cuadro (los separa solo el ruido
            // de pasar a 16 bits). Al primero lo sigue el comienzo del segundo ciclo, así que al segundo también: la vuelta no se nota.
            var mayor = 0
            for i in (ciclo - Int(2 * f))..<ciclo {
                mayor = max(mayor, abs(Int(m.izq[i]) - Int(m.izq[i + ciclo])), abs(Int(m.der[i]) - Int(m.der[i + ciclo])))
            }
            try esperar(mayor <= 4, "\(guia.archivo): los dos finales difieren en \(mayor) pasos de 16 bits")
            // Y en la vuelta misma, el salto es de los chicos: mucho menor que los que hay dentro del ciclo.
            let salto = max(abs(Int(m.izq[2 * ciclo - 1]) - Int(m.izq[ciclo])), abs(Int(m.der[2 * ciclo - 1]) - Int(m.der[ciclo])))
            var pasoMayor = 0
            for i in (ciclo + 1)..<(2 * ciclo) { pasoMayor = max(pasoMayor, abs(Int(m.izq[i]) - Int(m.izq[i - 1]))) }
            try esperar(salto * 10 < pasoMayor, "\(guia.archivo): en la vuelta salta \(salto) pasos y dentro del ciclo, hasta \(pasoMayor)")
            // Tal como suena en la app: pasada la espera, la voz entrega la grabación y sigue en el segundo ciclo.
            let espera = Int(VozGuia.espera * f)
            let (a, b) = generar(VozGuia(muestra: m, ciclo: ciclo, frecuencia: f), cuadros: espera + 3 * ciclo + 1000)
            for i in stride(from: 0, to: 2 * ciclo, by: 997) { try igual(a[espera + i], t.izq[i]) }
            for i in stride(from: 0, to: ciclo + 1000, by: 997) {
                try igual(a[espera + 2 * ciclo + i], t.izq[ciclo + i % ciclo])
                try igual(b[espera + 2 * ciclo + i], t.der[ciclo + i % ciclo])
            }
        }
    }

    prueba("Las guías suenan a la par de los demás sonidos y dejan margen para subirles el volumen") {
        var sonoridades: [String: Double] = [:]
        for guia in Catalogo.guias {
            let m = try muestra(guia.archivo)
            let ciclo = Int(guia.patron.ciclo * f)
            try igual(m.cuadros, 2 * ciclo)
            // Se mide el ciclo que se repite: es lo que suena casi toda la pausa.
            let t = tramo(m, desde: ciclo)
            sonoridades[guia.archivo] = Sonoridad.lufs(izq: t.izq, der: t.der)
            // Con el volumen de su fila al máximo suben al doble y todavía quedan bajo el techo del mezclador.
            let pico = Sonoridad.pico(izq: tramo(m).izq, der: tramo(m).der)
            try esperar(Double(pico) * Mezcla.gananciaFila(1) < 0.9, "\(guia.archivo): pico de \(pico)")
        }
        // Marea queda en el objetivo. Las otras llevan su misma ganancia (es el mismo instrumento, tocado igual de fuerte)
        // y quedan donde las dejan sus notas: Caja, algo más abajo, porque las que repite al sostener el aire son suaves.
        try cerca(sonoridades[Guia.marea.archivo] ?? 0, Sonoridad.objetivo, 0.5)
        try cerca(sonoridades[Guia.suspiro.archivo] ?? 0, Sonoridad.objetivo, 1)
        try cerca(sonoridades[Guia.caja.archivo] ?? 0, Sonoridad.objetivo - 1.5, 1)
        // La misma nota suena igual de fuerte en las tres: el primer golpe es el mismo, cuadro por cuadro.
        let marea = try muestra(Guia.marea.archivo), suspiro = try muestra(Guia.suspiro.archivo), caja = try muestra(Guia.caja.archivo)
        for i in stride(from: 0, to: Int(0.9 * f), by: 101) {
            try esperar(abs(Int(marea.izq[i]) - Int(suspiro.izq[i])) <= 4 && abs(Int(marea.izq[i]) - Int(caja.izq[i])) <= 4,
                        "el primer golpe no es el mismo en las tres (cuadro \(i))")
        }
    }

    prueba("El cuenco empieza con su golpe, termina en silencio y deja margen para sonar encima de otro sonido") {
        let m = try muestra(Catalogo.archivoCuenco)
        let t = tramo(m)
        let pico = Sonoridad.pico(izq: t.izq, der: t.der)
        let umbral = pico * 0.0316                                  // 30 dB bajo el pico
        let comienzo = (0..<m.cuadros).first { abs(t.izq[$0]) > umbral || abs(t.der[$0]) > umbral } ?? m.cuadros
        try esperar(Double(comienzo) / f < 0.02, "el golpe llega a los \(1000 * Double(comienzo) / f) ms")
        try esperar(m.izq[0] == 0 && m.der[0] == 0, "no empieza en cero")
        try esperar(m.izq[m.cuadros - 1] == 0 && m.der[m.cuadros - 1] == 0, "no termina en cero")
        // Su momento más fuerte va 4 dB sobre los demás sonidos: un golpe breve se oye menos que un sonido continuo.
        try cerca(Sonoridad.momentaneaMaxima(izq: t.izq, der: t.der, frecuencia: f), Sonoridad.objetivo + 4, 0.3)
        try esperar(pico < 0.3, "pico de \(pico)")
        // Con los toques cada 17 a 25 segundos nunca suenan más de dos a la vez.
        guard case .toques(_, let minimo, _)? = Catalogo.calma("cuenco")?.fuente else { throw Falla(description: "Cuenco no es de toques") }
        try esperar(Double(m.cuadros) / f < 2 * minimo, "dura \(Double(m.cuadros) / f) s con toques cada \(minimo)")
    }

    prueba("El cuenco es un solo golpe: después de sonar solo se apaga, y al final casi no queda nada") {
        let m = try muestra(Catalogo.archivoCuenco)
        // El pico de cada cuarto de segundo. La grabación original trae dos golpes: aquí va solo el primero.
        let ventana = Int(0.25 * f)
        var picos: [Float] = []
        var i = 0
        while i < m.cuadros {
            var p: Int32 = 0
            for k in i..<min(m.cuadros, i + ventana) { p = max(p, max(abs(Int32(m.izq[k])), abs(Int32(m.der[k])))) }
            picos.append(Float(p) / 32_768)
            i += ventana
        }
        try esperar(picos.count > 40, "dura solo \(Double(m.cuadros) / f) s")
        // El cuenco late mientras se apaga, pero nunca vuelve a subir al doble de lo que traía en el último segundo.
        for k in 4..<picos.count {
            let antes = picos[(k - 4)..<k].max() ?? 0
            try esperar(picos[k] <= 2 * antes, "a los \(Double(k) * 0.25) s sube de \(antes) a \(picos[k]): hay otro golpe")
        }
        let mayor = picos.max() ?? 0
        let cola = picos.suffix(8).max() ?? 0
        try esperar(cola < mayor * 0.02, "en los dos segundos finales todavía suena a \(cola) (el golpe llega a \(mayor))")
    }

    prueba("El cargador respeta los lados y los valores, y rechaza lo que no sirve") {
        let carpeta = FileManager.default.temporaryDirectory.appendingPathComponent("soothe-pruebas-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: carpeta) }
        // Una rampa que sube por la izquierda y baja por la derecha.
        let n = 4000
        let izq = (0..<n).map { Float($0) / Float(n) * 0.9 }, der = izq.map { -$0 }
        let buena = carpeta.appendingPathComponent("rampa.wav")
        try ArchivoWAV.escribir(izq: izq, der: der, frecuencia: 48_000, en: buena, bits: 16)
        let m = try Muestra.cargar(buena, frecuencia: f)
        try igual(m.cuadros, n)
        for i in stride(from: 0, to: n, by: 37) {
            try cerca(Double(m.izq[i]) / 32_768, Double(izq[i]), 1.0 / 8_000)
            try cerca(Double(m.der[i]) / 32_768, Double(der[i]), 1.0 / 8_000)
        }
        // A otra frecuencia no se acepta: sonaría más grave o más agudo.
        let otra = carpeta.appendingPathComponent("otra.wav")
        try ArchivoWAV.escribir(izq: izq, der: der, frecuencia: 44_100, en: otra, bits: 16)
        do {
            _ = try Muestra.cargar(otra, frecuencia: f)
            throw Falla(description: "aceptó una grabación a 44,1 kHz")
        } catch FallaCarga.frecuencia(let leida) {
            try igual(leida, 44_100)
        }
        // Lo que no existe o no es audio falla con un error, sin romperse.
        for (nombre, datos) in [("texto.m4a", Data("esto no es audio".utf8)), ("vacio.wav", Data())] {
            let url = carpeta.appendingPathComponent(nombre)
            try datos.write(to: url)
            try esperar((try? Muestra.cargar(url, frecuencia: f)) == nil, "\(nombre) se leyó como audio")
        }
        try esperar((try? Muestra.cargar(carpeta.appendingPathComponent("no-existe.m4a"), frecuencia: f)) == nil)
    }
}
