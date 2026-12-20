import AppKit

/// Pregunta a GitHub por la última versión de Soothe (`urlUltimaVersion`) cuando toca (`tocaBuscarVersion`): diez segundos
/// después de abrir y, desde ahí, cada hora revisa si ya pasó un día desde la última respuesta. Sin cookies, sin caché y con
/// un tiempo máximo de 20 s. Si no hay internet no insiste: vuelve a intentar en la revisión siguiente. Lo que responde queda
/// en el modelo (`ModeloApp.versionPublicada`), y el panel lo muestra si es más nueva. No se guarda nada en el disco.
/// Igual que el de Seer.
@MainActor
final class BuscadorVersiones {
    private let modelo: ModeloApp
    private let preferencias: UserDefaults
    private var temporizador: Timer?
    private var preguntando = false
    private var ultimaRespuesta: Date?
    private lazy var sesion: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 20
        c.timeoutIntervalForResource = 20
        c.httpAdditionalHeaders = ["User-Agent": "\(Marca.nombre)/\(Marca.version)", "Accept": "application/vnd.github+json"]
        return URLSession(configuration: c)
    }()

    init(modelo: ModeloApp, preferencias: UserDefaults = .standard) {
        self.modelo = modelo
        self.preferencias = preferencias
    }

    /// Se puede apagar desde la Terminal: `defaults write local.soothe buscarVersiones -bool false`.
    private var encendido: Bool { preferencias.object(forKey: claveBuscarVersiones) as? Bool ?? true }

    func empezar() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in MainActor.assumeIsolated { self?.revisar() } }
        let t = Timer(timeInterval: 60 * 60, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.revisar() } }
        t.tolerance = 60
        RunLoop.main.add(t, forMode: .common)
        temporizador = t
    }

    func revisar() {
        let ahora = Date()
        guard !preguntando, tocaBuscarVersion(encendido: encendido, ultima: ultimaRespuesta, ahora: ahora) else {
            // Apagada después de haber avisado: el aviso se va.
            if !encendido { modelo.versionPublicada = nil }
            return
        }
        preguntando = true
        sesion.dataTask(with: urlUltimaVersion) { [weak self] datos, respuesta, _ in
            let ok = (respuesta as? HTTPURLResponse)?.statusCode == 200
            let version = ok ? datos.flatMap(leerUltimaVersion) : nil
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.preguntando = false
                    guard ok else { return }
                    self.ultimaRespuesta = Date()
                    if let version { self.modelo.versionPublicada = version }
                }
            }
        }.resume()
    }
}
