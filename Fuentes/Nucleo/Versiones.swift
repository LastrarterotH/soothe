import Foundation

// El aviso de versión nueva (2.5), como el de Seer: una vez al día Soothe pregunta a GitHub cuál es la última versión
// publicada. Es la única vez que Soothe usa internet: una consulta pública, sin ningún dato de quien la hace. Si hay una
// más nueva, el panel lo dice con un botón que abre su página; Soothe no descarga ni instala nada sola.
// No guarda la respuesta ni la fecha: al abrir la app vuelve a preguntar. Lógica pura, con pruebas.

/// La consulta: la última versión publicada del repositorio de Soothe.
let urlUltimaVersion = URL(string: "https://api.github.com/repos/LastrarterotH/soothe/releases/latest")!
/// Cada cuánto se pregunta, como máximo, después de una respuesta.
let intervaloBusquedaVersiones: TimeInterval = 24 * 60 * 60
/// Dónde se puede apagar la búsqueda (UserDefaults): `defaults write local.soothe buscarVersiones -bool false`.
let claveBuscarVersiones = "buscarVersiones"

/// Una versión publicada: su número ("2.5") y su página.
struct VersionPublicada: Equatable {
    var numero: String
    var pagina: URL
}

/// Los números de una versión: "v2.5.1" o "2.5" → [2, 5, 1] / [2, 5]. nil si no es una versión.
func partesVersion(_ s: String) -> [Int]? {
    var t = s.trimmingCharacters(in: .whitespaces)
    if t.hasPrefix("v") || t.hasPrefix("V") { t.removeFirst() }
    let partes = t.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
    guard !partes.isEmpty, partes.count <= 4, partes.allSatisfy({ $0 != nil && $0! >= 0 }) else { return nil }
    return partes.map { $0! }
}

/// Si `publicada` es más nueva que `actual` (2.10 es más nueva que 2.9; 2.5 y 2.5.0 son la misma).
func esMasNueva(_ publicada: String, que actual: String) -> Bool {
    guard let a = partesVersion(publicada), let b = partesVersion(actual) else { return false }
    for k in 0..<max(a.count, b.count) {
        let x = k < a.count ? a[k] : 0, y = k < b.count ? b[k] : 0
        if x != y { return x > y }
    }
    return false
}

/// Lee la respuesta de GitHub: `tag_name` y `html_url`. La página tiene que ser de este repositorio en github.com (lo que se
/// abre en el navegador nunca sale de ahí). nil si no se entiende, si es un borrador o una versión preliminar.
func leerUltimaVersion(_ datos: Data) -> VersionPublicada? {
    guard let o = try? JSONSerialization.jsonObject(with: datos) as? [String: Any],
          let etiqueta = o["tag_name"] as? String, let pagina = o["html_url"] as? String,
          let url = URL(string: pagina), url.scheme == "https", url.host == "github.com",
          url.path.hasPrefix("/LastrarterotH/soothe/releases/"),
          partesVersion(etiqueta) != nil else { return nil }
    if (o["draft"] as? Bool) == true || (o["prerelease"] as? Bool) == true { return nil }
    var numero = etiqueta
    if numero.hasPrefix("v") || numero.hasPrefix("V") { numero.removeFirst() }
    return VersionPublicada(numero: numero, pagina: url)
}

/// Si toca preguntar: encendido y con un día desde la última respuesta (o ninguna todavía).
func tocaBuscarVersion(encendido: Bool, ultima: Date?, ahora: Date) -> Bool {
    guard encendido else { return false }
    guard let ultima else { return true }
    return ahora.timeIntervalSince(ultima) >= intervaloBusquedaVersiones || ahora < ultima
}

/// Lo que el panel muestra: la publicada, solo si es más nueva que la que corre.
func versionParaAvisar(_ publicada: VersionPublicada?, actual: String) -> VersionPublicada? {
    guard let publicada, esMasNueva(publicada.numero, que: actual) else { return nil }
    return publicada
}

// MARK: Textos

func textoVersionNueva(_ v: VersionPublicada) -> String { "Hay una versión nueva: \(Marca.nombre) \(v.numero)" }
let textoDescargarVersion = "Descargar"
