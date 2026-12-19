import Foundation

/// Lo que el conductor le pide al sonido después de un cambio.
enum Orden: Equatable {
    /// Ganancia general, lineal (0 a 1).
    case volumen(Double)
    /// Dejar el cuenco en memoria para el toque del final.
    case prepararCampana
    /// Hacer sonar la calma con ese id en la pista de su fila, a ese nivel (0 a 1). Reemplaza lo que sonaba ahí.
    case sonar(String, nivel: Double, fundido: Double)
    /// Cambiar el nivel de lo que suena en una fila. `en` es cuánto tarda en llegar, en segundos.
    case nivel(Familia, Double, en: Double)
    /// Callar una fila.
    case quitar(Familia, fundido: Double)
    /// Callar todo.
    case callar(fundido: Double)
    /// El toque de cuenco que cierra una pausa.
    case campana
    /// Cortar todo ya, también el cuenco del final.
    case apagar
}

/// Cómo se reparte el nivel entre los sonidos conectados.
enum Mezcla {
    /// Cuánto pesa cada fila cuando suena con otras: el ruido y los tonos van un poco más atrás.
    static func peso(_ f: Familia) -> Double {
        switch f {
        case .respirar, .agua, .bosque: return 1
        case .ruido: return 0.7
        case .tonos: return 0.5
        }
    }

    /// Dónde parte el deslizador de volumen de cada fila (va de 0 a 1): ahí la fila suena como viene.
    static let volumenPorDefecto = 0.7
    /// Lo que tarda el sonido en seguir al deslizador de una fila, y en reacomodarse cuando entra o sale otro sonido.
    static let tiempoPerilla = 0.08
    static let tiempoReparto = 0.35

    /// La ganancia de una fila según su deslizador. En la marca queda como viene; hacia arriba llega al doble
    /// (unos 6 decibeles más) y hacia abajo se apaga parejo hasta el silencio.
    static func gananciaFila(_ deslizador: Double) -> Double {
        guard deslizador.isFinite else { return 1 }
        let s = max(0, min(1, deslizador)) / volumenPorDefecto
        return s * s
    }

    /// El reparto: el nivel de cada fila para que el conjunto suene tan fuerte como un sonido solo. Como los
    /// sonidos no se parecen entre sí, sus potencias se suman: los niveles se reparten para que esa suma dé 1.
    static func reparto(_ filas: [Familia]) -> [Familia: Double] {
        guard filas.count > 1 else { return Dictionary(uniqueKeysWithValues: filas.map { ($0, 1.0) }) }
        let raiz = filas.reduce(0.0) { $0 + peso($1) * peso($1) }.squareRoot()
        return Dictionary(uniqueKeysWithValues: filas.map { ($0, peso($0) / raiz) })
    }

    /// El nivel al que suena cada fila: su parte del reparto por lo que diga su deslizador (`volumenes`, de 0 a 1;
    /// la fila que no aparece va en la marca). Subir o bajar una fila no mueve a las demás.
    static func niveles(_ filas: [Familia], volumenes: [Familia: Double] = [:]) -> [Familia: Double] {
        reparto(filas).reduce(into: [:]) { $0[$1.key] = $1.value * gananciaFila(volumenes[$1.key] ?? volumenPorDefecto) }
    }

    /// Lo que se sabe de una mezcla por los estudios, si alguno usó esa combinación.
    static func estudiada(_ calmas: [Calma]) -> String? {
        let ids = Set(calmas.map(\.id))
        // Alvarsson y cols. (2010): una fuente de agua con cantos de aves.
        if ids.isSuperset(of: ["arroyo", "aves"]) { return "Arroyo con aves: parecido a lo que sonó en un estudio." }
        // McConnell y cols. (2014): pulsos theta sobre ruido rosa.
        if ids.isSuperset(of: ["theta", "rosa"]) { return "Theta sobre ruido rosa: parecido a lo que sonó en un estudio." }
        return nil
    }

    /// Lo que dice el panel mientras se tira un cable desde `origen` y su punta está sobre `destino` (o sobre nada).
    static func cable(de origen: Calma, a destino: Calma?) -> String {
        guard let destino, destino.id != origen.id else { return "Lleva el cable a un sonido de otra fila." }
        if destino.familia == origen.familia {
            return "\(origen.nombre) y \(destino.nombre) van en la misma fila: suena uno."
        }
        return "Suelta para conectar \(origen.nombre) con \(destino.nombre)."
    }

    /// Lo que dice el panel sobre el deslizador de volumen de una fila. La "marca" es la raya de su punto de partida.
    static func volumen(_ fila: Familia, _ deslizador: Double) -> String {
        if deslizador <= 0 { return "\(fila.titulo) está en silencio. Sube su volumen para oírlo." }
        if deslizador == volumenPorDefecto { return "Volumen de \(fila.titulo), en su marca." }
        return "Volumen de \(fila.titulo), \(deslizador > volumenPorDefecto ? "sobre" : "bajo") su marca."
    }

    /// "Marea", "Marea y Arroyo", "Marea, Arroyo y Aves".
    static func lista(_ nombres: [String]) -> String {
        guard let ultimo = nombres.last else { return "" }
        if nombres.count == 1 { return ultimo }
        return nombres.dropLast().joined(separator: ", ") + " y " + ultimo
    }
}

/// Lo que la app recuerda entre una apertura y otra.
struct Preferencias: Codable, Equatable {
    /// Los sonidos conectados, por id.
    var mezcla: [String] = [Catalogo.porDefecto]
    var minutos: Int = Pausa.porDefecto
    var volumen: Double = Volumen.porDefecto
    /// El volumen propio de cada fila que se movió de la marca (por el nombre interno de la fila, de 0 a 1).
    var filas: [String: Double] = [:]
    /// La ventanita de la Onda aparece mientras suena una pausa.
    var onda = true

    static let clave = "preferencias"

    init(mezcla: [String] = [Catalogo.porDefecto], minutos: Int = Pausa.porDefecto, volumen: Double = Volumen.porDefecto,
         filas: [String: Double] = [:], onda: Bool = true) {
        self.mezcla = mezcla
        self.minutos = minutos
        self.volumen = volumen
        self.filas = filas
        self.onda = onda
    }

    private enum Claves: String, CodingKey {
        case mezcla, minutos, volumen, filas, onda
        // Lo que guardaba la versión 1: una familia a la vista y una calma elegida por familia.
        case familia, elegidas
    }

    /// Lee lo que haya: lo que falte queda en su valor por defecto, y lo guardado por la versión 1 se traduce.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Claves.self)
        minutos = (try? c.decodeIfPresent(Int.self, forKey: .minutos)) ?? Pausa.porDefecto
        volumen = (try? c.decodeIfPresent(Double.self, forKey: .volumen)) ?? Volumen.porDefecto
        filas = (try? c.decodeIfPresent([String: Double].self, forKey: .filas)) ?? [:]
        onda = (try? c.decodeIfPresent(Bool.self, forKey: .onda)) ?? true
        if let m = try? c.decodeIfPresent([String].self, forKey: .mezcla) {
            mezcla = m
        } else if let f = try? c.decodeIfPresent(String.self, forKey: .familia),
                  let elegidas = try? c.decodeIfPresent([String: String].self, forKey: .elegidas),
                  let id = elegidas[f] {
            mezcla = [Catalogo.renombradas[id] ?? id]
        } else {
            mezcla = [Catalogo.porDefecto]
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Claves.self)
        try c.encode(mezcla, forKey: .mezcla)
        try c.encode(minutos, forKey: .minutos)
        try c.encode(volumen, forKey: .volumen)
        if !filas.isEmpty { try c.encode(filas, forKey: .filas) }
        if !onda { try c.encode(onda, forKey: .onda) }
    }

    static func cargar(de datos: Data?) -> Preferencias {
        guard let datos, let p = try? JSONDecoder().decode(Preferencias.self, from: datos) else { return Preferencias() }
        return p
    }

    var datos: Data { (try? JSONEncoder().encode(self)) ?? Data() }
}

/// El estado de la app y sus reglas, sin sonido ni pantalla: cada cambio devuelve las órdenes para el sonido.
/// - El tablero tiene una fila por familia. De cada fila se conecta a lo más un sonido; los conectados suenan juntos.
/// - "Empezar" hace sonar lo conectado. Con una pausa en curso, conectar o desconectar cambia el sonido al momento.
/// - Desconectar el último sonido en plena pausa la termina, sin campana.
/// - Cambiar los minutos con una pausa en curso reinicia la cuenta.
/// - Cada pausa que llega a su cuenco suma una a la cuenta de pausas, y con ella una hoja a la maceta (`Maceta`).
///   Cortarla antes no suma. Una pausa sin fin suma si la persona la para después de `Maceta.minimoSinFin`.
struct Conductor: Equatable {
    /// Lo conectado: el id del sonido de cada fila que tiene uno.
    private(set) var mezcla: [Familia: String]
    private(set) var minutos: Int
    /// Posición del deslizador de volumen (0 a 1).
    private(set) var volumen: Double
    /// La posición del deslizador de cada fila que se movió de la marca (0 a 1).
    private(set) var volumenes: [Familia: Double]
    /// La ventanita de la Onda aparece mientras suena una pausa.
    private(set) var onda: Bool
    private(set) var sesion: Sesion?
    /// Por qué se detuvo el sonido la última vez, si no lo pidió la persona.
    private(set) var aviso: String?
    /// Las pausas terminadas desde siempre. Solo crece.
    private(set) var pausas: Int

    init(_ p: Preferencias = Preferencias(), pausas: Int = 0) {
        self.pausas = max(0, pausas)
        var m: [Familia: String] = [:]
        for id in p.mezcla {
            // Un sonido que ya no existe se salta; de dos de la misma fila queda el primero.
            guard let c = Catalogo.calma(id), m[c.familia] == nil else { continue }
            m[c.familia] = c.id
        }
        mezcla = m
        minutos = Pausa.valida(p.minutos)
        volumen = p.volumen.isFinite ? max(0, min(1, p.volumen)) : Volumen.porDefecto
        var v: [Familia: Double] = [:]
        for (nombre, valor) in p.filas {
            guard let f = Familia(rawValue: nombre), valor.isFinite else { continue }
            let limpio = max(0, min(1, valor))
            if limpio != Mezcla.volumenPorDefecto { v[f] = limpio }
        }
        volumenes = v
        onda = p.onda
    }

    var preferencias: Preferencias {
        Preferencias(mezcla: conectadas.map(\.id), minutos: minutos, volumen: volumen,
                     filas: Dictionary(uniqueKeysWithValues: volumenes.map { ($0.key.rawValue, $0.value) }), onda: onda)
    }

    // MARK: Lecturas

    var sonando: Bool { sesion != nil }

    /// Los sonidos conectados, en el orden de las filas.
    var conectadas: [Calma] { Familia.allCases.compactMap { conectada(en: $0) } }

    /// El sonido conectado de una fila.
    func conectada(en f: Familia) -> Calma? { mezcla[f].flatMap(Catalogo.calma) }

    func conectada(_ id: String) -> Bool { mezcla.values.contains(id) }

    /// Hay algo conectado: "Empezar" tiene qué hacer sonar.
    var puedeEmpezar: Bool { !mezcla.isEmpty }

    /// El nivel al que suena cada fila conectada: su parte del reparto por su propio volumen.
    var niveles: [Familia: Double] { Mezcla.niveles(conectadas.map(\.familia), volumenes: volumenes) }

    /// La posición del deslizador de volumen de una fila (0 a 1).
    func volumen(de f: Familia) -> Double { volumenes[f] ?? Mezcla.volumenPorDefecto }

    /// Los nombres de lo conectado: "Marea y Arroyo".
    var nombres: String { Mezcla.lista(conectadas.map(\.nombre)) }

    /// Alguno de los conectados solo funciona con audífonos.
    var pideAudifonos: Bool { conectadas.contains(where: \.pideAudifonos) }

    /// Lo que dice la cabecera del panel.
    func estado(en fecha: Date) -> String {
        guard sonando else { return "En silencio" }
        if let r = respiracion(en: fecha) { return r.rotulo }
        let c = conectadas
        switch c.count {
        case 0: return "En silencio"
        case 1: return "Suena \(c[0].nombre)"
        case 2: return "Suenan \(nombres)"
        default: return "Suenan \(c.count) sonidos"
        }
    }

    /// Lo mismo, para cuando el lugar no alcanza: dos sonidos se cuentan en vez de nombrarse.
    func estadoBreve(en fecha: Date) -> String {
        guard sonando, respiracion(en: fecha) == nil, conectadas.count == 2 else { return estado(en: fecha) }
        return "Suenan 2 sonidos"
    }

    /// Lo que dice la franja bajo el tablero cuando no se está mirando ningún sonido.
    var lectura: String {
        let c = conectadas
        switch c.count {
        case 0: return "Toca un sonido para conectarlo."
        case 1: return "Uno por fila. Arrastra un cable hasta otro y suenan juntos."
        default: return Mezcla.estudiada(c) ?? "Los conectados suenan juntos. Cada fila tiene su volumen."
        }
    }

    /// El ritmo de la guía de respiración conectada, si hay una.
    var guia: PatronRespiracion? {
        if case .respiracion(let guia)? = conectada(en: .respirar)?.fuente { return guia.patron }
        return nil
    }

    /// Lo que suena marca un ritmo para respirar.
    var respira: Bool { sonando && guia != nil }

    /// La guía de respiración conectada, con sus notas.
    var guiaConectada: Guia? {
        if case .respiracion(let guia)? = conectada(en: .respirar)?.fuente { return guia }
        return nil
    }

    /// Las filas conectadas que acompañan a la guía: todo lo que no es la fila de respirar.
    var acompanan: [Familia] { conectadas.map(\.familia).filter { $0 != .respirar } }

    /// El botón del pie del panel que muestra u oculta la ventanita de la Onda.
    var rotuloOnda: String { onda ? "Ocultar la onda" : "Mostrar la onda" }

    /// Cómo va la respiración que guía el sonido; nil si no suena ninguna guía.
    func respiracion(en fecha: Date) -> PatronRespiracion.Estado? {
        guard let s = sesion, let patron = guia else { return nil }
        return patron.estado(en: max(0, fecha.timeIntervalSince(s.inicioGuia)))
    }

    /// El tiempo de la fila principal: lo que falta (o lo que lleva, sin fin); en silencio, lo que va a durar.
    func reloj(en fecha: Date) -> String {
        if let s = sesion { return s.reloj(en: fecha) }
        return minutos == 0 ? Pausa.rotulo(0) : Reloj.cuentaAtras(Double(minutos * 60))
    }

    // MARK: Cambios

    /// Tocar un sonido: lo conecta, o lo desconecta si ya lo estaba. Al conectarlo sale el otro de su fila.
    mutating func tocar(_ id: String, en fecha: Date) -> [Orden] {
        guard let c = Catalogo.calma(id) else { return [] }
        if mezcla[c.familia] != id { return conectar([id], en: fecha) }
        aviso = nil
        let antes = mezcla
        mezcla[c.familia] = nil
        return pasar(de: antes, en: fecha, fundido: Fundido.cambio)
    }

    /// Conectar uno o varios sonidos de una vez (un cable tirado de uno a otro). Los que ya estaban quedan igual;
    /// de dos de la misma fila queda el último.
    mutating func conectar(_ ids: [String], en fecha: Date) -> [Orden] {
        let calmas = ids.compactMap(Catalogo.calma)
        guard !calmas.isEmpty else { return [] }
        aviso = nil
        let antes = mezcla
        for c in calmas { mezcla[c.familia] = c.id }
        return pasar(de: antes, en: fecha, fundido: Fundido.cambio)
    }

    /// Empezar o parar. Sin nada conectado no empieza.
    mutating func alternar(en fecha: Date) -> [Orden] {
        aviso = nil
        if let s = sesion {
            sesion = nil
            if s.cuentaAlParar(en: fecha) { pausas += 1 }
            return [.callar(fundido: Fundido.parada)]
        }
        guard puedeEmpezar else { return [] }
        sesion = Sesion(inicio: fecha, fin: fin(desde: fecha), inicioGuia: fecha)
        let n = niveles
        return [.volumen(Volumen.ganancia(volumen)), .prepararCampana]
            + conectadas.map { .sonar($0.id, nivel: n[$0.familia] ?? 1, fundido: Fundido.entrada) }
    }

    mutating func fijarMinutos(_ m: Int, en fecha: Date) {
        minutos = Pausa.valida(m)
        guard var s = sesion else { return }
        s.inicio = fecha
        s.fin = fin(desde: fecha)
        sesion = s
    }

    mutating func fijarVolumen(_ v: Double) -> [Orden] {
        volumen = v.isFinite ? max(0, min(1, v)) : volumen
        return [.volumen(Volumen.ganancia(volumen))]
    }

    /// El volumen propio de una fila. Con una pausa en curso, lo que suena en esa fila lo sigue al momento;
    /// las demás filas no se mueven.
    mutating func fijarVolumen(de f: Familia, _ v: Double) -> [Orden] {
        guard v.isFinite else { return [] }
        let limpio = max(0, min(1, v))
        guard limpio != volumen(de: f) else { return [] }
        volumenes[f] = limpio == Mezcla.volumenPorDefecto ? nil : limpio
        guard sesion != nil, mezcla[f] != nil, let nivel = niveles[f] else { return [] }
        return [.nivel(f, nivel, en: Mezcla.tiempoPerilla)]
    }

    /// Mostrar u ocultar la ventanita de la Onda. No toca el sonido.
    mutating func fijarOnda(_ si: Bool) { onda = si }

    /// El sonido avisa que una calma ya está sonando: si es la guía de respiración, su ritmo se cuenta desde
    /// su primera nota, que llega un momento después (`VozGuia.espera`).
    mutating func empezo(_ id: String, en fecha: Date) {
        guard var s = sesion, mezcla[.respirar] == id else { return }
        s.inicioGuia = fecha.addingTimeInterval(VozGuia.espera)
        sesion = s
    }

    /// El sonido avisa que no pudo con una calma: se desconecta y lo demás sigue sonando.
    mutating func fallo(_ id: String, _ mensaje: String) -> [Orden] {
        guard sesion != nil, let c = Catalogo.calma(id), mezcla[c.familia] == id else { return [] }
        let antes = mezcla
        mezcla[c.familia] = nil
        aviso = mensaje
        return pasar(de: antes, en: nil, fundido: Fundido.corte)
    }

    /// Pasa el tiempo: si la pausa terminó, suena el cuenco y el sonido se va de a poco.
    mutating func tic(en fecha: Date) -> [Orden] {
        guard let s = sesion, s.termino(en: fecha) else { return [] }
        sesion = nil
        pausas += 1
        return [.campana, .callar(fundido: Fundido.final)]
    }

    /// Algo de afuera corta el sonido (el Mac se duerme, cambia la salida de audio): la pausa termina sin campana.
    /// La orden de apagar va siempre: aunque la pausa ya haya terminado, pueden seguir sonando su final y el cuenco.
    /// El aviso solo queda si había una pausa que se cortó.
    mutating func interrumpir(_ mensaje: String? = nil) -> [Orden] {
        if sesion != nil {
            sesion = nil
            aviso = mensaje
        }
        return [.apagar]
    }

    /// Lleva el sonido de la mezcla de `antes` a la de ahora, si hay una pausa en curso. `fecha` es desde cuándo
    /// se cuenta el ritmo de una guía de respiración que entra.
    private mutating func pasar(de antes: [Familia: String], en fecha: Date?, fundido: Double) -> [Orden] {
        guard var s = sesion else { return [] }
        // Sin nada conectado no queda qué sonar: la pausa termina.
        if mezcla.isEmpty {
            sesion = nil
            // Lo pidió la persona (hay fecha) y no un sonido que falló: vale lo mismo que tocar Parar.
            if let fecha, s.cuentaAlParar(en: fecha) { pausas += 1 }
            return [.callar(fundido: fundido == Fundido.cambio ? Fundido.parada : fundido)]
        }
        let nivelAntes = Mezcla.niveles(Familia.allCases.filter { antes[$0] != nil }, volumenes: volumenes)
        let nivelAhora = niveles
        var ordenes: [Orden] = []
        for f in Familia.allCases {
            let nivel = nivelAhora[f] ?? 1
            switch (antes[f], mezcla[f]) {
            case (nil, nil):
                break
            case (.some, nil):
                ordenes.append(.quitar(f, fundido: fundido))
            case (let a, .some(let id)) where a != id:
                ordenes.append(.sonar(id, nivel: nivel, fundido: fundido))
                if f == .respirar, let fecha { s.inicioGuia = fecha }
            default:
                if nivelAntes[f] != nivel { ordenes.append(.nivel(f, nivel, en: Mezcla.tiempoReparto)) }
            }
        }
        sesion = s
        return ordenes
    }

    private func fin(desde fecha: Date) -> Date? {
        minutos > 0 ? fecha.addingTimeInterval(Double(minutos * 60)) : nil
    }
}

/// Dónde va el panel: bajo el ícono, alineado a su borde derecho y sin salirse de la pantalla.
/// Todo en coordenadas de pantalla de macOS (origen abajo a la izquierda).
func ubicarPanel(icono: CGRect, visible: CGRect, tamano: CGSize) -> CGRect {
    let margen: CGFloat = 8, separacion: CGFloat = 5
    let arriba = icono.minY - separacion
    let alto = max(0, min(tamano.height, arriba - (visible.minY + margen)))
    let x = max(visible.minX + margen, min(icono.maxX - tamano.width, visible.maxX - margen - tamano.width))
    return CGRect(x: x, y: arriba - alto, width: tamano.width, height: alto)
}

/// El ícono de la barra abre y cierra el panel. En macOS reciente el ícono lo dibuja otro proceso, así que un clic
/// sobre él le llega a la app dos veces: como clic fuera del panel (que lo cerraría) y como clic en el ícono
/// (que lo volvería a abrir). Con estas reglas ese clic es una sola cosa: abre si estaba cerrado y cierra si estaba abierto.
enum PuertaPanel {
    enum Paso: Equatable { case abrir, cerrar, nada }

    /// Lo más que se demoran en llegar las dos copias de un mismo clic, con holgura.
    static let rebote: TimeInterval = 0.4

    /// Un clic que le llegó a otra ventana cierra el panel. No lo cierra si cayó sobre el ícono (de ese se encarga
    /// el ícono), ni si cayó dentro del panel (no es un clic afuera, aunque el sistema se lo haya entregado a otra
    /// ventana), ni si el panel se abrió recién: ahí es la otra copia del clic que lo abrió. `haceApertura` son los
    /// segundos desde que se abrió; el punto, el ícono y el panel van en coordenadas de pantalla.
    static func cierraClicAfuera(en punto: CGPoint, icono: CGRect, panel: CGRect, haceApertura: TimeInterval) -> Bool {
        if icono.insetBy(dx: -4, dy: -4).contains(punto) { return false }
        if panel.contains(punto) { return false }
        return haceApertura < 0 || haceApertura >= rebote
    }

    /// Qué hace un clic en el ícono. `haceCierre` son los segundos desde que un clic afuera cerró el panel:
    /// si fue recién, es este mismo clic, que ya lo cerró, y no hay que abrirlo de nuevo.
    static func clicEnIcono(abierto: Bool, haceCierre: TimeInterval?) -> Paso {
        if abierto { return .cerrar }
        if let h = haceCierre, h >= 0, h < rebote { return .nada }
        return .abrir
    }
}
