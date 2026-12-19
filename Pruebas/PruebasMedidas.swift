import Foundation
import CoreGraphics

func pruebasMedidas() {
    print("\nMedidas y archivos")
    let f = frecuenciaDePrueba

    func seno(_ hercios: Double, amplitud: Double, segundos: Double) -> [Float] {
        (0..<Int(segundos * f)).map { Float(amplitud * sin(2 * Double.pi * hercios * Double($0) / f)) }
    }

    prueba("Un tono de 1 kHz en los dos lados mide en LUFS lo que marca su pico") {
        let a = seno(1000, amplitud: pow(10, -24.0 / 20), segundos: 10)
        try cerca(Sonoridad.lufs(izq: a, der: a), -24, 0.15)
        // En un solo lado, 3 dB menos (ITU-R BS.1770).
        let silencio = [Float](repeating: 0, count: a.count)
        try cerca(Sonoridad.lufs(izq: a, der: silencio), -27.01, 0.15)
    }

    prueba("Subir la señal 6 dB sube la sonoridad 6 dB; el silencio no tiene sonoridad") {
        var azar = Azar(semilla: 11)
        let a = (0..<Int(5 * f)).map { _ in azar.ruido() * 0.05 }
        let b = a.map { $0 * 2 }
        try cerca(Sonoridad.lufs(izq: b, der: b) - Sonoridad.lufs(izq: a, der: a), 6.02, 0.01)
        let nada = [Float](repeating: 0, count: 4800)
        try esperar(Sonoridad.lufs(izq: nada, der: nada) == -.infinity)
        try esperar(Sonoridad.lufs(izq: [], der: []) == -.infinity)
    }

    prueba("La ponderación K pesa menos los graves que los agudos") {
        let grave = seno(60, amplitud: 0.1, segundos: 5), agudo = seno(3000, amplitud: 0.1, segundos: 5)
        try esperar(Sonoridad.lufs(izq: grave, der: grave) < Sonoridad.lufs(izq: agudo, der: agudo) - 3)
    }

    prueba("La sonoridad momentánea más alta encuentra el golpe dentro del silencio") {
        var x = [Float](repeating: 0, count: Int(10 * f))
        let golpe = seno(1000, amplitud: 0.2, segundos: 1)
        for i in 0..<golpe.count { x[Int(4 * f) + i] = golpe[i] }
        let momentanea = Sonoridad.momentaneaMaxima(izq: x, der: x, frecuencia: f)
        try cerca(momentanea, Sonoridad.lufs(izq: golpe, der: golpe), 0.2)
        try esperar(momentanea > Sonoridad.lufs(izq: x, der: x) + 9)
        try igual(Sonoridad.energiaPorBloques(izq: x, der: x, bloque: 4800).count, 100)
        try esperar(Sonoridad.energiaPorBloques(izq: x, der: x, bloque: 0).isEmpty)
    }

    prueba("Pico y correlación") {
        try igual(Sonoridad.pico(izq: [0.1, -0.7, 0.2], der: [0.3, 0.5, -0.6]), 0.7)
        let a = seno(440, amplitud: 0.3, segundos: 1)
        try cerca(Sonoridad.correlacion(izq: a, der: a), 1, 1e-9)
        try cerca(Sonoridad.correlacion(izq: a, der: a.map { -$0 }), -1, 1e-9)
        var uno = Azar(semilla: 1), otro = Azar(semilla: 2)
        let x = (0..<96_000).map { _ in uno.ruido() }, y = (0..<96_000).map { _ in otro.ruido() }
        try cerca(Sonoridad.correlacion(izq: x, der: y), 0, 0.02)
        try igual(Sonoridad.correlacion(izq: [0, 0], der: [1, 1]), 0)
    }

    prueba("La transformada de Fourier pone cada tono en su casilla") {
        let n = 1024
        var re = (0..<n).map { cos(2 * Double.pi * 37 * Double($0) / Double(n)) }
        var im = [Double](repeating: 0, count: n)
        Sonoridad.fft(&re, &im)
        let potencia = (0..<n / 2).map { re[$0] * re[$0] + im[$0] * im[$0] }
        try igual(potencia.firstIndex(of: potencia.max()!), 37)
        try esperar(potencia[36] < potencia[37] * 1e-12)
        // Un impulso reparte la misma energía en todas las casillas.
        var r2 = [Double](repeating: 0, count: 64), i2 = [Double](repeating: 0, count: 64)
        r2[0] = 1
        Sonoridad.fft(&r2, &i2)
        try esperar(zip(r2, i2).allSatisfy { abs($0 * $0 + $1 * $1 - 1) < 1e-12 })
    }

    prueba("El espectro por octavas ubica un tono en su banda") {
        let e = Sonoridad.espectro(seno(1000, amplitud: 0.5, segundos: 4))
        try igual(e.count, 4096)
        let en1k = Sonoridad.nivelOctava(e, centro: 1000, frecuencia: f)
        try esperar(en1k > Sonoridad.nivelOctava(e, centro: 250, frecuencia: f) + 60)
        try esperar(en1k > Sonoridad.nivelOctava(e, centro: 4000, frecuencia: f) + 60)
    }

    prueba("Un WAV de 32 bits vuelve idéntico; en 16 y 24 bits, dentro de lo que el formato permite") {
        var azar = Azar(semilla: 21)
        let a = (0..<2000).map { _ in azar.ruido() * 0.9 }, b = (0..<2000).map { _ in azar.ruido() * 0.9 }
        let carpeta = FileManager.default.temporaryDirectory.appendingPathComponent("soothe-pruebas-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: carpeta) }
        for (bits, margen) in [(32, 0.0), (24, 1.0 / 4_000_000), (16, 1.0 / 16_000)] {
            let url = carpeta.appendingPathComponent("prueba-\(bits).wav")
            try ArchivoWAV.escribir(izq: a, der: b, frecuencia: 48_000, en: url, bits: bits)
            let leido = try ArchivoWAV.leer(url)
            try igual(leido.frecuencia, 48_000)
            try igual(leido.izq.count, a.count)
            for i in 0..<a.count {
                try esperar(abs(Double(leido.izq[i] - a[i])) <= margen && abs(Double(leido.der[i] - b[i])) <= margen,
                            "\(bits) bits: el cuadro \(i) cambió")
            }
        }
        // Los valores fuera de rango no dan la vuelta: se quedan en el tope.
        let url = carpeta.appendingPathComponent("tope.wav")
        try ArchivoWAV.escribir(izq: [2, -2], der: [2, -2], frecuencia: 48_000, en: url, bits: 16)
        let tope = try ArchivoWAV.leer(url)
        try esperar(tope.izq[0] > 0.99 && tope.izq[1] <= -0.99)
    }

    prueba("Lo que no es un WAV se rechaza con un mensaje, sin romperse") {
        let carpeta = FileManager.default.temporaryDirectory.appendingPathComponent("soothe-pruebas-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: carpeta) }
        for (nombre, datos) in [("texto.wav", Data("hola".utf8)), ("vacio.wav", Data()),
                                ("corto.wav", Data("RIFF\u{4}\u{0}\u{0}\u{0}WAVEfmt ".utf8)),
                                ("sin-datos.wav", Data("RIFF\u{4}\u{0}\u{0}\u{0}WAVE".utf8))] {
            let url = carpeta.appendingPathComponent(nombre)
            try datos.write(to: url)
            do {
                _ = try ArchivoWAV.leer(url)
                throw Falla(description: "\(nombre) se leyó como si fuera un WAV")
            } catch is ArchivoWAV.Falla {
                // Lo esperado.
            }
        }
        do {
            try ArchivoWAV.escribir(izq: [0], der: [0], frecuencia: 48_000, en: carpeta.appendingPathComponent("x.wav"), bits: 8)
            throw Falla(description: "aceptó 8 bits")
        } catch is ArchivoWAV.Falla {}
    }

    prueba("Los números al azar son reproducibles y se reparten parejo") {
        var a = Azar(semilla: 42), b = Azar(semilla: 42), cero = Azar(semilla: 0)
        var suma = 0.0, cuadrados = 0.0
        for _ in 0..<200_000 {
            let x = a.ruido()
            try esperar(x == b.ruido())
            try esperar(x >= -1 && x < 1)
            suma += Double(x); cuadrados += Double(x) * Double(x)
        }
        try cerca(suma / 200_000, 0, 0.01)
        try cerca(cuadrados / 200_000, 1.0 / 3, 0.01)
        for _ in 0..<1000 {
            let u = a.unidad()
            try esperar(u >= 0 && u < 1)
        }
        try esperar(cero.ruido() != 0)          // la semilla 0 no deja al generador pegado
    }

    prueba("Los filtros hacen lo que dicen") {
        // El pasa altos deja pasar un tono agudo y casi borra uno grave.
        func pasar(_ x: [Float], _ filtro: Bicuadrado) -> [Float] {
            var b = filtro
            return x.map { b.paso($0) }
        }
        let grave = seno(20, amplitud: 0.5, segundos: 2), agudo = seno(2000, amplitud: 0.5, segundos: 2)
        let altos = Bicuadrado.pasaAltos(corte: 200, frecuencia: f)
        try esperar(nivel(pasar(grave, altos), desde: 24_000) < nivel(grave) - 35)
        try cerca(nivel(pasar(agudo, altos), desde: 24_000), nivel(agudo), 0.2)
        let bajos = Bicuadrado.pasaBajos(corte: 200, frecuencia: f)
        try esperar(nivel(pasar(agudo, bajos), desde: 24_000) < nivel(agudo) - 35)
        // El quita continua lleva un valor fijo a cero.
        var continua = QuitaContinua(corte: 12, frecuencia: f)
        var ultimo: Float = 1
        for _ in 0..<Int(2 * f) { ultimo = continua.paso(0.5) }
        try esperar(abs(ultimo) < 1e-4)
    }

    prueba("El ícono se dibuja en todos sus tamaños") {
        for lado in [16, 32, 128, 512, 1024] {
            guard let img = DibujoMarca.iconoApp(lado: lado) else { throw Falla(description: "no dibujó \(lado)") }
            try igual(img.width, lado)
            try igual(img.height, lado)
        }
        try esperar(DibujoMarca.iconoApp(lado: 0) == nil)
        guard let barra = DibujoMarca.marcaBarra(escala: 2) else { throw Falla(description: "no dibujó la barra") }
        try igual(barra.width, 48)
        try igual(barra.height, 32)
        // La onda de la barra cabe en su caja y termina en la línea quieta, antes del punto.
        let caja = DibujoMarca.ondaBarra().boundingBoxOfPath
        try esperar(caja.minX >= 0 && caja.minY >= 0 && caja.maxY <= DibujoMarca.cajaBarra.height)
        try esperar(caja.maxX < DibujoMarca.puntoBarra.centro.x - DibujoMarca.puntoBarra.radio)
        try esperar(DibujoMarca.puntoBarra.centro.x + DibujoMarca.puntoBarra.radio <= DibujoMarca.cajaBarra.width)
    }

    prueba("La marca y la bienvenida tienen lo que la app necesita") {
        try igual(Marca.nombre, "Soothe")
        try esperar(Marca.nombre.hasPrefix("S"))
        try esperar(!Marca.version.isEmpty && Marca.bundleID.contains("."))
        try esperar(Bienvenida.brillos.allSatisfy { $0 + Bienvenida.brilloDuracion < Bienvenida.entrada + Bienvenida.visible })
        try igual(Sonoridad.objetivo, -24)
    }
}
