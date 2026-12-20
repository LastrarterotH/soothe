import AppKit

@main
enum Principal {
    static func main() {
        let a = Array(CommandLine.arguments.dropFirst())
        // Muestras dibujadas: antes que todo, sin barra ni sonido.
        if a.first == "--dibujar" { dibujar(Array(a.dropFirst())); return }
        // Ensayo de los gestos del tablero: sin mouse, sin sonido y sin guardar nada.
        if a.first == "--gestos" { gestos(Array(a.dropFirst())); return }
        // Ensayo de toque: el panel de verdad, a la vista, y el sistema dice si cada punto recibe los clics.
        if a.first == "--toque" { toque(Array(a.dropFirst())); return }
        // Cuánto procesador gasta la Onda: el ícono y la ventanita de verdad, con una pausa muda.
        if a.first == "--costo" { costo(Array(a.dropFirst())); return }
        barra()
    }

    // MARK: Barra de menús

    static var modeloVivo: ModeloApp?
    static var panelVivo: VentanaPanel?
    static var iconoVivo: IconoBarra?
    static var ondaViva: VentanaOnda?
    static var cienciaViva: VentanaCiencia?
    static var repisaViva: VentanaRepisa?
    static var bienvenidaViva: VentanaBienvenida?
    static var delegadoVivo: DelegadoApp?
    static var buscadorVersionesVivo: BuscadorVersiones?

    /// La app vive en la barra de menús, con su panel. Al abrir no suena nada: el sonido empieza solo cuando se pide.
    static func barra() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        MainActor.assumeIsolated {
            // Una sola a la vez: si ya hay otra Soothe abierta, esta se va.
            let yo = NSRunningApplication.current
            if NSRunningApplication.runningApplications(withBundleIdentifier: Marca.bundleID).contains(where: { $0 != yo }) { exit(0) }

            let guardadas = Preferencias.cargar(de: UserDefaults.standard.data(forKey: Preferencias.clave))
            let pausas = UserDefaults.standard.integer(forKey: Maceta.clave)
            let modelo = ModeloApp(conductor: Conductor(guardadas, pausas: pausas), sonido: MotorSonido(), guardarEn: .standard)
            let panel = VentanaPanel(modelo: modelo)
            let ciencia = VentanaCiencia()
            let repisa = VentanaRepisa(modelo: modelo)
            // La Onda: lo que suena, a la vista. Vive en el ícono de la barra y en su ventanita.
            let ente = EnteOnda(modelo: modelo)
            // Un clic en el ícono abre el panel si estaba cerrado y lo cierra si estaba abierto.
            let icono = IconoBarra(modelo: modelo, ente: ente) { marco in panel.alternar(bajo: marco) }
            let onda = VentanaOnda(modelo: modelo, ente: ente) { icono.marco }
            // El panel está en nivel .statusBar: se cierra del todo antes de abrir la ventana, o quedaría encima.
            modelo.acciones = AccionesPanel(
                abrirCiencia: { calma in panel.cerrar(por: "se abre La ciencia") { ciencia.mostrar(calma) } },
                abrirRepisa: { panel.cerrar(por: "se abre La repisa") { repisa.mostrar() } },
                salir: { NSApp.terminate(nil) })
            let delegado = DelegadoApp(modelo: modelo) {
                // Abrir Soothe de nuevo desde el Finder o el Dock muestra el panel: así se ve dónde vive.
                if ciencia.estaVisible { ciencia.mostrar(nil); return }
                if !modelo.panelAbierto, let marco = icono.marco { panel.mostrar(bajo: marco, por: "se volvió a abrir la app") }
            }
            modeloVivo = modelo
            panelVivo = panel
            iconoVivo = icono
            ondaViva = onda
            cienciaViva = ciencia
            repisaViva = repisa
            delegadoVivo = delegado
            app.delegate = delegado

            // Una vez al día pregunta a GitHub si hay una versión nueva: lo único que Soothe hace por internet.
            let buscador = BuscadorVersiones(modelo: modelo)
            buscador.empezar()
            buscadorVersionesVivo = buscador

            let bienvenida = VentanaBienvenida()
            bienvenidaViva = bienvenida
            bienvenida.mostrar()
        }
        app.run()
    }

    // MARK: Muestras

    /// `--dibujar <carpeta>`: escribe en PNG el panel en cada estado, la ventana de la ciencia, la bienvenida y los íconos.
    static func dibujar(_ a: [String]) {
        guard let destino = a.first else {
            FileHandle.standardError.write(Data("Uso: Soothe --dibujar <carpeta>\n".utf8))
            exit(64)
        }
        NSApplication.shared.setActivationPolicy(.prohibited)
        MainActor.assumeIsolated {
            do {
                let escritos = try Muestras.dibujar(en: URL(fileURLWithPath: destino, isDirectory: true))
                for u in escritos { print("Dibujé \(u.path)") }
            } catch {
                FileHandle.standardError.write(Data("No pude dibujar: \(error)\n".utf8))
                exit(1)
            }
        }
        exit(0)
    }
}

extension Principal {
    /// `--gestos`: la app se manda a sí misma clics y cables sobre su panel y comprueba qué quedó conectado.
    static func gestos(_ a: [String] = []) {
        NSApplication.shared.setActivationPolicy(.accessory)
        // Con una carpeta, deja ahí fotos de la ventana de la repisa, tomadas sin mostrarla.
        let fotos = a.first.map { URL(fileURLWithPath: $0, isDirectory: true) }
        if let fotos { try? FileManager.default.createDirectory(at: fotos, withIntermediateDirectories: true) }
        let bien = MainActor.assumeIsolated { EnsayoGestos.correr(fotos: fotos) }
        exit(bien ? 0 : 1)
    }

    /// `--toque [carpeta]`: abre el panel a la vista y comprueba que un clic en cualquier punto le llegue.
    static func toque(_ a: [String]) {
        NSApplication.shared.setActivationPolicy(.accessory)
        let bien = MainActor.assumeIsolated { EnsayoToque.correr(a) }
        exit(bien ? 0 : 1)
    }

    /// `--costo [segundos]`: pone el ícono y la ventanita de verdad, con una pausa muda, y mide el procesador.
    static func costo(_ a: [String]) {
        NSApplication.shared.setActivationPolicy(.accessory)
        let bien = MainActor.assumeIsolated { EnsayoCosto.correr(a) }
        exit(bien ? 0 : 1)
    }
}

/// Lo que la app responde al sistema.
final class DelegadoApp: NSObject, NSApplicationDelegate {
    private let modelo: ModeloApp
    private let alReabrir: () -> Void

    init(modelo: ModeloApp, alReabrir: @escaping () -> Void) {
        self.modelo = modelo
        self.alReabrir = alReabrir
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MainActor.assumeIsolated { alReabrir() }
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// Si algo suena, la app espera a que termine de salir: cerrar no corta con un chasquido.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let esperar = MainActor.assumeIsolated { modelo.despedir() }
        guard esperar else { return .terminateNow }
        DispatchQueue.main.asyncAfter(deadline: .now() + Fundido.salida + 0.1) {
            MainActor.assumeIsolated { sender.reply(toApplicationShouldTerminate: true) }
        }
        return .terminateLater
    }
}
