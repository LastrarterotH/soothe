import Foundation

/// Medidas de una señal: sonoridad (LUFS) y espectro por octavas. Se usan para calibrar y en las pruebas, nunca en vivo.
enum Sonoridad {
    /// La sonoridad a la que queda cada sonido con el volumen de la app al máximo.
    static let objetivo = -24.0

    /// Filtro de segundo orden en doble precisión (forma directa I).
    private struct Etapa {
        let b0, b1, b2, a1, a2: Double
        var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
        mutating func paso(_ x: Double) -> Double {
            let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
            x2 = x1; x1 = x
            y2 = y1; y1 = y
            return y
        }
    }

    /// Energía media de un canal después de la ponderación K (ITU-R BS.1770, coeficientes de 48 kHz).
    private static func energiaK(_ canal: [Float]) -> Double {
        var realce = Etapa(b0: 1.53512485958697, b1: -2.69169618940638, b2: 1.19839281085285,
                           a1: -1.69065929318241, a2: 0.73248077421585)
        var altos = Etapa(b0: 1.0, b1: -2.0, b2: 1.0, a1: -1.99004745483398, a2: 0.99007225036621)
        var suma = 0.0
        for x in canal {
            let y = altos.paso(realce.paso(Double(x)))
            suma += y * y
        }
        return canal.isEmpty ? 0 : suma / Double(canal.count)
    }

    /// Sonoridad integrada sin compuertas de una señal estéreo a 48 kHz. Para sonidos parejos coincide con la de BS.1770.
    static func lufs(izq: [Float], der: [Float]) -> Double {
        let e = energiaK(izq) + energiaK(der)
        return e > 0 ? -0.691 + 10 * log10(e) : -.infinity
    }

    /// Energía ponderada K de la señal estéreo en bloques seguidos de `bloque` cuadros (el último, incompleto, se descarta).
    static func energiaPorBloques(izq: [Float], der: [Float], bloque: Int) -> [Double] {
        let cuadros = min(izq.count, der.count)
        guard bloque > 0, cuadros >= bloque else { return [] }
        var energia = [Double](repeating: 0, count: cuadros / bloque)
        for canal in [izq, der] {
            var realce = Etapa(b0: 1.53512485958697, b1: -2.69169618940638, b2: 1.19839281085285,
                               a1: -1.69065929318241, a2: 0.73248077421585)
            var altos = Etapa(b0: 1.0, b1: -2.0, b2: 1.0, a1: -1.99004745483398, a2: 0.99007225036621)
            var suma = 0.0, enBloque = 0, k = 0
            for i in 0..<(energia.count * bloque) {
                let y = altos.paso(realce.paso(Double(canal[i])))
                suma += y * y
                enBloque += 1
                if enBloque == bloque {
                    energia[k] += suma / Double(bloque)
                    k += 1; suma = 0; enBloque = 0
                }
            }
        }
        return energia
    }

    /// La sonoridad momentánea más alta: ventanas de 0,4 s que avanzan de a 0,1 s (BS.1770). Sirve para sonidos
    /// que no son parejos, como un golpe de cuenco, donde la sonoridad integrada dice poco.
    static func momentaneaMaxima(izq: [Float], der: [Float], frecuencia: Double) -> Double {
        let e = energiaPorBloques(izq: izq, der: der, bloque: Int(frecuencia / 10))
        guard e.count >= 4 else { return lufs(izq: izq, der: der) }
        var mayor = 0.0
        for i in 0...(e.count - 4) { mayor = max(mayor, (e[i] + e[i + 1] + e[i + 2] + e[i + 3]) / 4) }
        return mayor > 0 ? -0.691 + 10 * log10(mayor) : -.infinity
    }

    /// Valor más alto, en valor absoluto, de los dos canales.
    static func pico(izq: [Float], der: [Float]) -> Float {
        var p: Float = 0
        for x in izq { p = max(p, abs(x)) }
        for x in der { p = max(p, abs(x)) }
        return p
    }

    /// Correlación entre los dos canales (−1 a 1).
    static func correlacion(izq: [Float], der: [Float]) -> Double {
        var ab = 0.0, aa = 0.0, bb = 0.0
        for i in 0..<min(izq.count, der.count) {
            let a = Double(izq[i]), b = Double(der[i])
            ab += a * b; aa += a * a; bb += b * b
        }
        return aa > 0 && bb > 0 ? ab / (aa * bb).squareRoot() : 0
    }

    // MARK: Espectro

    /// Transformada rápida de Fourier (base 2, en el lugar). `re` e `im` miden una potencia de 2.
    static func fft(_ re: inout [Double], _ im: inout [Double]) {
        let n = re.count
        var j = 0
        for i in 1..<n {
            var bit = n >> 1
            while j & bit != 0 { j ^= bit; bit >>= 1 }
            j ^= bit
            if i < j { re.swapAt(i, j); im.swapAt(i, j) }
        }
        var largo = 2
        while largo <= n {
            let angulo = -2 * Double.pi / Double(largo)
            let wr = cos(angulo), wi = sin(angulo)
            var i = 0
            while i < n {
                var cr = 1.0, ci = 0.0
                for k in 0..<(largo / 2) {
                    let a = i + k, b = i + k + largo / 2
                    let tr = re[b] * cr - im[b] * ci, ti = re[b] * ci + im[b] * cr
                    re[b] = re[a] - tr; im[b] = im[a] - ti
                    re[a] += tr; im[a] += ti
                    let t = cr * wr - ci * wi
                    ci = cr * wi + ci * wr
                    cr = t
                }
                i += largo
            }
            largo <<= 1
        }
    }

    /// Densidad espectral de potencia promediada (ventana de Hann, tramos de `tamano` con traslape de la mitad).
    /// Devuelve `tamano / 2` valores: el índice k corresponde a k · frecuencia / tamano hercios.
    static func espectro(_ canal: [Float], tamano: Int = 8192) -> [Double] {
        var acumulado = [Double](repeating: 0, count: tamano / 2)
        let ventana = (0..<tamano).map { 0.5 - 0.5 * cos(2 * Double.pi * Double($0) / Double(tamano)) }
        var tramos = 0
        var inicio = 0
        while inicio + tamano <= canal.count {
            var re = [Double](repeating: 0, count: tamano), im = [Double](repeating: 0, count: tamano)
            for i in 0..<tamano { re[i] = Double(canal[inicio + i]) * ventana[i] }
            fft(&re, &im)
            for k in 0..<(tamano / 2) { acumulado[k] += re[k] * re[k] + im[k] * im[k] }
            tramos += 1
            inicio += tamano / 2
        }
        return tramos > 0 ? acumulado.map { $0 / Double(tramos) } : acumulado
    }

    /// Nivel (dB) de la banda de una octava centrada en `centro`, a partir de un espectro de `espectro(_:tamano:)`.
    static func nivelOctava(_ espectro: [Double], centro: Double, frecuencia: Double) -> Double {
        let tamano = espectro.count * 2
        let desde = Int((centro / 2.0.squareRoot()) * Double(tamano) / frecuencia)
        let hasta = Int((centro * 2.0.squareRoot()) * Double(tamano) / frecuencia)
        var suma = 0.0
        for k in max(1, desde)..<min(espectro.count, max(desde + 1, hasta)) { suma += espectro[k] }
        return suma > 0 ? 10 * log10(suma) : -.infinity
    }

    /// Pendiente media (dB por octava) del nivel por octavas entre `desde` y `hasta`, por mínimos cuadrados.
    static func pendiente(_ canal: [Float], desde: Double, hasta: Double, frecuencia: Double) -> Double {
        let e = espectro(canal)
        var xs: [Double] = [], ys: [Double] = []
        var centro = desde
        while centro <= hasta * 1.001 {
            xs.append(log2(centro))
            ys.append(nivelOctava(e, centro: centro, frecuencia: frecuencia))
            centro *= 2
        }
        let n = Double(xs.count)
        guard n >= 2 else { return 0 }
        let mx = xs.reduce(0, +) / n, my = ys.reduce(0, +) / n
        var arriba = 0.0, abajo = 0.0
        for i in 0..<xs.count { arriba += (xs[i] - mx) * (ys[i] - my); abajo += (xs[i] - mx) * (xs[i] - mx) }
        // El nivel por octavas de un ruido blanco sube 3,01 dB por octava (cada banda es el doble de ancha): se descuenta.
        return abajo > 0 ? arriba / abajo - 3.0103 : 0
    }
}

/// Archivos WAV estéreo: los escriben las herramientas de medida y de preparación de sonidos, y las pruebas los leen.
enum ArchivoWAV {
    enum Falla: Error, CustomStringConvertible {
        case noEsWAV, formato(String)
        var description: String {
            switch self {
            case .noEsWAV: return "El archivo no es un WAV."
            case .formato(let q): return "No sé leer este WAV: \(q)."
            }
        }
    }

    /// Escribe un WAV estéreo. Con `bits` 32 va en coma flotante; con 16 o 24, en enteros (redondeados y sin pasarse del tope).
    static func escribir(izq: [Float], der: [Float], frecuencia: Int, en url: URL, bits: Int = 32) throws {
        guard bits == 32 || bits == 24 || bits == 16 else { throw Falla.formato("\(bits) bits") }
        let cuadros = min(izq.count, der.count)
        let porMuestra = bits / 8
        let bytesDatos = cuadros * 2 * porMuestra
        var d = Data(capacity: 44 + bytesDatos)
        func u32(_ v: Int) { var x = UInt32(v).littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }
        func u16(_ v: Int) { var x = UInt16(v).littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }
        d.append(contentsOf: Array("RIFF".utf8)); u32(36 + bytesDatos)
        d.append(contentsOf: Array("WAVE".utf8))
        d.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(bits == 32 ? 3 : 1); u16(2); u32(frecuencia)
        u32(frecuencia * 2 * porMuestra); u16(2 * porMuestra); u16(bits)
        d.append(contentsOf: Array("data".utf8)); u32(bytesDatos)
        if bits == 32 {
            var entrelazado = [Float](repeating: 0, count: cuadros * 2)
            for i in 0..<cuadros { entrelazado[2 * i] = izq[i]; entrelazado[2 * i + 1] = der[i] }
            entrelazado.withUnsafeBufferPointer { d.append(Data(buffer: $0)) }
        } else {
            let tope = Double((1 << (bits - 1)) - 1)
            var bytes = [UInt8](repeating: 0, count: bytesDatos)
            var p = 0
            for i in 0..<cuadros {
                for x in [izq[i], der[i]] {
                    let v = Int32(max(-tope - 1, min(tope, (Double(x) * tope).rounded())))
                    bytes[p] = UInt8(truncatingIfNeeded: v)
                    bytes[p + 1] = UInt8(truncatingIfNeeded: v >> 8)
                    if bits == 24 { bytes[p + 2] = UInt8(truncatingIfNeeded: v >> 16) }
                    p += porMuestra
                }
            }
            d.append(contentsOf: bytes)
        }
        try d.write(to: url)
    }

    /// Lee un WAV de 16 o 24 bits enteros o de 32 bits en coma flotante. Si es mono, los dos lados salen iguales.
    static func leer(_ url: URL) throws -> (izq: [Float], der: [Float], frecuencia: Int) {
        let d = try Data(contentsOf: url, options: .mappedIfSafe)
        return try d.withUnsafeBytes { (b: UnsafeRawBufferPointer) -> (izq: [Float], der: [Float], frecuencia: Int) in
            func u16(_ p: Int) -> Int { Int(b[p]) | Int(b[p + 1]) << 8 }
            func u32(_ p: Int) -> Int { u16(p) | u16(p + 2) << 16 }
            func marca(_ p: Int) -> String { String(decoding: b[p..<(p + 4)], as: UTF8.self) }
            guard b.count >= 12, marca(0) == "RIFF", marca(8) == "WAVE" else { throw Falla.noEsWAV }
            var formato = 0, canales = 0, frecuencia = 0, bits = 0
            var p = 12
            while p + 8 <= b.count {
                let id = marca(p), largo = u32(p + 4), cuerpo = p + 8
                if id == "fmt ", cuerpo + 16 <= b.count {
                    formato = u16(cuerpo); canales = u16(cuerpo + 2); frecuencia = u32(cuerpo + 4); bits = u16(cuerpo + 14)
                    // WAVE_FORMAT_EXTENSIBLE: el formato real va más adentro.
                    if formato == 0xFFFE, largo >= 26, cuerpo + 26 <= b.count { formato = u16(cuerpo + 24) }
                } else if id == "data" {
                    guard canales == 1 || canales == 2, frecuencia > 0 else { throw Falla.formato("\(canales) canales") }
                    let porMuestra = bits / 8
                    guard (formato == 3 && bits == 32) || (formato == 1 && (bits == 16 || bits == 24)) else {
                        throw Falla.formato("formato \(formato) de \(bits) bits")
                    }
                    let cuadros = min(largo, b.count - cuerpo) / (porMuestra * canales)
                    var izq = [Float](repeating: 0, count: cuadros), der = [Float](repeating: 0, count: cuadros)
                    func muestra(_ q: Int) -> Float {
                        switch bits {
                        case 32: return Float(bitPattern: UInt32(truncatingIfNeeded: u32(q)))
                        case 24: return Float(Int32(truncatingIfNeeded: (u16(q) | Int(b[q + 2]) << 16) << 8) >> 8) / 8_388_608
                        default: return Float(Int16(truncatingIfNeeded: u16(q))) / 32_768
                        }
                    }
                    for i in 0..<cuadros {
                        let q = cuerpo + i * porMuestra * canales
                        izq[i] = muestra(q)
                        der[i] = canales == 2 ? muestra(q + porMuestra) : izq[i]
                    }
                    return (izq, der, frecuencia)
                }
                p = cuerpo + largo + (largo & 1)
            }
            throw Falla.formato("no trae datos")
        }
    }
}
