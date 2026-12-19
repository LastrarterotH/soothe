import Foundation

/// Un tramo de un ciclo de respiración. `desde` y `hasta` dicen qué tan llenos están los pulmones (0 a 1).
struct TramoRespiracion: Equatable {
    enum Tipo: String { case inhalar, exhalar, sostener }
    var tipo: Tipo
    var segundos: Double
    var desde: Double
    var hasta: Double
    /// Lo que el panel le dice a la persona durante el tramo ("Inhala", "Exhala").
    var rotulo: String = ""
}

/// Un patrón de respiración: los tramos de un ciclo, que se repite. El sonido y el texto del panel salen de aquí.
struct PatronRespiracion: Equatable {
    var tramos: [TramoRespiracion]

    var ciclo: Double { tramos.reduce(0) { $0 + $1.segundos } }
    var porMinuto: Double { 60 / ciclo }

    struct Estado: Equatable {
        var tramo: Int
        var tipo: TramoRespiracion.Tipo
        /// Avance dentro del tramo, de 0 a 1.
        var avance: Double
        /// Qué tan llenos están los pulmones, de 0 a 1.
        var lleno: Double
        /// Lo que hay que hacer ahora, en una o dos palabras.
        var rotulo: String = ""
    }

    /// El estado a los `t` segundos de haber empezado. El llenado sigue medio coseno: parte y llega sin brusquedad.
    func estado(en t: Double) -> Estado {
        let total = ciclo
        guard total > 0, !tramos.isEmpty else { return Estado(tramo: 0, tipo: .sostener, avance: 0, lleno: 0) }
        var resto = t.truncatingRemainder(dividingBy: total)
        if resto < 0 { resto += total }
        for (i, tramo) in tramos.enumerated() {
            if resto < tramo.segundos || i == tramos.count - 1 {
                let u = tramo.segundos > 0 ? min(1, max(0, resto / tramo.segundos)) : 1
                let suave = 0.5 - 0.5 * cos(Double.pi * u)
                return Estado(tramo: i, tipo: tramo.tipo, avance: u, lleno: tramo.desde + (tramo.hasta - tramo.desde) * suave,
                              rotulo: tramo.rotulo)
            }
            resto -= tramo.segundos
        }
        return Estado(tramo: 0, tipo: tramos[0].tipo, avance: 0, lleno: tramos[0].desde, rotulo: tramos[0].rotulo)
    }

    /// Respiración lenta y pareja: `inhalar` segundos hacia adentro y `exhalar` hacia afuera.
    static func lenta(inhalar: Double, exhalar: Double) -> PatronRespiracion {
        PatronRespiracion(tramos: [
            TramoRespiracion(tipo: .inhalar, segundos: inhalar, desde: 0, hasta: 1, rotulo: "Inhala"),
            TramoRespiracion(tipo: .exhalar, segundos: exhalar, desde: 1, hasta: 0, rotulo: "Exhala"),
        ])
    }

    /// Respiración en caja: inhalar, sostener el aire, exhalar y sostener otra vez, cada parte de `lado` segundos.
    static func caja(lado: Double) -> PatronRespiracion {
        PatronRespiracion(tramos: [
            TramoRespiracion(tipo: .inhalar, segundos: lado, desde: 0, hasta: 1, rotulo: "Inhala"),
            TramoRespiracion(tipo: .sostener, segundos: lado, desde: 1, hasta: 1, rotulo: "Sostén"),
            TramoRespiracion(tipo: .exhalar, segundos: lado, desde: 1, hasta: 0, rotulo: "Exhala"),
            TramoRespiracion(tipo: .sostener, segundos: lado, desde: 0, hasta: 0, rotulo: "Sostén"),
        ])
    }

    /// Suspiro cíclico: una inhalación, una segunda más corta que termina de llenar, y una exhalación larga.
    static func suspiro(primera: Double, segunda: Double, exhalar: Double, descanso: Double) -> PatronRespiracion {
        PatronRespiracion(tramos: [
            TramoRespiracion(tipo: .inhalar, segundos: primera, desde: 0, hasta: 0.72, rotulo: "Inhala"),
            TramoRespiracion(tipo: .inhalar, segundos: segunda, desde: 0.72, hasta: 1, rotulo: "Un poco más"),
            TramoRespiracion(tipo: .exhalar, segundos: exhalar, desde: 1, hasta: 0, rotulo: "Exhala"),
            TramoRespiracion(tipo: .sostener, segundos: descanso, desde: 0, hasta: 0, rotulo: "Exhala"),
        ])
    }
}
