/// Identidad de la app: el único lugar donde vive el nombre que ve la persona.
enum Marca {
    static let nombre = "Soothe"
    static let version = "2.4.1"
    static let bundleID = "local.soothe"
    static let frase = "Sonido con ciencia para calmar la mente."
}

/// La autoría: la que muestra la bienvenida.
enum Creditos {
    static let direccion = "Dirección: Luis Lastra"
    static let desarrollo = "Desarrollo: Claude (Anthropic)"
}

/// Tiempos de la tarjeta de bienvenida, los mismos de Seer.
enum Bienvenida {
    static let entrada = 0.35
    static let visible = 5.0
    static let salida = 0.3
    static let escalaEntrada = 0.97
    static let escalaSalida = 0.98
    /// Cuánto tarda el brillo en cruzar la tarjeta, y cuándo empieza cada pasada (segundos desde que aparece).
    static let brilloDuracion = 1.3
    static let brillos = [0.5, 3.0]
    /// Inclinación de la banda respecto de la vertical.
    static let brilloGrados = 28.0
}
