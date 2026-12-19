import Foundation

/// Números al azar rápidos y reproducibles (xorshift de 32 bits). Sirven dentro del hilo de audio: no reservan memoria.
struct Azar {
    private var estado: UInt32

    init(semilla: UInt32) { estado = semilla == 0 ? 0x9E37_79B9 : semilla }

    @inline(__always) private mutating func avanzar() {
        estado ^= estado << 13
        estado ^= estado >> 17
        estado ^= estado << 5
    }

    /// Uniforme en [−1, 1): ruido blanco de varianza 1/3.
    @inline(__always) mutating func ruido() -> Float {
        avanzar()
        return Float(Int32(bitPattern: estado)) * (1.0 / 2_147_483_648.0)
    }

    /// Uniforme en [0, 1).
    @inline(__always) mutating func unidad() -> Float {
        avanzar()
        return Float(estado >> 8) * (1.0 / 16_777_216.0)
    }
}

/// Sección de primer orden con un polo y un cero. En cadena, con polos y ceros repartidos por octavas,
/// da una pendiente fraccionaria (−3 dB por octava para el rosa, −5 para el manto).
struct PoloCero {
    private var b0: Float, b1: Float, a1: Float
    private var x1: Float = 0, y1: Float = 0

    /// H(s) = (s + cero) / (s + polo), con ganancia 1 en alta frecuencia. Transformada bilineal con las frecuencias corregidas.
    init(polo: Double, cero: Double, frecuencia: Double) {
        let k = 2 * frecuencia
        let wp = k * tan(.pi * polo / frecuencia), wz = k * tan(.pi * cero / frecuencia)
        b0 = Float((k + wz) / (k + wp))
        b1 = Float((wz - k) / (k + wp))
        a1 = Float((wp - k) / (k + wp))
    }

    @inline(__always) mutating func paso(_ x: Float) -> Float {
        let y = b0 * x + b1 * x1 - a1 * y1
        x1 = x
        y1 = y
        return y
    }
}

/// Filtro de segundo orden (fórmulas de Bristow-Johnson), en forma directa II traspuesta.
struct Bicuadrado {
    private var b0: Float, b1: Float, b2: Float, a1: Float, a2: Float
    private var z1: Float = 0, z2: Float = 0

    init(b0: Double, b1: Double, b2: Double, a0: Double, a1: Double, a2: Double) {
        self.b0 = Float(b0 / a0); self.b1 = Float(b1 / a0); self.b2 = Float(b2 / a0)
        self.a1 = Float(a1 / a0); self.a2 = Float(a2 / a0)
    }

    static func pasaAltos(corte: Double, q: Double = 0.7071, frecuencia: Double) -> Bicuadrado {
        let w = 2 * Double.pi * corte / frecuencia, c = cos(w), alfa = sin(w) / (2 * q)
        return Bicuadrado(b0: (1 + c) / 2, b1: -(1 + c), b2: (1 + c) / 2, a0: 1 + alfa, a1: -2 * c, a2: 1 - alfa)
    }

    static func pasaBajos(corte: Double, q: Double = 0.7071, frecuencia: Double) -> Bicuadrado {
        let w = 2 * Double.pi * corte / frecuencia, c = cos(w), alfa = sin(w) / (2 * q)
        return Bicuadrado(b0: (1 - c) / 2, b1: 1 - c, b2: (1 - c) / 2, a0: 1 + alfa, a1: -2 * c, a2: 1 - alfa)
    }

    @inline(__always) mutating func paso(_ x: Float) -> Float {
        let y = b0 * x + z1
        z1 = b1 * x - a1 * y + z2
        z2 = b2 * x - a2 * y
        return y
    }
}

/// Quita la componente continua y lo que está bajo `corte` (un polo).
struct QuitaContinua {
    private var r: Float
    private var x1: Float = 0, y1: Float = 0

    init(corte: Double, frecuencia: Double) { r = Float(1 - 2 * Double.pi * corte / frecuencia) }

    @inline(__always) mutating func paso(_ x: Float) -> Float {
        let y = x - x1 + r * y1
        x1 = x
        y1 = y
        return y
    }
}

/// Cadena de secciones polo-cero que deja caer el espectro `dbPorOctava` entre `desde` y `hasta`.
/// Fuera de ese tramo el espectro queda plano. Es memoria propia: la crea una voz al nacer y la suelta al morir.
final class Pendiente {
    private let secciones: UnsafeMutablePointer<PoloCero>
    private let cantidad: Int

    /// `dbPorOctava` es la caída de la densidad espectral, en positivo: 3,01 para el rosa y 8,01 para el manto
    /// (sus niveles por banda de octava caen 5 dB; cada banda es el doble de ancha que la anterior, de ahí los 3,01 de más).
    init(dbPorOctava: Double, desde: Double, hasta: Double, frecuencia: Double) {
        let octavas = max(1, Int((log2(hasta / desde)).rounded()))
        // Cada 6,02 dB enteros son un polo en `desde` y un cero en `hasta`; el resto se reparte por octavas.
        let enteras = Int(dbPorOctava / 6.0206)
        let resto = dbPorOctava - Double(enteras) * 6.0206
        let fraccion = resto / 6.0206                // parte de cada octava entre el polo y su cero
        let fraccionarias = fraccion > 0.002 ? octavas : 0
        cantidad = enteras + fraccionarias
        secciones = .allocate(capacity: max(1, cantidad))
        for i in 0..<enteras {
            secciones.advanced(by: i).initialize(to: PoloCero(polo: desde, cero: desde * pow(2, Double(octavas)), frecuencia: frecuencia))
        }
        for i in 0..<fraccionarias {
            let polo = desde * pow(2, Double(i))
            secciones.advanced(by: enteras + i).initialize(to: PoloCero(polo: polo, cero: polo * pow(2, fraccion), frecuencia: frecuencia))
        }
    }

    deinit {
        secciones.deinitialize(count: cantidad)
        secciones.deallocate()
    }

    @inline(__always) func paso(_ x: Float) -> Float {
        var y = x
        for i in 0..<cantidad { y = secciones[i].paso(y) }
        return y
    }
}
