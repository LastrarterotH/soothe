// Ensayo en vivo y en silencio. Enciende en este Mac el mismo motor de sonido de la app, con la salida muda,
// y comprueba tres cosas: que cada calma llega a sonar, que una pausa completa hace lo que debe con las mismas
// reglas que mueven el panel (empezar, conectar y desconectar sonidos, el volumen, el final con su cuenco, parar,
// el Mac que se duerme), y que la Onda sigue a lo que de verdad sale del mezclador.
// No se oye nada. Lo usa herramientas/ensayo.sh. Se compila con Fuentes/Nucleo, MotorSonido.swift, ModeloApp.swift
// y EnteOnda.swift.
//
//   ensayo [carpeta de sonidos]      por defecto, Recursos/Sonidos
import AppKit
import AVFoundation

setvbuf(stdout, nil, _IOLBF, 0)

var fallas: [String] = []

func anotar(_ bien: Bool, _ texto: String, _ detalle: String = "") {
    print((bien ? "  ok    " : "  FALLA ") + texto + (detalle.isEmpty ? "" : "   " + detalle))
    if !bien { fallas.append(texto) }
}

/// Deja correr el hilo principal: ahí llegan las grabaciones que se leen en segundo plano y los relojes del motor.
func dejarPasar(_ segundos: Double) {
    RunLoop.main.run(until: Date().addingTimeInterval(segundos))
}

func decibeles(_ lineal: Float) -> String {
    lineal > 0 ? String(format: "%6.1f dBFS", 20 * log10(Double(lineal))) : "   silencio"
}

// MARK: El motor, calma por calma

@MainActor
func ensayarMotor(carpeta: URL) {
    let sonido = MotorSonido(carpeta: carpeta, mudo: true)
    sonido.volumen = 1
    var cambiosDeSalida = 0
    sonido.alCambiarSalida = { cambiosDeSalida += 1 }

    print("\nAntes de empezar")
    dejarPasar(0.3)
    anotar(!sonido.encendido && sonido.medidas().cuadros == 0, "Recién creado, el motor no está encendido ni pide sonido")

    print("\nCada calma, un segundo y medio (el pico se mide cuando el sonido anterior ya salió)")
    let frecuencia = MotorSonido.frecuencia
    for calma in Catalogo.calmas {
        var respondio = false
        var falla: FallaSonido?
        _ = sonido.medidas()
        let antes = sonido.medidas().cuadros
        let pedida = Date()
        // Cada calma suena sola: lo anterior, que puede ser de otra fila, se calla primero.
        sonido.callar(fundido: 0.05)
        sonido.sonar(calma, nivel: 1, fundido: 0.05) { falla = $0; respondio = true }
        let limite = Date().addingTimeInterval(5)
        while !respondio && Date() < limite { dejarPasar(0.02) }
        let demora = Date().timeIntervalSince(pedida)
        guard respondio else {
            anotar(false, calma.nombre, "no respondió en 5 segundos")
            continue
        }
        if let falla {
            anotar(false, calma.nombre, falla.description)
            continue
        }
        dejarPasar(0.3)
        _ = sonido.medidas()                // hasta aquí todavía se oía lo anterior
        dejarPasar(1.2)
        let m = sonido.medidas()
        let pedidos = Double(m.cuadros - antes) / frecuencia
        // El motor tiene que haber pedido cerca de un segundo y medio de sonido, y el sonido tiene que existir sin llegar al tope.
        let bien = sonido.encendido && pedidos > 1.0 && pedidos < 2.5 && m.pico > 0.002 && m.pico < 1
        anotar(bien, calma.nombre.padding(toLength: 9, withPad: " ", startingAt: 0),
               String(format: "empezó a los %3.0f ms, el motor pidió %.2f s, pico %@", demora * 1000, pedidos, decibeles(m.pico)))
    }

    print("\nEl cuenco del final y el corte")
    sonido.prepararCampana()
    dejarPasar(0.5)
    sonido.campana()
    sonido.callar(fundido: 0.3)
    dejarPasar(0.7)                         // lo que sonaba ya salió: queda solo el cuenco
    _ = sonido.medidas()
    dejarPasar(0.8)
    let conCampana = sonido.medidas().pico
    anotar(sonido.encendido && conCampana > 0.01, "El cuenco del final suena aunque lo demás ya calló", "pico " + decibeles(conCampana))

    sonido.apagar()
    let alApagar = sonido.medidas().cuadros
    dejarPasar(0.5)
    let despues = sonido.medidas()
    anotar(!sonido.encendido && despues.cuadros == alApagar && despues.pico == 0,
           "Apagar corta también el cuenco y detiene el motor")

    var volvio = false
    sonido.sonar(Catalogo.calmas[0], nivel: 1, fundido: 0.05) { volvio = $0 == nil }
    dejarPasar(1)
    let pico = sonido.medidas().pico
    anotar(volvio && sonido.encendido && pico > 0.002, "Después de apagar, el motor vuelve a encender y suena", "pico " + decibeles(pico))

    print("\nVarias filas a la vez")
    // Una de cada fila, con las grabaciones leyéndose del disco al mismo tiempo.
    let mezcla = Familia.allCases.compactMap { Catalogo.de($0).last }
    let niveles = Mezcla.niveles(mezcla.map(\.familia))
    var empezaron = 0
    for calma in mezcla {
        sonido.sonar(calma, nivel: niveles[calma.familia] ?? 1, fundido: 0.05) { if $0 == nil { empezaron += 1 } }
    }
    let espera = Date().addingTimeInterval(5)
    while empezaron < mezcla.count && Date() < espera { dejarPasar(0.02) }
    dejarPasar(0.4)
    _ = sonido.medidas()
    dejarPasar(1.2)
    let juntos = sonido.medidas().pico
    anotar(empezaron == mezcla.count && sonido.encendido && juntos > 0.01 && juntos < 1,
           "Cinco sonidos, uno por fila, suenan juntos sin llegar al tope",
           mezcla.map(\.nombre).joined(separator: " + ") + ", pico " + decibeles(juntos))
    // Se quitan de a una fila: el motor sigue hasta que sale la última.
    for calma in mezcla.dropLast() { sonido.quitar(calma.familia, fundido: 0.05) }
    dejarPasar(0.4)
    _ = sonido.medidas()
    dejarPasar(0.8)
    let queda = sonido.medidas().pico
    anotar(sonido.encendido && queda > 0.0005, "Al quitar cuatro filas, la que queda sigue sonando", "pico " + decibeles(queda))
    if let ultima = mezcla.last { sonido.quitar(ultima.familia, fundido: 0.05) }
    dejarPasar(0.3)

    sonido.callar(fundido: 0.1)
    dejarPasar(2)
    anotar(!sonido.encendido, "Con todo en silencio, el motor deja de pedir sonido")
    anotar(cambiosDeSalida == 0, "La salida de audio no cambió durante el ensayo",
           cambiosDeSalida == 0 ? "" : "cambió \(cambiosDeSalida) veces: repite el ensayo sin tocar los audífonos")
}

// MARK: Una pausa completa

/// El mismo modelo que mueve el panel, con el motor mudo y un reloj que se puede adelantar
/// para no esperar los minutos de verdad.
@MainActor
func ensayarPausa(carpeta: URL) {
    print("\nUna pausa de 3 minutos con las reglas de la app (el reloj se adelanta)")
    guard let marea = Catalogo.calma("marea"), let arroyo = Catalogo.calma("arroyo"), let rosa = Catalogo.calma("rosa") else {
        anotar(false, "El catálogo trae Marea, Arroyo y Rosa")
        return
    }
    var adelanto: TimeInterval = 0
    let ahora = { Date().addingTimeInterval(adelanto) }
    let sonido = MotorSonido(carpeta: carpeta, mudo: true)
    let modelo = ModeloApp(conductor: Conductor(Preferencias(mezcla: [arroyo.id], minutos: 3)), sonido: sonido, ahora: ahora)
    let dormir = { NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.willSleepNotification, object: nil) }
    func conectados() -> [String] { modelo.conductor.conectadas.map(\.id) }

    anotar(!modelo.conductor.sonando && !sonido.encendido, "Al abrir no suena nada")

    // Empezar con Arroyo conectado: la grabación se lee del disco y entra de a poco.
    modelo.alternar()
    dejarPasar(Fundido.entrada + 0.6)
    _ = sonido.medidas()
    dejarPasar(1.2)
    var m = sonido.medidas()
    let inicio = modelo.conductor.sesion?.inicio
    let reloj = modelo.conductor.reloj(en: ahora())
    anotar(modelo.conductor.sonando && conectados() == [arroyo.id] && sonido.encendido && m.pico > 0.01,
           "Empezar hace sonar lo conectado", "Arroyo, pico " + decibeles(m.pico))
    anotar(reloj.hasPrefix("2:5"), "El panel cuenta hacia atrás desde 3:00", "va en " + reloj)

    // Un cable de Rosa a Marea con la pausa en curso: se suman a lo que suena.
    modelo.conectar([rosa, marea])
    dejarPasar(Fundido.cambio + 0.6)
    _ = sonido.medidas()
    dejarPasar(1.2)
    m = sonido.medidas()
    anotar(modelo.conductor.sonando && conectados() == [marea.id, arroyo.id, rosa.id] && modelo.conductor.sesion?.inicio == inicio
           && sonido.encendido && m.pico > 0.01 && modelo.conductor.estado(en: ahora()) != "Suenan 3 sonidos",
           "Conectar otros sonidos los suma, la cuenta sigue y la cabecera guía la respiración",
           "Marea + Arroyo + Rosa, pico " + decibeles(m.pico) + ", dice \"" + modelo.conductor.estado(en: ahora()) + "\"")

    // Desconectar hasta dejar solo Rosa.
    modelo.tocar(arroyo)
    modelo.tocar(marea)
    dejarPasar(Fundido.cambio + 0.6)
    _ = sonido.medidas()
    dejarPasar(1.2)
    m = sonido.medidas()
    let picoNormal = m.pico
    anotar(modelo.conductor.sonando && conectados() == [rosa.id] && modelo.conductor.sesion?.inicio == inicio && sonido.encendido
           && m.pico > 0.01, "Desconectar un sonido lo saca y lo demás sigue sonando", "queda Rosa, pico " + decibeles(m.pico))

    // El deslizador de volumen.
    modelo.fijarVolumen(0.3)
    dejarPasar(0.6)
    _ = sonido.medidas()
    dejarPasar(1.2)
    let picoBajo = sonido.medidas().pico
    let bajo = picoNormal > 0 && picoBajo > 0 ? 20 * log10(Double(picoBajo / picoNormal)) : 0
    let esperado = 20 * log10(Volumen.ganancia(0.3) / Volumen.ganancia(Volumen.porDefecto))
    anotar(abs(bajo - esperado) < 3.5, "Bajar el volumen baja lo que sale", String(format: "%.1f dB (se esperaban %.1f)", bajo, esperado))
    modelo.fijarVolumen(Volumen.porDefecto)
    dejarPasar(0.6)

    // El volumen de la fila: mueve solo ese sonido, sin tocar el volumen general.
    modelo.fijarVolumen(de: .ruido, 1)
    dejarPasar(0.6)
    _ = sonido.medidas()
    dejarPasar(1.2)
    let picoFila = sonido.medidas().pico
    let subio = picoNormal > 0 && picoFila > 0 ? 20 * log10(Double(picoFila / picoNormal)) : 0
    let esperadoFila = 20 * log10(Mezcla.gananciaFila(1) / Mezcla.gananciaFila(Mezcla.volumenPorDefecto))
    anotar(abs(subio - esperadoFila) < 3.5 && picoFila < 1, "Subir el volumen de una fila la hace sonar más fuerte, sin llegar al tope",
           String(format: "%.1f dB (se esperaban %.1f)", subio, esperadoFila))
    modelo.fijarVolumen(de: .ruido, 0)
    dejarPasar(0.6)
    _ = sonido.medidas()
    dejarPasar(0.8)
    let picoCero = sonido.medidas().pico
    anotar(modelo.conductor.sonando && sonido.encendido && picoCero < 0.0005,
           "Con el volumen de la fila en cero queda en silencio, y la pausa y el motor siguen", "pico " + decibeles(picoCero))
    modelo.fijarVolumen(de: .ruido, Mezcla.volumenPorDefecto)
    dejarPasar(0.6)
    _ = sonido.medidas()
    dejarPasar(1.2)
    let picoDeVuelta = sonido.medidas().pico
    let vuelta = picoNormal > 0 && picoDeVuelta > 0 ? 20 * log10(Double(picoDeVuelta / picoNormal)) : -99
    anotar(abs(vuelta) < 3.5, "Al volver a la marca suena como antes", String(format: "%.1f dB de diferencia", vuelta))

    // Pasan los tres minutos.
    let pausasAntes = modelo.conductor.pausas
    adelanto += 3 * 60
    dejarPasar(0.7)
    let fin = Date()
    anotar(!modelo.conductor.sonando && modelo.conductor.aviso == nil && sonido.encendido,
           "Al cumplirse el tiempo la pausa termina sola y el sonido se va de a poco")
    anotar(pausasAntes == 0 && modelo.conductor.pausas == 1, "Esa pausa, que llegó a su cuenco, suma una hoja a la maceta",
           "van \(modelo.conductor.pausas)")
    dejarPasar(Fundido.final + 0.3)
    _ = sonido.medidas()
    dejarPasar(1.5)
    let cola = sonido.medidas().pico
    // A esta altura el ruido ya salió (sonaba a unos -26 dBFS) y del cuenco queda la cola, mucho más baja.
    anotar(sonido.encendido && cola > 0.001 && cola < 0.02, "A los nueve segundos solo queda la cola del cuenco", "pico " + decibeles(cola))
    let limite = fin.addingTimeInterval(40)
    while sonido.encendido && Date() < limite { dejarPasar(0.25) }
    let tardo = Date().timeIntervalSince(fin)
    anotar(!sonido.encendido && tardo > 15 && tardo < 30, "Cuando el cuenco termina de sonar, el motor se apaga solo",
           String(format: "a los %.0f s del final", tardo))

    print("\nEl Mac se duerme (aviso simulado), Parar y una pausa sin fin")
    modelo.alternar()
    dejarPasar(1)
    let sonaba = modelo.conductor.sonando && sonido.encendido
    dormir()
    dejarPasar(0.3)
    let alDormir = sonido.medidas().cuadros
    dejarPasar(0.4)
    anotar(sonaba && !modelo.conductor.sonando && modelo.conductor.aviso == nil && !sonido.encendido
           && sonido.medidas().cuadros == alDormir,
           "Si el Mac se duerme con una pausa en curso, todo se corta y no queda aviso")
    anotar(modelo.conductor.pausas == 1, "Una pausa que se cortó porque el Mac se durmió no suma", "van \(modelo.conductor.pausas)")

    modelo.alternar()
    dejarPasar(1)
    adelanto += 3 * 60
    dejarPasar(1)
    let enElFinal = !modelo.conductor.sonando && sonido.encendido
    dormir()
    dejarPasar(0.3)
    anotar(enElFinal && !sonido.encendido, "Si se duerme durante el final de una pausa, también se corta el cuenco")

    modelo.alternar()
    dejarPasar(1)
    let antesDeParar = modelo.conductor.sonando && sonido.encendido
    modelo.alternar()
    let paro = !modelo.conductor.sonando
    dejarPasar(Fundido.parada + 1.2)
    anotar(antesDeParar && paro && !sonido.encendido, "Parar lleva el sonido al silencio y el motor descansa")

    modelo.fijarMinutos(0)
    modelo.alternar()
    dejarPasar(1)
    adelanto += 2 * 60 * 60
    dejarPasar(0.7)
    let sigue = modelo.conductor.sonando && sonido.encendido
    let lleva = modelo.conductor.reloj(en: ahora())
    let pausasSinFin = modelo.conductor.pausas
    modelo.alternar()
    dejarPasar(Fundido.parada + 1.2)
    anotar(sigue && !sonido.encendido, "Una pausa sin fin sigue sonando dos horas después, hasta que se para", "llevaba " + lleva)
    anotar(modelo.conductor.pausas == pausasSinFin + 1, "Parar una pausa sin fin que duró más de tres minutos suma una hoja",
           "van \(modelo.conductor.pausas)")

    // Desconectar lo último que suena termina la pausa, sin cuenco.
    modelo.fijarMinutos(3)
    modelo.alternar()
    dejarPasar(1)
    let sonabaRosa = modelo.conductor.sonando && sonido.encendido
    let antesDeDesconectar = modelo.conductor.pausas
    modelo.tocar(rosa)
    let termino = !modelo.conductor.sonando && conectados().isEmpty
    dejarPasar(Fundido.parada + 1.2)
    anotar(sonabaRosa && termino && !sonido.encendido, "Desconectar el último sonido termina la pausa y el motor descansa")
    anotar(modelo.conductor.pausas == antesDeDesconectar, "Esa pausa, cortada al segundo, no suma", "van \(modelo.conductor.pausas)")
    modelo.alternar()
    dejarPasar(0.5)
    anotar(!modelo.conductor.sonando && !sonido.encendido, "Sin nada conectado, Empezar no hace nada")

    // Sin la carpeta de sonidos, una grabación no se encuentra. Lo que se sintetiza en el momento (un ruido) suena igual.
    let sinArchivos = MotorSonido(carpeta: nil, mudo: true)
    let otro = ModeloApp(conductor: Conductor(Preferencias(mezcla: [arroyo.id, rosa.id])), sonido: sinArchivos)
    otro.alternar()
    dejarPasar(0.5)
    anotar(otro.conductor.sonando && otro.conductor.conectadas.map(\.id) == [rosa.id]
           && otro.conductor.aviso == "Falta la grabación \"arroyo\"." && sinArchivos.encendido,
           "Si falta una grabación, ese sonido se desconecta, el panel dice por qué y lo demás suena", otro.conductor.aviso ?? "sin aviso")
    otro.alternar()
    dejarPasar(Fundido.parada + 1.2)
    // Las guías de respirar también son grabaciones: sin la suya, la guía se desconecta y lo demás sigue.
    let sinGuia = MotorSonido(carpeta: nil, mudo: true)
    let tercero = ModeloApp(conductor: Conductor(Preferencias(mezcla: [marea.id, rosa.id])), sonido: sinGuia)
    tercero.alternar()
    dejarPasar(0.5)
    anotar(tercero.conductor.sonando && tercero.conductor.conectadas.map(\.id) == [rosa.id] && !tercero.conductor.respira
           && tercero.conductor.aviso == "Falta la grabación \"\(Guia.marea.archivo)\"." && sinGuia.encendido,
           "Si falta la grabación de una guía, la guía se desconecta y lo demás suena", tercero.conductor.aviso ?? "sin aviso")
    tercero.alternar()
    dejarPasar(Fundido.parada + 1.2)
    let mudo = MotorSonido(carpeta: nil, mudo: true)
    let solo = ModeloApp(conductor: Conductor(Preferencias(mezcla: [arroyo.id])), sonido: mudo)
    solo.alternar()
    dejarPasar(0.3)
    anotar(!solo.conductor.sonando && solo.conductor.aviso == "Falta la grabación \"arroyo\"." && !mudo.encendido,
           "Si era lo único conectado, la pausa no empieza", solo.conductor.aviso ?? "sin aviso")

    print("\n  (No se ensaya el cambio de salida de audio: para eso hay que desenchufar unos audífonos de verdad.)")
}

// MARK: La Onda

/// La Onda con el motor de verdad: lo que oye del mezclador y cómo sigue una pausa. Es la misma pieza que mueve
/// la ventanita y el ícono de la barra; aquí se le pide la figura sesenta veces por segundo, como al dibujarla.
@MainActor
func ensayarOnda(carpeta: URL) {
    print("\nLa Onda, con el motor de verdad")
    guard let marea = Catalogo.calma("marea"), let rosa = Catalogo.calma("rosa"), let mar = Catalogo.calma("mar") else {
        anotar(false, "El catálogo trae Marea, Rosa y Mar")
        return
    }
    let sonido = MotorSonido(carpeta: carpeta, mudo: true)
    let modelo = ModeloApp(conductor: Conductor(Preferencias(mezcla: [marea.id, rosa.id], minutos: 0)), sonido: sonido)
    let ente = EnteOnda(modelo: modelo)
    var palabras: [String] = []
    func mirar(_ ente: EnteOnda, _ segundos: Double) -> [SenalOnda] {
        var vistas: [SenalOnda] = []
        let fin = Date().addingTimeInterval(segundos)
        while Date() < fin {
            dejarPasar(1.0 / 60)
            vistas.append(ente.senal())
            if palabras.last != ente.palabra { palabras.append(ente.palabra) }
        }
        return vistas
    }
    func tope(_ vistas: [SenalOnda], _ que: (SenalOnda) -> Double) -> Double { vistas.map(que).max() ?? 0 }

    anotar(ente.senal() == .quieta && !ente.despierta && ente.palabra.isEmpty, "En silencio es la marca quieta y no dice nada")

    // Marea con Rosa, y la fila de Rosa en cero: está conectada, pero lo único que se oye es la guía.
    modelo.fijarVolumen(de: .ruido, 0)
    modelo.alternar()
    _ = sonido.medidas()
    let inhalando = mirar(ente, 4.4)
    let picoGuia = sonido.medidas().pico
    anotar(sonido.encendido && picoGuia > 0.005 && tope(inhalando, \.amplitud) > 0.8 && palabras.contains("Inhala"),
           "Con una guía, la onda se levanta mientras se inhala",
           String(format: "llega a %.2f, la guía suena con pico %@", tope(inhalando, \.amplitud), decibeles(picoGuia)))
    anotar(tope(inhalando, \.golpe) > 0.5 && inhalando.contains { !$0.notas.isEmpty },
           "El punto late con las notas de la guía", String(format: "el latido llega a %.2f", tope(inhalando, \.golpe)))
    anotar(tope(inhalando, \.nivel) < 0.02, "La guía no entra al oído de la onda: con lo que acompaña en cero, no mide nada",
           String(format: "nivel %.3f", tope(inhalando, \.nivel)))
    let exhalando = mirar(ente, 5.6)
    anotar((exhalando.last?.amplitud ?? 1) < 0.2 && palabras.contains("Exhala"), "Y se aquieta mientras se exhala",
           String(format: "baja a %.2f; dijo %@", exhalando.last?.amplitud ?? 1, palabras.filter { !$0.isEmpty }.joined(separator: ", ")))

    // Sube la fila de Rosa: el oído la mide como si sonara sola, aunque comparta la mezcla con la guía.
    modelo.fijarVolumen(de: .ruido, Mezcla.volumenPorDefecto)
    let conRosa = mirar(ente, 2).suffix(30)
    let nivelRosa = conRosa.map(\.nivel).reduce(0, +) / Double(max(1, conRosa.count))
    anotar(nivelRosa > 0.4 && nivelRosa < 0.75 && conRosa.allSatisfy { $0.bandas.count == OidoOnda.cuantasBandas },
           "Al subir lo que acompaña, el oído lo mide y riza el trazo", String(format: "Rosa, nivel %.2f", nivelRosa))
    anotar(sonido.atraso >= 0.01 && sonido.atraso <= 0.41, "La onda espera lo que el sonido tarda en salir por esta salida",
           String(format: "%.0f ms", sonido.atraso * 1000))

    modelo.alternar()
    let parando = mirar(ente, 2.4)
    anotar(parando.first?.viva == true && parando.last == .quieta && !ente.despierta && ente.palabra.isEmpty,
           "Al parar, la onda se aquieta y vuelve a ser la marca")
    dejarPasar(Fundido.parada)

    // Sin guía, la onda sigue el nivel de lo que suena.
    let sinGuia = ModeloApp(conductor: Conductor(Preferencias(mezcla: [mar.id], minutos: 0)), sonido: sonido)
    let otra = EnteOnda(modelo: sinGuia)
    sinGuia.alternar()
    let conMar = mirar(otra, Fundido.entrada + 3).suffix(60)
    anotar(conMar.allSatisfy { $0.viva && $0.notas.isEmpty && $0.golpe == 0 } && tope(Array(conMar), \.amplitud) > 0.25
           && otra.palabra == "Suena Mar",
           "Sin guía, la onda sigue al sonido y no late",
           String(format: "Mar, amplitud %.2f, dice \"%@\"", tope(Array(conMar), \.amplitud), otra.palabra))
    sinGuia.alternar()
    dejarPasar(Fundido.parada + 1.2)
    anotar(!sonido.encendido, "Con la onda mirando, el motor descansa igual cuando el sonido termina de salir")
}

/// La cuenta de pausas de la maceta: se guarda aparte de las preferencias y solo crece. Usa una caja de preferencias
/// de prueba, que se borra al terminar: no toca lo que guarda la app.
@MainActor
func ensayarCuenta(carpeta: URL) {
    print("\nLa cuenta de pausas de la maceta")
    let nombre = "local.soothe.ensayo-\(UUID().uuidString)"
    guard let caja = UserDefaults(suiteName: nombre) else {
        anotar(false, "Se puede abrir una caja de preferencias de prueba")
        return
    }
    defer { caja.removePersistentDomain(forName: nombre) }
    var adelanto: TimeInterval = 0
    let sonido = MotorSonido(carpeta: carpeta, mudo: true)
    let modelo = ModeloApp(conductor: Conductor(Preferencias(mezcla: ["arroyo"], minutos: 3), pausas: 4), sonido: sonido,
                           guardarEn: caja, ahora: { Date().addingTimeInterval(adelanto) })
    modelo.alternar()
    dejarPasar(1)
    anotar(modelo.conductor.sonando && caja.integer(forKey: Maceta.clave) == 4, "Con la pausa en curso, la cuenta guardada es la que traía",
           "guardadas: \(caja.integer(forKey: Maceta.clave))")
    adelanto += 3 * 60
    dejarPasar(0.7)
    anotar(!modelo.conductor.sonando && modelo.conductor.pausas == 5 && caja.integer(forKey: Maceta.clave) == 5,
           "Al llegar al cuenco la cuenta sube y queda guardada", "guardadas: \(caja.integer(forKey: Maceta.clave))")
    // Aquí no hay panel ni ventanita: nadie mostró esa hoja. Queda anotado, y la anotación sobrevive a cerrar la app.
    anotar(modelo.hojaPorVer && caja.bool(forKey: Maceta.clavePorVer), "La hoja de esa pausa queda anotada como sin ver, también en lo guardado")
    let reabierta = ModeloApp(conductor: Conductor(Preferencias.cargar(de: caja.data(forKey: Preferencias.clave)),
                                                   pausas: caja.integer(forKey: Maceta.clave)), guardarEn: caja)
    anotar(reabierta.hojaPorVer, "Al abrir la app de nuevo, esa hoja sigue esperando")
    reabierta.vioLaHoja()
    anotar(!reabierta.hojaPorVer && caja.object(forKey: Maceta.clavePorVer) == nil, "Una vez vista, la anotación se borra")
    let preferencias = caja.data(forKey: Preferencias.clave).map { String(decoding: $0, as: UTF8.self) } ?? ""
    anotar(!preferencias.isEmpty && !preferencias.contains("pausas") && Preferencias.cargar(de: caja.data(forKey: Preferencias.clave)) == modelo.conductor.preferencias,
           "Va en su propia clave: las preferencias se guardan como antes, sin la cuenta")
    // Si la caja ya tiene una cuenta mayor, guardar otra cosa no la baja.
    caja.set(40, forKey: Maceta.clave)
    modelo.fijarVolumen(0.4)
    anotar(caja.integer(forKey: Maceta.clave) == 40, "Una cuenta guardada mayor no se pisa: solo crece",
           "guardadas: \(caja.integer(forKey: Maceta.clave))")
    // Se corta el final de la pausa, como cuando el Mac se duerme, para dejar el motor apagado.
    NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.willSleepNotification, object: nil)
    dejarPasar(0.4)
    anotar(!sonido.encendido, "El motor queda apagado al terminar")
}

let argumentos = Array(CommandLine.arguments.dropFirst())
let carpeta = URL(fileURLWithPath: argumentos.first ?? "Recursos/Sonidos", isDirectory: true)
guard FileManager.default.fileExists(atPath: carpeta.path) else {
    FileHandle.standardError.write(Data("No encuentro la carpeta \(carpeta.path).\n".utf8))
    exit(64)
}
print("Ensayo del sonido con las grabaciones de \(carpeta.path). La salida va muda: no se oye nada.")
MainActor.assumeIsolated {
    ensayarMotor(carpeta: carpeta)
    ensayarPausa(carpeta: carpeta)
    ensayarOnda(carpeta: carpeta)
    ensayarCuenta(carpeta: carpeta)
}
print(fallas.isEmpty ? "\nEl sonido y las pausas funcionan en este Mac." : "\nFalló: " + fallas.joined(separator: "; "))
exit(fallas.isEmpty ? 0 : 1)
