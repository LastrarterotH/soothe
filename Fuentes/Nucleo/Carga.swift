import AVFoundation

/// Lo que puede fallar al leer una grabación.
enum FallaCarga: Error, CustomStringConvertible {
    case frecuencia(Double)
    case vacia

    var description: String {
        switch self {
        case .frecuencia(let f): return "viene a \(Int(f)) Hz"
        case .vacia: return "no trae sonido"
        }
    }
}

extension Muestra {
    /// Lee un archivo de audio completo a memoria, en 16 bits. Tiene que venir a `frecuencia` (la del mezclador):
    /// las grabaciones de la app se preparan así y no se convierten al cargarlas. Un archivo de un solo canal
    /// suena igual por los dos lados.
    static func cargar(_ url: URL, frecuencia: Double) throws -> Muestra {
        let archivo = try AVAudioFile(forReading: url)
        let formato = archivo.processingFormat
        guard formato.sampleRate == frecuencia else { throw FallaCarga.frecuencia(formato.sampleRate) }
        let total = Int(archivo.length)
        let tramo: AVAudioFrameCount = 48_000
        guard total > 0, formato.channelCount >= 1,
              let buffer = AVAudioPCMBuffer(pcmFormat: formato, frameCapacity: tramo) else { throw FallaCarga.vacia }
        let muestra = Muestra(cuadros: total)
        var escritos = 0
        while escritos < total {
            try archivo.read(into: buffer, frameCount: min(tramo, AVAudioFrameCount(total - escritos)))
            let n = min(Int(buffer.frameLength), total - escritos)
            guard n > 0, let canales = buffer.floatChannelData else { break }
            let izq = canales[0], der = formato.channelCount > 1 ? canales[1] : canales[0]
            for i in 0..<n {
                muestra.izq[escritos + i] = Int16(max(-32_768, min(32_767, (izq[i] * 32_768).rounded())))
                muestra.der[escritos + i] = Int16(max(-32_768, min(32_767, (der[i] * 32_768).rounded())))
            }
            escritos += n
        }
        guard escritos > 0 else { throw FallaCarga.vacia }
        // Si el archivo entregó menos cuadros de los que anunciaba, la grabación termina ahí:
        // el resto sería silencio, y un hueco en cada vuelta del bucle.
        muestra.recortar(a: escritos)
        return muestra
    }
}
