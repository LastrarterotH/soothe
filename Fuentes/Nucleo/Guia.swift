import Foundation

/// Una nota de la guía de respirar: cuándo se toca dentro del ciclo, cuál es y con cuánta fuerza.
struct NotaGuia: Equatable {
    /// Segundos desde que empieza el ciclo.
    var segundo: Double
    /// Número de nota MIDI: 60 es el do central y cada número es un semitono.
    var nota: Int
    /// La fuerza del golpe, de 1 a 127.
    var fuerza: Int
}

/// La guía de respirar de un patrón: notas de vibráfono que marcan su ritmo, una por segundo para que se puedan contar.
/// Suben mientras se inhala, bajan mientras se exhala y repiten la misma mientras se sostiene el aire.
///
/// Las notas se escriben aquí y de aquí sale todo lo demás: `herramientas/sonidos/guias.sh` las toca con un vibráfono
/// muestreado y deja la grabación en Recursos/Sonidos, la figura de "La ciencia" las dibuja y las pruebas comprueban
/// que la grabación las traiga donde están escritas.
struct Guia: Equatable {
    var patron: PatronRespiracion
    /// La grabación con que suena: nombre del archivo de Recursos/Sonidos, sin extensión.
    var archivo: String
    var notas: [NotaGuia]

    /// El fa central de la guía, en hercios. No es el de la afinación corriente (349,2 Hz) sino el del cuenco
    /// de la app: así la guía y el cuenco suenan afinados entre sí.
    static let fa = 346.3

    /// La frecuencia de una nota con esa afinación, en hercios.
    static func hercios(_ nota: Int) -> Double { fa * pow(2, Double(nota - 65) / 12) }
}

extension Guia {
    private typealias Golpe = (nota: Int, fuerza: Int)

    // Las siete notas que usa, de grave a aguda. Son de la escala pentatónica de fa (fa, sol, la, do y re):
    // sin semitonos, cualquier nota suena bien sobre la cola de las anteriores.
    private static let fa3 = 53, sol3 = 55, la3 = 57, do4 = 60, re4 = 62, fa4 = 65, la4 = 69

    /// Golpes seguidos, uno por segundo a partir de `desde`.
    private static func seguidos(_ golpes: [Golpe], desde: Double) -> [NotaGuia] {
        golpes.enumerated().map { NotaGuia(segundo: desde + Double($0.offset), nota: $0.element.nota, fuerza: $0.element.fuerza) }
    }

    /// La subida de cuatro segundos: cada nota más aguda y un poco más fuerte que la anterior.
    private static let subida: [Golpe] = [(la3, 52), (do4, 60), (fa4, 68), (la4, 76)]
    /// La bajada de seis segundos: cada nota más grave y un poco más suave.
    private static let bajada: [Golpe] = [(fa4, 72), (re4, 66), (do4, 60), (la3, 54), (sol3, 49), (fa3, 45)]

    /// Marea: cuatro notas que suben y seis que bajan.
    static let marea = Guia(patron: .lenta(inhalar: 4, exhalar: 6), archivo: "guia-marea",
                            notas: seguidos(subida, desde: 0) + seguidos(bajada, desde: 4))

    /// Suspiro: la subida se parte en dos tiempos. Dos notas a paso de segundo y otras dos seguidas, dentro del
    /// segundo de la inhalación corta. Después, la bajada de Marea. En la pausa del final no suena ninguna.
    static let suspiro = Guia(patron: .suspiro(primera: 2, segunda: 1, exhalar: 6, descanso: 1), archivo: "guia-suspiro",
                              notas: [NotaGuia(segundo: 0, nota: la3, fuerza: 52), NotaGuia(segundo: 1, nota: do4, fuerza: 60),
                                      NotaGuia(segundo: 2, nota: fa4, fuerza: 68), NotaGuia(segundo: 2.5, nota: la4, fuerza: 76)]
                                  + seguidos(bajada, desde: 3))

    /// Caja: sube, repite la nota de arriba mientras se sostiene el aire, baja y repite la de abajo.
    /// Las repetidas van más suaves: marcan los segundos sin pedir que se haga nada.
    static let caja = Guia(patron: .caja(lado: 4), archivo: "guia-caja",
                           notas: seguidos(subida, desde: 0)
                               + seguidos([Golpe](repeating: (la4, 56), count: 4), desde: 4)
                               + seguidos([(fa4, 70), (do4, 62), (la3, 54), (fa3, 47)], desde: 8)
                               + seguidos([Golpe](repeating: (fa3, 42), count: 4), desde: 12))
}
