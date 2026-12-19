import Foundation

/// Cuánto dura una pausa. El panel ofrece estas opciones, en minutos; 0 es "sin fin".
enum Pausa {
    static let opciones = [3, 5, 10, 15, 0]
    static let porDefecto = 5

    /// Lo que se lee en el panel.
    static func rotulo(_ minutos: Int) -> String { minutos == 0 ? "∞" : "\(minutos)" }

    /// Lo que se le dice a quien usa VoiceOver.
    static func descripcion(_ minutos: Int) -> String {
        minutos == 0 ? "Sin fin" : (minutos == 1 ? "1 minuto" : "\(minutos) minutos")
    }

    static func valida(_ minutos: Int) -> Int { opciones.contains(minutos) ? minutos : porDefecto }
}

/// Tiempos de los fundidos, en segundos. Nada entra ni sale de golpe.
enum Fundido {
    static let entrada = 2.5        // al empezar
    static let cambio = 2.0         // de un sonido a otro
    /// Lo que tarda en salir una guía de respirar cuando entra otra. Es un poco menos que lo que la nueva espera
    /// antes de su primera nota (`VozGuia.espera`): si tardara lo que un cambio corriente, se cruzarían dos ritmos.
    static let relevoGuia = 0.2
    static let parada = 1.5         // al tocar Parar
    static let final = 8.0          // cuando termina la pausa
    static let salida = 0.25        // al cerrar la app
    static let corte = 0.05         // el Mac se duerme o cambia la salida de audio
    /// Segundos de cola que se funden con el comienzo en cada vuelta de una grabación en bucle.
    static let empalme = 4.0
}

/// El volumen de la app. El deslizador va de 0 a 1 y la ganancia sigue una curva pareja en decibeles,
/// así cada tramo del deslizador se oye como un cambio parecido.
enum Volumen {
    static let porDefecto = 0.7
    /// Decibeles entre el mínimo audible del deslizador y el máximo.
    static let rango = 36.0

    static func ganancia(_ deslizador: Double) -> Double {
        let s = max(0, min(1, deslizador))
        guard s > 0.005 else { return 0 }
        return pow(10, -rango * (1 - s) / 20)
    }
}

/// Texto de un tiempo en minutos y segundos.
enum Reloj {
    /// "4:07" para 247 s. Redondea hacia arriba: el último segundo se lee 0:01 y solo al terminar, 0:00.
    static func cuentaAtras(_ segundos: Double) -> String { texto(Int(max(0, segundos).rounded(.up))) }

    /// "4:07" para 247,9 s. Redondea hacia abajo, como un cronómetro.
    static func transcurrido(_ segundos: Double) -> String { texto(Int(max(0, segundos))) }

    private static func texto(_ total: Int) -> String {
        let m = total / 60, s = total % 60
        return "\(m):" + (s < 10 ? "0\(s)" : "\(s)")
    }
}

/// Una pausa en curso: desde cuándo y hasta cuándo. Lo que suena es lo que esté conectado en el tablero.
struct Sesion: Equatable {
    var inicio: Date
    var fin: Date?                  // nil = sin fin
    /// Cuándo empezó a sonar la guía de respiración (cambia al conectar otra dentro de la misma pausa).
    var inicioGuia: Date

    func restante(en fecha: Date) -> Double? { fin.map { max(0, $0.timeIntervalSince(fecha)) } }
    func transcurrido(en fecha: Date) -> Double { max(0, fecha.timeIntervalSince(inicio)) }
    func termino(en fecha: Date) -> Bool { fin.map { fecha >= $0 } ?? false }
    /// Una pausa sin fin que la persona para: cuenta como terminada si ya duró lo que la pausa más corta.
    func cuentaAlParar(en fecha: Date) -> Bool { fin == nil && transcurrido(en: fecha) >= Maceta.minimoSinFin }

    /// El tiempo que muestra la fila principal mientras suena: lo que falta, o lo que lleva si no tiene fin.
    func reloj(en fecha: Date) -> String {
        if let r = restante(en: fecha) { return Reloj.cuentaAtras(r) }
        return Reloj.transcurrido(transcurrido(en: fecha))
    }
}
