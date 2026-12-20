import Foundation

// El aviso de versión nueva (2.5): comparar números, leer la respuesta de GitHub y cuándo preguntar.

private func respuesta(_ etiqueta: String, pagina: String = "https://github.com/LastrarterotH/soothe/releases/tag/v2.5",
                       borrador: Bool = false, preliminar: Bool = false) -> Data {
    let o: [String: Any] = ["tag_name": etiqueta, "html_url": pagina, "draft": borrador, "prerelease": preliminar,
                            "name": "Soothe 2.5", "assets": []]
    return try! JSONSerialization.data(withJSONObject: o)
}

func pruebasVersiones() {
    print("\nLas versiones nuevas")

    prueba("Los números de una versión y cuál es más nueva") {
        try igual(partesVersion("v2.5.1"), [2, 5, 1])
        try igual(partesVersion("2.5"), [2, 5])
        try igual(partesVersion("2.x"), nil)
        try igual(partesVersion(""), nil)
        try igual(esMasNueva("v2.5", que: "2.4.1"), true)
        try igual(esMasNueva("2.10", que: "2.9"), true)
        try igual(esMasNueva("2.5.0", que: "2.5"), false)
        try igual(esMasNueva("2.5", que: "2.5"), false)
        try igual(esMasNueva("2.4", que: "2.4.1"), false)
        try igual(esMasNueva("3", que: "2.9.9"), true)
        try igual(esMasNueva("nueva", que: "2.5"), false)
    }

    prueba("La respuesta de GitHub: solo de este repositorio, sin borradores ni preliminares") {
        try igual(leerUltimaVersion(respuesta("v2.5")),
                  VersionPublicada(numero: "2.5", pagina: URL(string: "https://github.com/LastrarterotH/soothe/releases/tag/v2.5")!))
        try igual(leerUltimaVersion(respuesta("v2.5", pagina: "https://ejemplo.com/LastrarterotH/soothe/releases/tag/v2.5")), nil)
        try igual(leerUltimaVersion(respuesta("v2.5", pagina: "https://github.com/LastrarterotH/seer/releases/tag/v2.5")), nil)
        try igual(leerUltimaVersion(respuesta("v2.5", pagina: "http://github.com/LastrarterotH/soothe/releases/tag/v2.5")), nil)
        try igual(leerUltimaVersion(respuesta("v2.5", borrador: true)), nil)
        try igual(leerUltimaVersion(respuesta("v2.5", preliminar: true)), nil)
        try igual(leerUltimaVersion(respuesta("lo-que-sea")), nil)
        try igual(leerUltimaVersion(Data("no es json".utf8)), nil)
    }

    prueba("Cuándo se pregunta: encendido y una vez al día") {
        let ahora = Date(timeIntervalSince1970: 2_000_000_000)
        try igual(tocaBuscarVersion(encendido: true, ultima: nil, ahora: ahora), true)
        try igual(tocaBuscarVersion(encendido: false, ultima: nil, ahora: ahora), false)
        try igual(tocaBuscarVersion(encendido: true, ultima: ahora.addingTimeInterval(-3600), ahora: ahora), false)
        try igual(tocaBuscarVersion(encendido: true, ultima: ahora.addingTimeInterval(-25 * 3600), ahora: ahora), true)
        // Un reloj que se fue para atrás no deja de preguntar para siempre.
        try igual(tocaBuscarVersion(encendido: true, ultima: ahora.addingTimeInterval(3600), ahora: ahora), true)
    }

    prueba("El panel avisa solo si la publicada es más nueva que la que corre") {
        let v = VersionPublicada(numero: "2.5", pagina: URL(string: "https://github.com/LastrarterotH/soothe/releases/tag/v2.5")!)
        try igual(versionParaAvisar(v, actual: "2.4.1")?.numero, "2.5")
        try igual(versionParaAvisar(v, actual: "2.5"), nil)
        try igual(versionParaAvisar(nil, actual: "2.4.1"), nil)
        try igual(textoVersionNueva(v), "Hay una versión nueva: Soothe 2.5")
        try esperar(urlUltimaVersion.absoluteString.hasSuffix("/LastrarterotH/soothe/releases/latest"))
    }
}
