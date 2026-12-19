import AppKit

/// `Soothe --costo [segundos]`: mide cuánto procesador gasta la Onda.
///
/// Pone el ícono de verdad en la barra de menús y la ventanita de verdad en la pantalla, con una pausa muda, y mide
/// por tramos: en silencio, con la pausa y el ícono quieto (como era antes de la Onda), con el ícono en movimiento,
/// y con el ícono y la ventanita. De cada tramo dice cuánto gastó Soothe y cuánto los procesos del sistema que
/// dibujan la pantalla y la barra, que es donde cae buena parte del costo de mover un ícono.
///
/// Lo de Soothe es exacto (lo cuenta el sistema para este proceso). Lo de los otros procesos incluye todo lo demás
/// que esté pasando en la pantalla: conviene no tocar el equipo mientras corre y mirar la diferencia entre tramos.
/// Se ven un segundo ícono de Soothe en la barra (si la app está abierta) y la ventanita; no se oye nada y no se
/// guarda nada. Por defecto cada tramo dura 8 segundos.
///   --imagenes n      cuántas imágenes por segundo manda el ícono a la barra, para comparar
@MainActor
enum EnsayoCosto {
    /// Los procesos del sistema que dibujan la pantalla y la barra de menús.
    private static let delSistema = ["WindowServer", "ControlCenter", "SystemUIServer"]

    private struct Tramo {
        var nombre: String
        /// Porcentaje de un núcleo.
        var soothe: Double
        var sistema: [String: Double]
        var imagenes: Int
        var segundos: Double
    }

    static func correr(_ a: [String]) -> Bool {
        setvbuf(stdout, nil, _IOLBF, 0)
        var argumentos = a
        if let i = argumentos.firstIndex(of: "--imagenes"), i + 1 < argumentos.count {
            if let n = Double(argumentos[i + 1]), n >= 1, n <= 60 { IconoBarra.imagenesPorSegundo = n }
            argumentos.removeSubrange(i...(i + 1))
        }
        let segundos = argumentos.first.flatMap { Double($0) }.map { max(3, min(60, $0)) } ?? 8
        func pasar(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }

        print("Costo de la Onda: cuánto procesador gasta el ícono en movimiento y la ventanita.")
        print("Se ven el ícono y la ventanita unos \(Int(segundos * 4 + 8)) segundos. No se oye nada y no se guarda nada.\n")

        let sonido = MotorSonido(mudo: true)
        let modelo = ModeloApp(conductor: Conductor(Preferencias(mezcla: ["marea", "mar"], minutos: 0)), sonido: sonido)
        let ente = EnteOnda(modelo: modelo)
        let icono = IconoBarra(modelo: modelo) { _ in }
        pasar(1)

        var tramos: [Tramo] = []
        func medir(_ nombre: String) {
            let antes = gastado(), imagenes = icono.imagenesPuestas, desde = Date()
            let sistema = gastoDelSistema(durante: segundos, pasar: pasar)
            let pasaron = Date().timeIntervalSince(desde)
            let tramo = Tramo(nombre: nombre, soothe: 100 * (gastado() - antes) / pasaron, sistema: sistema,
                              imagenes: icono.imagenesPuestas - imagenes, segundos: pasaron)
            tramos.append(tramo)
            var linea = "  " + nombre.padding(toLength: 44, withPad: " ", startingAt: 0) + String(format: "Soothe %5.1f %%", tramo.soothe)
            for proceso in Self.delSistema {
                if let gasto = sistema[proceso] { linea += String(format: "   %@ %5.1f %%", proceso, gasto) }
            }
            if tramo.imagenes > 0 { linea += String(format: "   %.1f imágenes por segundo en la barra", Double(tramo.imagenes) / pasaron) }
            print(linea)
        }

        /// Un marco de pantalla como lo pide `screencapture -R`: desde la esquina de arriba de la pantalla principal.
        func paraCaptura(_ marco: CGRect, margen: CGFloat) -> String {
            let alto = NSScreen.screens.first?.frame.height ?? 0
            let m = marco.insetBy(dx: -margen, dy: -margen)
            return String(format: "%.0f,%.0f,%.0f,%.0f", m.minX, alto - m.maxY, m.width, m.height)
        }
        if let marco = icono.marco { print("  El ícono está en \(paraCaptura(marco, margen: 12)) (para screencapture -R)") }

        medir("En silencio")
        modelo.alternar()
        pasar(Fundido.entrada + 0.5)
        medir("Pausa en curso, ícono quieto")
        icono.usar(ente)
        pasar(0.5)
        medir("Pausa en curso, ícono en movimiento")
        let onda = VentanaOnda(modelo: modelo, ente: ente, modo: .deEnsayo) { icono.marco }
        pasar(0.8)
        let aLaVista = onda.aLaVista
        if aLaVista { print("  La ventanita está en \(paraCaptura(onda.frame, margen: 40)) (para screencapture -R)") }
        medir("Pausa en curso, ícono y ventanita")
        onda.cerrar()
        modelo.alternar()
        pasar(Fundido.parada + 0.5)

        guard tramos.count == 4 else { return false }
        func dibujando(_ t: Tramo) -> Double { t.sistema.values.reduce(0, +) }
        let base = tramos[1], conIcono = tramos[2], conTodo = tramos[3]
        print("")
        print(String(format: "El ícono en movimiento le suma a Soothe %.1f %% de un núcleo, y %.1f %% a lo que dibuja la pantalla.",
                     conIcono.soothe - base.soothe, dibujando(conIcono) - dibujando(base)))
        print(String(format: "La ventanita le suma a Soothe %.1f %%, y %.1f %% a lo que dibuja la pantalla.",
                     conTodo.soothe - conIcono.soothe, dibujando(conTodo) - dibujando(conIcono)))
        print(String(format: "Con todo a la vista, una pausa gasta en Soothe %.1f %% de un núcleo (sin la Onda, %.1f %%).",
                     conTodo.soothe, base.soothe))
        if !aLaVista { print("La ventanita no llegó a la pantalla: el último tramo no la midió.") }
        return aLaVista
    }

    /// Los segundos de procesador que este proceso lleva gastados, en todos sus hilos.
    private static func gastado() -> Double {
        var uso = rusage()
        getrusage(RUSAGE_SELF, &uso)
        return Double(uso.ru_utime.tv_sec) + Double(uso.ru_utime.tv_usec) / 1e6
            + Double(uso.ru_stime.tv_sec) + Double(uso.ru_stime.tv_usec) / 1e6
    }

    /// Lo que gastan los procesos del sistema que dibujan, medido por `top` durante `segundos`: porcentaje de un
    /// núcleo por proceso. Mientras `top` mide, la app sigue corriendo. Si `top` no responde, devuelve vacío.
    private static func gastoDelSistema(durante segundos: Double, pasar: (Double) -> Void) -> [String: Double] {
        let salida = FileManager.default.temporaryDirectory.appendingPathComponent("soothe-costo-\(UUID().uuidString).txt")
        FileManager.default.createFile(atPath: salida.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: salida) }
        guard let archivo = try? FileHandle(forWritingTo: salida) else { pasar(segundos); return [:] }
        let top = Process()
        top.executableURL = URL(fileURLWithPath: "/usr/bin/top")
        // Dos muestras: la primera no trae gasto; la segunda es lo gastado entre las dos.
        top.arguments = ["-l", "2", "-s", String(Int(segundos.rounded())), "-stats", "pid,cpu,command"]
        top.standardOutput = archivo
        top.standardError = FileHandle.nullDevice
        do { try top.run() } catch { pasar(segundos); return [:] }
        let limite = Date().addingTimeInterval(segundos + 10)
        while top.isRunning && Date() < limite { pasar(0.1) }
        if top.isRunning { top.terminate() }
        try? archivo.close()
        guard let texto = try? String(contentsOf: salida, encoding: .utf8) else { return [:] }
        // La última tabla: lo que viene después del último encabezado.
        let lineas = texto.components(separatedBy: "\n")
        guard let encabezado = lineas.lastIndex(where: { $0.hasPrefix("PID") }) else { return [:] }
        var gasto: [String: Double] = [:]
        for linea in lineas[(encabezado + 1)...] {
            let partes = linea.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
            guard partes.count == 3, let cpu = Double(partes[1]) else { continue }
            let nombre = partes[2].trimmingCharacters(in: .whitespaces)
            if Self.delSistema.contains(nombre) { gasto[nombre, default: 0] += cpu }
        }
        return gasto
    }
}
