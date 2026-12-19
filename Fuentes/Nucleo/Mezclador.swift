import Foundation
import os

/// Mezcla las voces que suenan y hace los fundidos. Tiene varias pistas: en cada una suena una voz a la vez, con su
/// propio nivel, y todas las pistas suenan juntas (así se mezclan los sonidos que la persona conecta).
/// El hilo principal pide (`sonar`, `callar`, `fijarNivel`, `apagar`, `fijarVolumen`, `tocar`) y el hilo de audio
/// obedece en `render`. De vuelta, el hilo de audio deja a la vista lo último que sonó de acompañamiento (`oir`). Entre los dos solo hay un candado que el hilo de audio nunca espera: si está tomado,
/// sigue con lo que tenía y mira de nuevo en el próximo bloque.
///
/// El mezclador no retiene las voces: quien las pide las mantiene vivas mientras `usa(_:)` diga que sí.
/// Así el hilo de audio nunca libera memoria.
final class Mezclador {
    static let bloqueMaximo = 2048
    /// Cuántas voces pueden sonar juntas: una por pista.
    static let pistas = 6
    /// Capas para lo que va saliendo, entre todas las pistas.
    private static let salidasMaximas = 8
    /// Lo más corto que puede ser un fundido, en segundos: nada entra ni sale de golpe.
    private static let fundidoMinimo: Float = 0.005
    /// Lo que tarda en salir una campana cuando otra la reemplaza.
    private static let relevoCampana: Float = 0.05
    /// Con qué calma el nivel de una pista persigue su meta si no se pide otra cosa, en segundos.
    private static let tiempoNivel: Float = 0.35
    /// El nivel más alto que admite una pista: una fila con su volumen al máximo pasa de 1.
    static let nivelMaximo = 4.0
    /// La pista de lo que no pertenece a ninguna: una campana que sale.
    private static let sinPista = -1
    /// Cuántos cuadros guarda el oído: lo último que sonó de acompañamiento, para dibujarlo. Potencia de 2.
    static let oido = 2048

    private struct Capa {
        var voz: Unmanaged<Voz>?
        var x: Float = 0            // 0 = callada, 1 = plena
        var paso: Float = 0         // cambio de x por cuadro: positivo entra, negativo sale
        var nivel: Float = 1        // ganancia propia: la de su pista
        var pista: Int = Mezclador.sinPista
    }

    /// Lo que el hilo principal pide para una pista.
    private struct Pedido {
        var voz: Unmanaged<Voz>?
        var serie: UInt64 = 0
        var salida: Float = 2       // lo que tarda en salir lo que sonaba
        var entrada: Float = 2      // lo que tarda en entrar la voz nueva
        var nivel: Float = 1
        var tiempoNivel: Float = Mezclador.tiempoNivel     // con qué calma se llega a ese nivel
    }

    let frecuencia: Double
    /// La pista que el oído no escucha: la de la guía de respirar, que se dibuja por su reloj y no por cómo suena.
    private let pistaSinOido: Int
    private let candado = UnsafeMutablePointer<os_unfair_lock>.allocate(capacity: 1)

    // Lo que pide el hilo principal (bajo el candado).
    private let pedidos = UnsafeMutablePointer<Pedido>.allocate(capacity: Mezclador.pistas)
    private var volumenPedido: Float = 0
    private var campanaPedida: Unmanaged<Voz>?              // nil: que la campana se calle
    private var serieCampanaPedida: UInt64 = 0
    private var fundidoCampanaPedido: Float = Mezclador.relevoCampana     // lo que tarda en salir la campana que sonaba

    // Lo que usa el hilo de audio.
    private let actuales = UnsafeMutablePointer<Capa>.allocate(capacity: Mezclador.pistas)
    private let salidas = UnsafeMutablePointer<Capa>.allocate(capacity: Mezclador.salidasMaximas)
    private let seriesVistas = UnsafeMutablePointer<UInt64>.allocate(capacity: Mezclador.pistas)
    private let nivelesMeta = UnsafeMutablePointer<Float>.allocate(capacity: Mezclador.pistas)
    private let tiemposNivel = UnsafeMutablePointer<Float>.allocate(capacity: Mezclador.pistas)
    private var serieCampanaVista: UInt64 = 0
    private var campana: Unmanaged<Voz>?
    private var volumen: Float = 0
    private var volumenMeta: Float = 0
    private let tempIzq = UnsafeMutablePointer<Float>.allocate(capacity: Mezclador.bloqueMaximo)
    private let tempDer = UnsafeMutablePointer<Float>.allocate(capacity: Mezclador.bloqueMaximo)
    // El oído, del lado del hilo de audio: el acompañamiento del bloque en curso y un anillo con lo último que sonó.
    private let oidoBloque = UnsafeMutablePointer<Float>.allocate(capacity: Mezclador.bloqueMaximo)
    private let oidoAnillo = UnsafeMutablePointer<Float>.allocate(capacity: Mezclador.oido)
    private var oidoLugar = 0

    // Lo que publica el hilo de audio (bajo el candado).
    private var sinNada = true
    private var cuadrosPublicados: UInt64 = 0
    private var picoPublicado: Float = 0
    private let oidoPublicado = UnsafeMutablePointer<Float>.allocate(capacity: Mezclador.oido)
    private var oidoLugarPublicado = 0
    // Lo que el hilo de audio lleva anotado desde la última vez que publicó.
    private var cuadrosAnotados: UInt64 = 0
    private var picoAnotado: Float = 0

    /// `sinOido` es la pista que el oído deja fuera (ver `oir`); sin ella, las escucha todas.
    init(frecuencia: Double, sinOido: Int? = nil) {
        self.frecuencia = frecuencia
        pistaSinOido = sinOido ?? Self.sinPista
        candado.initialize(to: os_unfair_lock())
        pedidos.initialize(repeating: Pedido(), count: Self.pistas)
        actuales.initialize(repeating: Capa(), count: Self.pistas)
        salidas.initialize(repeating: Capa(), count: Self.salidasMaximas)
        seriesVistas.initialize(repeating: 0, count: Self.pistas)
        nivelesMeta.initialize(repeating: 1, count: Self.pistas)
        tiemposNivel.initialize(repeating: Self.tiempoNivel, count: Self.pistas)
        tempIzq.initialize(repeating: 0, count: Self.bloqueMaximo)
        tempDer.initialize(repeating: 0, count: Self.bloqueMaximo)
        oidoBloque.initialize(repeating: 0, count: Self.bloqueMaximo)
        oidoAnillo.initialize(repeating: 0, count: Self.oido)
        oidoPublicado.initialize(repeating: 0, count: Self.oido)
    }

    deinit {
        candado.deallocate()
        pedidos.deallocate()
        actuales.deallocate()
        salidas.deallocate()
        seriesVistas.deallocate()
        nivelesMeta.deallocate()
        tiemposNivel.deallocate()
        tempIzq.deallocate()
        tempDer.deallocate()
        oidoBloque.deallocate()
        oidoAnillo.deallocate()
        oidoPublicado.deallocate()
    }

    private static func pistaValida(_ pista: Int) -> Bool { pista >= 0 && pista < pistas }

    // MARK: Hilo principal

    /// En `pista` pasa a sonar `voz`, a ese `nivel`, con un fundido de `fundido` segundos; lo que sonaba ahí sale
    /// en el mismo tiempo. Las demás pistas siguen como estaban.
    /// Una voz que trae su propio comienzo (`entraSola`) entra de inmediato, y lo que sonaba sale igual en `fundido`.
    /// Si la voz pide su pista despejada (`despeje`), lo que sonaba ahí sale en ese tiempo cuando es más corto,
    /// también lo que ya venía saliendo.
    func sonar(_ voz: Voz, pista: Int = 0, nivel: Double = 1, fundido: Double) {
        guard Self.pistaValida(pista) else { return }
        let pedido = max(Self.fundidoMinimo, Float(fundido))
        let salida = max(Self.fundidoMinimo, min(pedido, Float(voz.despeje ?? fundido)))
        let entrada = voz.entraSola ? Self.fundidoMinimo : pedido
        os_unfair_lock_lock(candado)
        pedidos[pista].voz = Unmanaged.passUnretained(voz)
        pedidos[pista].serie &+= 1
        pedidos[pista].salida = salida
        pedidos[pista].entrada = entrada
        pedidos[pista].nivel = Self.nivelValido(nivel)
        sinNada = false
        os_unfair_lock_unlock(candado)
    }

    /// Cambia el nivel de lo que suena en `pista`, sin saltos: lo persigue con una constante de `segundos`
    /// (unas décimas cuando la mezcla se reacomoda; menos cuando sigue a un deslizador).
    func fijarNivel(pista: Int, _ nivel: Double, en segundos: Double = Double(Mezclador.tiempoNivel)) {
        guard Self.pistaValida(pista) else { return }
        let tiempo = segundos.isFinite ? max(Self.fundidoMinimo, Float(segundos)) : Self.tiempoNivel
        os_unfair_lock_lock(candado)
        pedidos[pista].nivel = Self.nivelValido(nivel)
        pedidos[pista].tiempoNivel = tiempo
        os_unfair_lock_unlock(candado)
    }

    /// Lleva lo que suena en `pista` al silencio en `fundido` segundos.
    func callar(pista: Int, fundido: Double) {
        guard Self.pistaValida(pista) else { return }
        os_unfair_lock_lock(candado)
        pedidos[pista].voz = nil
        pedidos[pista].serie &+= 1
        pedidos[pista].salida = max(Self.fundidoMinimo, Float(fundido))
        os_unfair_lock_unlock(candado)
    }

    /// Lleva todas las pistas al silencio en `fundido` segundos. La campana, si está sonando, sigue hasta apagarse sola.
    func callar(fundido: Double) {
        let salida = max(Self.fundidoMinimo, Float(fundido))
        os_unfair_lock_lock(candado)
        for p in 0..<Self.pistas {
            pedidos[p].voz = nil
            pedidos[p].serie &+= 1
            pedidos[p].salida = salida
        }
        os_unfair_lock_unlock(candado)
    }

    /// Lleva todo al silencio en `fundido` segundos, también la campana (el Mac se duerme, la app se cierra).
    func apagar(fundido: Double) {
        let salida = max(Self.fundidoMinimo, Float(fundido))
        os_unfair_lock_lock(candado)
        for p in 0..<Self.pistas {
            pedidos[p].voz = nil
            pedidos[p].serie &+= 1
            pedidos[p].salida = salida
        }
        campanaPedida = nil
        serieCampanaPedida &+= 1
        fundidoCampanaPedido = salida
        os_unfair_lock_unlock(candado)
    }

    /// Volumen general, como ganancia lineal (0 a 1). Cambia suave, en unas décimas de segundo.
    func fijarVolumen(_ ganancia: Double) {
        os_unfair_lock_lock(candado)
        volumenPedido = Float(max(0, min(1, ganancia)))
        os_unfair_lock_unlock(candado)
    }

    /// Toca una voz de una sola pasada encima de todo, sin fundido (la campana del final). `callar` no la corta;
    /// `apagar`, sí. Si otra campana seguía sonando, sale en un instante y entra la nueva.
    func tocar(_ voz: Voz) {
        os_unfair_lock_lock(candado)
        campanaPedida = Unmanaged.passUnretained(voz)
        serieCampanaPedida &+= 1
        fundidoCampanaPedido = Self.relevoCampana
        sinNada = false
        os_unfair_lock_unlock(candado)
    }

    /// Verdadero mientras el mezclador pueda llegar a leer `voz`: quien la creó no debe soltarla.
    func usa(_ voz: Voz) -> Bool {
        os_unfair_lock_lock(candado)
        defer { os_unfair_lock_unlock(candado) }
        let puntero = Unmanaged.passUnretained(voz).toOpaque()
        for p in 0..<Self.pistas {
            if pedidos[p].voz?.toOpaque() == puntero && pedidos[p].serie != seriesVistas[p] { return true }
            if actuales[p].voz?.toOpaque() == puntero { return true }
        }
        if campanaPedida?.toOpaque() == puntero && serieCampanaPedida != serieCampanaVista { return true }
        if campana?.toOpaque() == puntero { return true }
        for i in 0..<Self.salidasMaximas where salidas[i].voz?.toOpaque() == puntero { return true }
        return false
    }

    /// Verdadero cuando ya no queda nada sonando ni por sonar.
    var callado: Bool {
        os_unfair_lock_lock(candado)
        defer { os_unfair_lock_unlock(candado) }
        guard sinNada, serieCampanaPedida == serieCampanaVista else { return false }
        for p in 0..<Self.pistas where pedidos[p].serie != seriesVistas[p] { return false }
        return true
    }

    /// Cuántos cuadros se han mezclado desde que existe y el pico de la salida desde la última vez que se preguntó.
    /// Sirve para comprobar en vivo que el motor pide sonido y que el sonido existe (herramientas/ensayo.sh).
    func medidas() -> (cuadros: UInt64, pico: Float) {
        os_unfair_lock_lock(candado)
        defer { os_unfair_lock_unlock(candado) }
        let m = (cuadrosPublicados, picoPublicado)
        picoPublicado = 0
        return m
    }

    /// El oído: copia en `destino` los últimos `Mezclador.oido` cuadros de acompañamiento, del más viejo al más nuevo.
    /// Es la suma de las pistas, menos la que quedó fuera, con el nivel y el fundido de cada una, a un solo canal
    /// (la mitad de izquierda más derecha) y antes del volumen general: lo que suena, se oiga fuerte o despacio.
    /// Va un bloque atrás de lo que el hilo de audio está mezclando. La campana del final no entra.
    func oir(en destino: UnsafeMutablePointer<Float>) {
        os_unfair_lock_lock(candado)
        let desde = oidoLugarPublicado, resto = Self.oido - desde
        destino.update(from: oidoPublicado + desde, count: resto)
        (destino + resto).update(from: oidoPublicado, count: desde)
        os_unfair_lock_unlock(candado)
    }

    /// Vuelve al estado inicial. Solo se llama con el motor detenido: nadie más toca el mezclador en ese momento.
    func reiniciar() {
        os_unfair_lock_lock(candado)
        for p in 0..<Self.pistas {
            actuales[p] = Capa()
            pedidos[p].voz = nil
            seriesVistas[p] = pedidos[p].serie
            nivelesMeta[p] = 1
            tiemposNivel[p] = Self.tiempoNivel
        }
        for i in 0..<Self.salidasMaximas { salidas[i] = Capa() }
        campana = nil
        campanaPedida = nil
        serieCampanaVista = serieCampanaPedida
        volumen = 0
        sinNada = true
        cuadrosPublicados &+= cuadrosAnotados
        cuadrosAnotados = 0
        picoAnotado = 0
        picoPublicado = 0
        oidoAnillo.update(repeating: 0, count: Self.oido)
        oidoPublicado.update(repeating: 0, count: Self.oido)
        oidoLugar = 0
        oidoLugarPublicado = 0
        os_unfair_lock_unlock(candado)
    }

    private static func nivelValido(_ nivel: Double) -> Float {
        nivel.isFinite ? Float(max(0, min(nivelMaximo, nivel))) : 1
    }

    // MARK: Hilo de audio

    /// Llena `izq` y `der` con `cuadros` muestras.
    func render(izq: UnsafeMutablePointer<Float>, der: UnsafeMutablePointer<Float>, cuadros: Int) {
        if os_unfair_lock_trylock(candado) {
            for p in 0..<Self.pistas {
                if pedidos[p].serie != seriesVistas[p] {
                    seriesVistas[p] = pedidos[p].serie
                    cambiar(pista: p)
                }
                nivelesMeta[p] = pedidos[p].nivel
                tiemposNivel[p] = pedidos[p].tiempoNivel
            }
            if serieCampanaPedida != serieCampanaVista {
                serieCampanaVista = serieCampanaPedida
                let paso = 1 / (fundidoCampanaPedido * Float(frecuencia))
                // Una campana que ya venía saliendo sigue a su ritmo, pero nunca más lento que el fundido nuevo.
                for i in 0..<Self.salidasMaximas where salidas[i].voz != nil && salidas[i].pista == Self.sinPista {
                    if salidas[i].paso > -paso { salidas[i].paso = -paso }
                }
                // La campana que seguía sonando pasa a una capa y sale con su fundido, en vez de cortarse en seco.
                if let vieja = campana, !vieja.takeUnretainedValue().terminada {
                    salidas[lugarDeSalida()] = Capa(voz: vieja, x: 1, paso: -paso, nivel: 1, pista: Self.sinPista)
                }
                campana = campanaPedida
            }
            volumenMeta = volumenPedido
            // Las capas que ya salieron se sueltan aquí, bajo el candado, para que `usa` nunca vea un estado a medias.
            var quedan = false
            for p in 0..<Self.pistas where actuales[p].voz != nil { quedan = true }
            for i in 0..<Self.salidasMaximas where salidas[i].voz != nil {
                if salidas[i].x <= 0 { salidas[i].voz = nil } else { quedan = true }
            }
            if let c = campana {
                if c.takeUnretainedValue().terminada { campana = nil } else { quedan = true }
            }
            sinNada = !quedan
            cuadrosPublicados &+= cuadrosAnotados
            cuadrosAnotados = 0
            picoPublicado = max(picoPublicado, picoAnotado)
            picoAnotado = 0
            oidoPublicado.update(from: oidoAnillo, count: Self.oido)
            oidoLugarPublicado = oidoLugar
            os_unfair_lock_unlock(candado)
        }

        var hecho = 0
        while hecho < cuadros {
            let n = min(Self.bloqueMaximo, cuadros - hecho)
            bloque(izq: izq + hecho, der: der + hecho, cuadros: n)
            hecho += n
        }
        cuadrosAnotados &+= UInt64(max(0, cuadros))
    }

    /// En una pista, la voz que sonaba pasa a una capa de salida y entra la pedida. Se llama bajo el candado.
    private func cambiar(pista p: Int) {
        let pedido = pedidos[p]
        let paso = 1 / (pedido.salida * Float(frecuencia))
        // Las de esta pista que ya venían saliendo siguen a su ritmo, pero nunca más lento que el fundido nuevo.
        for i in 0..<Self.salidasMaximas where salidas[i].voz != nil && salidas[i].pista == p {
            if salidas[i].paso > -paso { salidas[i].paso = -paso }
        }
        if actuales[p].voz != nil, actuales[p].x > 0 {
            var sale = actuales[p]
            sale.paso = -paso
            salidas[lugarDeSalida()] = sale
        }
        if let nueva = pedido.voz {
            actuales[p] = Capa(voz: nueva, x: 0, paso: 1 / (pedido.entrada * Float(frecuencia)), nivel: pedido.nivel, pista: p)
        } else {
            actuales[p] = Capa()
        }
    }

    /// Una capa para algo que sale: una libre o, si no hay, la que menos se oye (lo que tenía se corta ahí;
    /// solo pasa con muchos cambios seguidos, y a esa altura ya casi no sonaba).
    private func lugarDeSalida() -> Int {
        var lugar = 0
        var menor = Float.greatestFiniteMagnitude
        for i in 0..<Self.salidasMaximas {
            if salidas[i].voz == nil { return i }
            let oido = salidas[i].x * salidas[i].nivel
            if oido < menor { menor = oido; lugar = i }
        }
        return lugar
    }

    /// Suma una capa a la salida con su fundido de igual potencia y su nivel, que avanza de `nivel0` a `nivel1`.
    ///
    /// Recibe la dirección de la capa y no la capa entera para modificar: aquí, fuera del candado, solo se escriben
    /// `x` y `paso`, que son del hilo de audio. La voz de la capa solo se lee; cambia nada más que bajo el candado,
    /// que es donde el hilo principal la mira en `usa`.
    /// Lo de una pista que el oído escucha queda además anotado en `oidoBloque`.
    @inline(__always)
    private func sumar(_ capa: UnsafeMutablePointer<Capa>, nivel0: Float, nivel1: Float,
                       izq: UnsafeMutablePointer<Float>, der: UnsafeMutablePointer<Float>, cuadros: Int) {
        guard let voz = capa.pointee.voz else { return }
        voz.takeUnretainedValue().generar(izq: tempIzq, der: tempDer, cuadros: cuadros)
        let x0 = capa.pointee.x
        let paso = capa.pointee.paso
        let x1 = max(0, min(1, x0 + paso * Float(cuadros)))
        // Fundido de igual potencia: lo que entra y lo que sale suman siempre la misma energía.
        let g0 = sin(x0 * Float.pi / 2) * nivel0, g1 = sin(x1 * Float.pi / 2) * nivel1
        let dg = (g1 - g0) / Float(cuadros)
        var g = g0
        if capa.pointee.pista != pistaSinOido && capa.pointee.pista != Self.sinPista {
            for i in 0..<cuadros {
                g += dg
                let a = tempIzq[i] * g, b = tempDer[i] * g
                izq[i] += a
                der[i] += b
                oidoBloque[i] += 0.5 * (a + b)
            }
        } else {
            for i in 0..<cuadros {
                g += dg
                izq[i] += tempIzq[i] * g
                der[i] += tempDer[i] * g
            }
        }
        capa.pointee.x = x1
        if x1 >= 1 && paso > 0 { capa.pointee.paso = 0 }
    }

    private func bloque(izq: UnsafeMutablePointer<Float>, der: UnsafeMutablePointer<Float>, cuadros: Int) {
        for i in 0..<cuadros { izq[i] = 0; der[i] = 0; oidoBloque[i] = 0 }

        // Lo que suena en cada pista. Su nivel persigue la meta sin saltos.
        for p in 0..<Self.pistas where actuales[p].voz != nil {
            let alfaNivel = 1 - expf(-Float(cuadros) / (Float(frecuencia) * tiemposNivel[p]))
            let n0 = actuales[p].nivel
            var n1 = n0 + (nivelesMeta[p] - n0) * alfaNivel
            if abs(n1 - nivelesMeta[p]) < 1e-5 { n1 = nivelesMeta[p] }
            sumar(actuales + p, nivel0: n0, nivel1: n1, izq: izq, der: der, cuadros: cuadros)
            actuales[p].nivel = n1
        }

        // Lo que va saliendo, con el nivel que tenía al empezar a salir.
        for i in 0..<Self.salidasMaximas where salidas[i].voz != nil && salidas[i].x > 0 {
            let n = salidas[i].nivel
            sumar(salidas + i, nivel0: n, nivel1: n, izq: izq, der: der, cuadros: cuadros)
        }

        // Lo que el oído escuchó en este bloque pasa a su anillo.
        var lugar = oidoLugar
        for i in 0..<cuadros {
            oidoAnillo[lugar] = oidoBloque[i]
            lugar = (lugar + 1) & (Self.oido - 1)
        }
        oidoLugar = lugar

        // La campana va encima de las capas, sin fundido propio: empieza con su golpe y se apaga sola.
        if let c = campana {
            c.takeUnretainedValue().generar(izq: tempIzq, der: tempDer, cuadros: cuadros)
            for i in 0..<cuadros {
                izq[i] += tempIzq[i]
                der[i] += tempDer[i]
            }
        }

        // Volumen general: persigue su meta con una constante de 0,08 s.
        let alfa = 1 - expf(-Float(cuadros) / (Float(frecuencia) * 0.08))
        let v0 = volumen
        let v1 = v0 + (volumenMeta - v0) * alfa
        let dv = (v1 - v0) / Float(cuadros)
        var v = v0
        var pico = picoAnotado
        for i in 0..<cuadros {
            v += dv
            let a = Self.conTecho(izq[i] * v), b = Self.conTecho(der[i] * v)
            izq[i] = a
            der[i] = b
            pico = max(pico, max(abs(a), abs(b)))
        }
        picoAnotado = pico
        volumen = abs(v1 - volumenMeta) < 1e-6 ? volumenMeta : v1
    }

    /// Techo suave: hasta 0,9 la señal pasa intacta; lo que pase de ahí se redondea y nunca llega a 1.
    /// Solo actúa si varios sonidos fuertes coinciden con el volumen al máximo (dos grabaciones que se cruzan,
    /// o el cuenco sobre una de ellas): sin esto, ese pico se recortaría en seco.
    @inline(__always)
    private static func conTecho(_ x: Float) -> Float {
        let a = abs(x)
        if a <= 0.9 { return x }
        let y = 0.9 + 0.1 * tanhf((a - 0.9) * 10)
        return x < 0 ? -y : y
    }
}
