import Foundation

/// La Onda de la app: junta lo que dice el conductor (qué suena y por dónde va la respiración) con lo que oye el
/// mezclador, y entrega la figura de cada instante. La ventanita y el ícono de la barra le piden la señal cada vez
/// que se van a dibujar, y ella avanza lo que haya pasado desde la última vez. No usa pantalla: el ensayo del motor
/// también la corre.
@MainActor
final class EnteOnda {
    private let modelo: ModeloApp
    private var seguidor = SeguidorOnda()
    private var oido = OidoOnda(frecuencia: MotorSonido.frecuencia)
    private let cuadros = UnsafeMutablePointer<Float>.allocate(capacity: Mezclador.oido)
    /// Cuándo avanzó por última vez, en segundos desde que el Mac encendió.
    private var ultimo: TimeInterval?

    init(modelo: ModeloApp) {
        self.modelo = modelo
        cuadros.initialize(repeating: 0, count: Mezclador.oido)
    }

    deinit { cuadros.deallocate() }

    /// Hay algo que dibujar de nuevo: suena una pausa, o terminó y la onda todavía vuelve a su lugar.
    var despierta: Bool { modelo.conductor.sonando || !seguidor.senal.enReposo }

    /// Lo que la ventanita dice bajo la onda: lo mismo que la cabecera del panel, al compás de lo que se oye.
    /// En silencio no dice nada.
    var palabra: String {
        let c = modelo.conductor
        return c.sonando ? c.estado(en: modelo.hora.addingTimeInterval(-modelo.atrasoSonido)) : ""
    }

    /// La Onda de este instante. `sinMovimiento`: la persona pidió reducir el movimiento.
    func senal(sinMovimiento: Bool = false) -> SenalOnda {
        let ahora = ProcessInfo.processInfo.systemUptime
        guard let antes = ultimo else {
            ultimo = ahora
            return avanzar(1.0 / 60, sinMovimiento)
        }
        // Si dos piden la señal en el mismo cuadro, reciben la misma.
        guard ahora - antes >= 0.004 else { return seguidor.senal }
        ultimo = ahora
        // Después de un rato sin dibujar (la onda estaba quieta) no se da un salto: se retoma de a poco.
        return avanzar(min(0.1, ahora - antes), sinMovimiento)
    }

    private func avanzar(_ dt: Double, _ sinMovimiento: Bool) -> SenalOnda {
        let c = modelo.conductor
        var m = MomentoOnda(suena: c.sonando, sinMovimiento: sinMovimiento)
        if c.sonando, let guia = c.guiaConectada, let sesion = c.sesion {
            m.guia = guia
            // Lo que se mezcla ahora se oye un momento después: la onda espera lo mismo.
            m.tiempoGuia = modelo.hora.timeIntervalSince(sesion.inicioGuia) - modelo.atrasoSonido
        }
        if c.sonando, !c.acompanan.isEmpty, modelo.oir(en: cuadros) {
            oido.medir(cuadros, ganancia: Mezcla.raiz(c.conectadas.map(\.familia)), dt: dt)
        } else {
            oido.callar(dt: dt)
        }
        m.nivel = oido.nivel
        m.lento = oido.lento
        m.bandas = oido.bandas
        return seguidor.paso(m, dt: dt)
    }
}
