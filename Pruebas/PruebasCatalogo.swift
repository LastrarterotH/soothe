import Foundation

/// El primer apellido de una cita ("Magnon, Dutheil y Vallet (2021). …" da "Magnon") y su año.
private func autorYAno(_ e: Estudio) -> (autor: String, ano: String)? {
    guard let abre = e.cita.range(of: " (") else { return nil }
    var autor = String(e.cita[..<abre.lowerBound])
    for corte in [",", " y "] {
        if let r = autor.range(of: corte) { autor = String(autor[..<r.lowerBound]) }
    }
    let resto = e.cita[abre.upperBound...]
    let ano = String(resto.prefix(4))
    guard ano.count == 4, ano.allSatisfy(\.isNumber), !autor.isEmpty else { return nil }
    return (autor, ano)
}

/// Los años de cita que aparecen en un texto (de 1900 a 2099), cada uno con los 70 caracteres que lo preceden.
private func anosCitados(en texto: String) -> [(ano: String, antes: String)] {
    var salida: [(String, String)] = []
    let letras = Array(texto)
    var i = 0
    while i + 4 <= letras.count {
        let trozo = String(letras[i..<(i + 4)])
        let esAno = trozo.allSatisfy(\.isNumber) && (trozo.hasPrefix("19") || trozo.hasPrefix("20"))
        let pegadoAntes = i > 0 && letras[i - 1].isNumber
        let pegadoDespues = i + 4 < letras.count && letras[i + 4].isNumber
        if esAno && !pegadoAntes && !pegadoDespues {
            salida.append((trozo, String(letras[max(0, i - 70)..<i])))
            i += 4
        } else {
            i += 1
        }
    }
    return salida
}

/// Cada estudio de la lista se nombra en el texto, y cada cita del texto está en la lista.
private func revisarCitas(_ texto: String, _ estudios: [Estudio], donde: String) throws {
    let fichas = estudios.compactMap(autorYAno)
    try esperar(fichas.count == estudios.count, "\(donde): una cita no empieza con autor y año")
    for f in fichas {
        try esperar(texto.contains(f.autor), "\(donde): \(f.autor) (\(f.ano)) está en la lista pero el texto no lo nombra")
    }
    for c in anosCitados(en: texto) {
        let hay = fichas.contains { $0.ano == c.ano && c.antes.contains($0.autor) }
        try esperar(hay, "\(donde): el texto cita algo de \(c.ano) que no está en la lista (\"…\(c.antes.suffix(40))\(c.ano)\")")
    }
}

/// Los números escritos con cifras en un texto: "26", "5,5", "209,3".
private func numeros(en texto: String) -> [String] {
    var salida: [String] = []
    var actual = ""
    let letras = Array(texto)
    for (i, letra) in letras.enumerated() {
        let comaDecimal = letra == "," && !actual.isEmpty && i + 1 < letras.count && letras[i + 1].isNumber
        if letra.isNumber || comaDecimal {
            actual.append(letra)
        } else if !actual.isEmpty {
            salida.append(actual)
            actual = ""
        }
    }
    if !actual.isEmpty { salida.append(actual) }
    return salida
}

/// Cómo se escribe con letras un número chico. Los textos largos dicen "tres de los cuatro" o "doce minutos".
private let conLetras: [String: [String]] = [
    "0": ["ningún", "ninguno", "ninguna", "no encontramos", "no encontró"], "1": ["un ", "una ", "uno ", "solo "],
    "2": ["dos"], "3": ["tres"], "4": ["cuatro"], "5": ["cinco"], "6": ["seis"], "7": ["siete"], "10": ["diez"], "12": ["doce"],
    "30": ["treinta"],
]

/// Cada número de un texto corto está también en el texto largo del que sale, con cifras o con letras.
private func revisarNumeros(_ corto: String, en largo: String, donde: String) throws {
    let disponibles = Set(numeros(en: largo))
    let minusculas = largo.lowercased()
    for n in numeros(en: corto) {
        let conPalabra = (conLetras[n] ?? []).contains { minusculas.contains($0) }
        try esperar(disponibles.contains(n) || conPalabra, "\(donde): el número \(n) de \"\(corto.prefix(50))\" no está en el texto largo")
    }
}

/// Las reglas de forma de todo texto de la app.
func revisarForma(_ texto: String, donde: String, punto: Bool = true) throws {
    try esperar(!texto.isEmpty, "\(donde) está vacío")
    for malo in ["—", "–", "“", "”", "‘", "’", "  ", " ,", " ."] {
        try esperar(!texto.contains(malo), "\(donde) trae \"\(malo)\"")
    }
    if punto { try esperar(texto.hasSuffix("."), "\(donde) no termina en punto") }
    try esperar(texto == texto.trimmingCharacters(in: .whitespacesAndNewlines), "\(donde) tiene espacios en los bordes")
}

func pruebasCatalogo() {
    print("\nCatálogo")
    let todos = Catalogo.calmas

    prueba("Hay quince calmas en cinco filas, con identificador único, y ninguna fila queda vacía") {
        try igual(todos.count, 15)
        try igual(Familia.allCases, [.respirar, .agua, .bosque, .ruido, .tonos])
        try igual(Familia.allCases.map { Catalogo.de($0).count }, [3, 3, 2, 3, 4])
        // Cada fila tiene su pista en el mezclador, y ninguna la comparte.
        try igual(Familia.allCases.map(\.pista), Array(0..<Familia.allCases.count))
        try esperar(Familia.allCases.count <= Mezclador.pistas)
        // El catálogo va en el orden de las filas.
        try igual(todos.map(\.id), Familia.allCases.flatMap { Catalogo.de($0).map(\.id) })
        try igual(Set(todos.map(\.id)).count, todos.count)
        try igual(Set(todos.map(\.nombre)).count, todos.count)
        for f in Familia.allCases {
            try esperar(!Catalogo.de(f).isEmpty, "\(f.rawValue) no tiene calmas")
            try igual(Catalogo.primera(de: f).familia, f)
        }
        try igual(Catalogo.calma("arroyo")?.nombre, "Arroyo")
        try esperar(Catalogo.calma("no-existe") == nil)
    }

    prueba("Dentro de cada familia van de más a menos respaldo") {
        for f in Familia.allCases {
            let niveles = Catalogo.de(f).map(\.respaldo)
            try esperar(niveles == niveles.sorted(by: >), "\(f.rawValue): \(niveles.map(\.rawValue))")
        }
    }

    prueba("Ningún texto trae rayas, comillas curvas, espacios dobles ni queda sin punto final") {
        var textos: [(String, String)] = []
        for c in todos {
            textos += [("\(c.id).linea", c.linea), ("\(c.id).paraQue", c.paraQue), ("\(c.id).queEs", c.queEs),
                       ("\(c.id).queSeSabe", c.queSeSabe), ("\(c.id).limites", c.limites)]
            textos += c.estudios.map { ("\(c.id).cita", $0.cita) }
        }
        textos += Familia.allCases.map { ("\($0.rawValue).resumen", $0.resumen) }
        textos += Familia.allCases.map { ("\($0.rawValue).capa", $0.capa) }
        textos += Familia.allCases.flatMap { [("\($0.rawValue).titular", $0.titular), ("\($0.rawValue).bajada", $0.bajada),
                                               ("\($0.rawValue).unoSolo", $0.unoSolo)] }
        textos += Catalogo.fuera.map { ($0.nombre + " en corto", $0.corto) }
        textos += Veredicto.allCases.map { ("veredicto", $0.explicacion) }
        textos += Catalogo.mezclasEstudiadas.map { ("mezcla estudiada", $0.nota) }
        textos += [("mezclar", Catalogo.mezclar), ("mezclarSaber", Catalogo.mezclarSaber), ("mezclarNivel", Catalogo.mezclarNivel)]
        // Lo que dice la franja mientras se tira un cable.
        if let marea = Catalogo.calma("marea"), let caja = Catalogo.calma("caja"), let aves = Catalogo.calma("aves") {
            textos += [("cable suelto", Mezcla.cable(de: marea, a: nil)), ("cable a sí mismo", Mezcla.cable(de: marea, a: marea)),
                       ("cable a la misma fila", Mezcla.cable(de: marea, a: caja)), ("cable a otra fila", Mezcla.cable(de: marea, a: aves))]
        }
        // Lo que dice la franja bajo el tablero en cada caso.
        var c = Conductor(Preferencias(mezcla: []))
        textos.append(("lectura sin nada", c.lectura))
        for ids in [["marea"], ["mar"], ["arroyo", "aves"], ["theta", "rosa"]] {
            _ = c.conectar(ids, en: Date(timeIntervalSinceReferenceDate: 0))
            textos.append(("lectura con \(ids)", c.lectura))
        }
        textos += Respaldo.allCases.map { ("respaldo", $0.explicacion) }
        textos += Catalogo.consejos.map { ($0.titulo, $0.texto) }
        textos += Catalogo.fuera.map { ($0.nombre, $0.motivo) }
        textos += Catalogo.estudiosGenerales.map { ("cita general", $0.cita) }
        textos += [("introduccion", Catalogo.introduccion), ("notaRespaldo", Catalogo.notaRespaldo), ("aviso", Catalogo.aviso),
                   ("nombre", Catalogo.nombre), ("notaGrabaciones", Catalogo.notaGrabaciones), ("notaVibrafono", Catalogo.notaVibrafono),
                   ("frase", Marca.frase)]
        textos += [("onda", Catalogo.onda), ("notaOnda", Catalogo.notaOnda), ("ondaRespirar", Catalogo.ondaRespirar)]
        textos += Catalogo.movimientosOnda.map { ("onda: " + $0.pasa, $0.hace) }
        textos += [("maceta", Catalogo.maceta), ("notaMaceta", Catalogo.notaMaceta), ("macetaDetalle", Catalogo.macetaDetalle)]
        textos += Catalogo.etapasMaceta.map { ("maceta: " + $0.rotulo, $0.hace) }
        for (donde, texto) in textos {
            try esperar(!texto.isEmpty, "\(donde) está vacío")
            for malo in ["—", "–", "“", "”", "‘", "’", "  ", " ,", " ."] {
                try esperar(!texto.contains(malo), "\(donde) trae \"\(malo)\"")
            }
            try esperar(texto.hasSuffix("."), "\(donde) no termina en punto")
            try esperar(texto == texto.trimmingCharacters(in: .whitespacesAndNewlines), "\(donde) tiene espacios en los bordes")
        }
    }

    prueba("El nombre de cada calma cabe en su casilla del tablero, y su línea, en la franja de lectura") {
        for c in todos { try esperar(c.linea.count <= 52, "\(c.id): \(c.linea.count) caracteres") }
        for c in todos { try esperar(c.nombre.count <= 7 && !c.nombre.contains(" "), "\(c.id): nombre largo") }
        for f in Familia.allCases { try esperar(f.titulo.count <= 8, "\(f.rawValue): título largo") }
        // Lo más largo que puede decir un cable: los dos nombres más largos.
        let largos = todos.sorted { $0.nombre.count > $1.nombre.count }
        for destino in [largos[1], nil] { try esperar(Mezcla.cable(de: largos[0], a: destino).count <= 60) }
        if let mismaFila = Catalogo.de(largos[0].familia).filter({ $0.id != largos[0].id }).max(by: { $0.nombre.count < $1.nombre.count }) {
            try esperar(Mezcla.cable(de: largos[0], a: mismaFila).count <= 60)
            try esperar(Mezcla.cable(de: largos[0], a: mismaFila).contains("misma fila"))
        }
        var c = Conductor(Preferencias(mezcla: []))
        try esperar(c.lectura.count <= 60)
        for ids in [["marea"], ["mar"], ["arroyo", "aves"], ["theta", "rosa"]] {
            _ = c.conectar(ids, en: Date(timeIntervalSinceReferenceDate: 0))
            try esperar(c.lectura.count <= 60, "\(ids): \(c.lectura.count) caracteres")
        }
    }

    prueba("Cada calma trae sus estudios, con un DOI bien formado y sin repetir") {
        var dois: [String: String] = [:]
        for e in todos.flatMap(\.estudios) + Catalogo.estudiosGenerales {
            try esperar(e.doi.hasPrefix("10.") && e.doi.contains("/") && !e.doi.contains(" "), "DOI raro: \(e.doi)")
            try esperar(e.enlace.absoluteString == "https://doi.org/" + e.doi)
            try esperar(autorYAno(e) != nil, "la cita no empieza con autor y año: \(e.cita)")
            // Un mismo DOI siempre con la misma cita.
            if let antes = dois[e.doi] { try igual(antes, e.cita) }
            dois[e.doi] = e.cita
        }
        for c in todos {
            try esperar(!c.estudios.isEmpty, "\(c.id) no cita ningún estudio")
            try igual(Set(c.estudios.map(\.doi)).count, c.estudios.count)
        }
        try igual(dois.count, 37)
    }

    prueba("Cada estudio de una lista se nombra en su texto, y cada cita del texto está en la lista") {
        for c in todos {
            try revisarCitas(c.queEs + " " + c.queSeSabe + " " + c.limites, c.estudios, donde: c.id)
        }
        let general = (Catalogo.consejos.map(\.texto) + Catalogo.fuera.map(\.motivo)
                       + [Catalogo.mezclar, Catalogo.mezclarSaber, Catalogo.mezclarNivel, Catalogo.macetaDetalle]).joined(separator: " ")
        try revisarCitas(general, Catalogo.estudiosGenerales, donde: "la guía")
    }

    prueba("Lo que suena coincide con lo que el texto dice") {
        // Marea: 4 segundos adentro, 6 afuera, seis por minuto, y una nota en cada segundo.
        guard case .respiracion(let marea)? = Catalogo.calma("marea")?.fuente else { throw Falla(description: "Marea no es de respirar") }
        try igual(marea, .marea)
        try igual(marea.patron, .lenta(inhalar: 4, exhalar: 6))
        try igual(marea.patron.porMinuto, 6)
        try esperar(Catalogo.calma("marea")!.queEs.contains("una por segundo: suben durante 4 segundos y bajan durante 6"))
        try igual(marea.notas.map(\.segundo), (0..<10).map(Double.init))
        // Suspiro: 2, 1 y 6 segundos, como dicen sus límites. Sube en dos tiempos, el segundo corto y rápido.
        guard case .respiracion(let suspiro)? = Catalogo.calma("suspiro")?.fuente else { throw Falla(description: "Suspiro no es de respirar") }
        try igual(suspiro, .suspiro)
        try igual(suspiro.patron.tramos.map(\.segundos), [2, 1, 6, 1])
        try esperar(Catalogo.calma("suspiro")!.limites.contains("(2, 1 y 6)"))
        try esperar(Catalogo.calma("suspiro")!.queEs.contains("suben en dos tiempos, el segundo corto y rápido, y bajan en uno largo"))
        try igual(suspiro.notas.prefix(4).map(\.segundo), [0, 1, 2, 2.5])
        // Caja: cuatro partes de 4 segundos, con cuatro notas cada una.
        guard case .respiracion(let caja)? = Catalogo.calma("caja")?.fuente else { throw Falla(description: "Caja no es de respirar") }
        try igual(caja, .caja)
        try igual(caja.patron, .caja(lado: 4))
        try esperar(Catalogo.calma("caja")!.queEs.contains("4 segundos cada parte") && Catalogo.calma("caja")!.linea.contains("4 segundos"))
        try esperar(Catalogo.calma("caja")!.queEs.contains("una por segundo, para contar hasta cuatro"))
        try igual(caja.notas.map(\.segundo), (0..<16).map(Double.init))
        // Alfa: los tonos de Isik y cols. (2017), con un latido de 9,3 por segundo.
        guard case .binaural(let izquierda, let derecha)? = Catalogo.calma("alfa")?.fuente else { throw Falla(description: "Alfa no es binaural") }
        try igual(izquierda, 200)
        try cerca(derecha - izquierda, 9.3, 1e-9)
        try esperar(Catalogo.calma("alfa")!.queEs.contains("200 hercios") && Catalogo.calma("alfa")!.queEs.contains("209,3"))
        // Theta: los tonos de Jirakittayakorn y Wongsawat (2017), con un latido de 6 por segundo.
        guard case .binaural(let thetaIzq, let thetaDer)? = Catalogo.calma("theta")?.fuente else { throw Falla(description: "Theta no es binaural") }
        try igual([thetaIzq, thetaDer], [250, 256])
        let theta = Catalogo.calma("theta")!
        try esperar(theta.queEs.contains("250 hercios") && theta.queEs.contains("256") && theta.queEs.contains("6 veces por segundo"))
        try esperar(theta.linea.contains("6 por segundo") && Catalogo.calma("alfa")!.linea.contains("9 por segundo"))
        // Los dos binaurales, y solo ellos, piden audífonos, y lo dicen.
        try igual(todos.filter(\.pideAudifonos).map(\.id), ["alfa", "theta"])
        for c in todos { try igual(c.linea.contains("audífonos"), c.pideAudifonos) }
        for c in todos where c.pideAudifonos { try esperar(c.queEs.contains("Solo funciona con audífonos")) }
        // Pulso: el estímulo de 10 por segundo de Chaieb y cols. (2017), que sube y baja entre 110 y 220 Hz.
        guard case .monoaural(let pulso, let desde, let hasta, let tramo)? = Catalogo.calma("pulso")?.fuente else {
            throw Falla(description: "Pulso no es monoaural")
        }
        try igual([pulso, desde, hasta, tramo], [10, 110, 220, 60])
        let p = Catalogo.calma("pulso")!
        try esperar(p.queEs.contains("10 hercios") && p.queEs.contains("10 veces por segundo") && p.queEs.contains("entre 110 y 220 hercios"))
        try esperar(p.queEs.contains("sube durante un minuto y baja durante el siguiente") && p.linea.contains("10 veces por segundo"))
        try esperar(p.queEs.contains("sin audífonos") && !p.pideAudifonos)
        // Manto es el único ruido con el espectro de los estudios de oficina.
        try igual(Catalogo.calma("manto")?.fuente, .ruido(.manto))
        // El cuenco suena cada 20 segundos más o menos.
        guard case .toques(let archivo, let minimo, let maximo)? = Catalogo.calma("cuenco")?.fuente else { throw Falla(description: "Cuenco no es de toques") }
        try igual(archivo, Catalogo.archivoCuenco)
        try esperar(minimo < 20 && maximo > 20 && minimo >= 10)
    }

    prueba("En cada guía las notas suben al inhalar, bajan al exhalar y repiten la misma al sostener el aire") {
        try igual(Catalogo.guias, [.marea, .suspiro, .caja])
        for guia in Catalogo.guias {
            let patron = guia.patron, donde = guia.archivo
            // Van en orden, dentro del ciclo, y la primera cae justo donde empieza la inhalación.
            try igual(guia.notas.first?.segundo, 0)
            try esperar(guia.notas.allSatisfy { $0.segundo >= 0 && $0.segundo < patron.ciclo && (1...127).contains($0.fuerza) }, donde)
            try esperar(zip(guia.notas, guia.notas.dropFirst()).allSatisfy { $0.segundo < $1.segundo }, donde)
            var desde = 0.0
            var anterior: (tipo: TramoRespiracion.Tipo, nota: Int)?
            for tramo in patron.tramos {
                let suyas = guia.notas.filter { $0.segundo >= desde && $0.segundo < desde + tramo.segundos }
                let alturas = suyas.map(\.nota)
                switch tramo.tipo {
                case .inhalar:
                    try igual(suyas.first?.segundo, desde)
                    try esperar(zip(alturas, alturas.dropFirst()).allSatisfy { $0 < $1 }, "\(donde): al inhalar no sube")
                    // Una inhalación en dos tiempos sigue subiendo desde donde quedó la primera.
                    if let a = anterior, a.tipo == .inhalar { try esperar(alturas[0] > a.nota, "\(donde): el segundo tiempo no sigue subiendo") }
                case .exhalar:
                    try igual(suyas.first?.segundo, desde)
                    try esperar(zip(alturas, alturas.dropFirst()).allSatisfy { $0 > $1 }, "\(donde): al exhalar no baja")
                    if let a = anterior { try esperar(alturas[0] < a.nota, "\(donde): la bajada no empieza más abajo") }
                case .sostener:
                    // Si suena algo, es la nota en que quedó el tramo anterior, repetida y más suave.
                    if let a = anterior { try esperar(alturas.allSatisfy { $0 == a.nota }, "\(donde): al sostener cambia de nota") }
                    let fuerzaAnterior = guia.notas.last { $0.segundo < desde }?.fuerza ?? 127
                    try esperar(suyas.allSatisfy { $0.fuerza < fuerzaAnterior }, "\(donde): las repetidas no van más suaves")
                }
                if let ultima = alturas.last { anterior = (tramo.tipo, ultima) }
                desde += tramo.segundos
            }
            // Todas son de la escala pentatónica de fa: fa, sol, la, do y re.
            try esperar(guia.notas.allSatisfy { [5, 7, 9, 0, 2].contains($0.nota % 12) }, "\(donde): una nota fuera de la escala")
        }
        // Una por segundo. La única excepción es el segundo tiempo del suspiro, que mete dos notas en un segundo.
        func pasos(_ g: Guia) -> [Double] { zip(g.notas, g.notas.dropFirst()).map { $1.segundo - $0.segundo } }
        try esperar(pasos(.marea).allSatisfy { $0 == 1 } && pasos(.caja).allSatisfy { $0 == 1 })
        try igual(pasos(.suspiro), [1, 1, 0.5, 0.5, 1, 1, 1, 1, 1])
        // En la pausa del final del suspiro no suena ninguna.
        try esperar(Guia.suspiro.notas.allSatisfy { $0.segundo < 9 })
        // La afinación: el fa central es el del cuenco, y el la queda una tercera mayor arriba.
        try cerca(Guia.hercios(65), 346.3, 1e-9)
        try cerca(Guia.hercios(53), 173.15, 1e-9)
        try cerca(Guia.hercios(69), 346.3 * pow(2, 4.0 / 12), 1e-9)
    }

    prueba("Cada grabación que suena tiene su archivo, su autor y su licencia") {
        let usados = Set(todos.compactMap(\.fuente.archivo))
        let deGuias = Set(Catalogo.guias.map(\.archivo))
        try igual(deGuias.count, 3)
        try esperar(deGuias.isDisjoint(with: Catalogo.grabaciones.map(\.archivo)))
        try igual(usados, Set(Catalogo.grabaciones.map(\.archivo)).union(deGuias))
        for g in Catalogo.grabaciones {
            try esperar(!g.autor.isEmpty && !g.licencia.isEmpty, "\(g.archivo) sin autor o sin licencia")
            try esperar(URL(string: g.enlace)?.scheme == "https", "\(g.archivo): enlace raro")
            if let l = g.enlaceLicencia { try esperar(URL(string: l)?.scheme == "https") }
            // Las licencias Creative Commons se enlazan; la que pide atribución, con más razón.
            if g.licencia.hasPrefix("CC") { try esperar(g.enlaceLicencia != nil, "\(g.archivo): falta el enlace a la licencia") }
            let ruta = "Recursos/Sonidos/\(g.archivo).m4a"
            try esperar(FileManager.default.fileExists(atPath: ruta), "falta \(ruta)")
            let peso = (try? FileManager.default.attributesOfItem(atPath: ruta)[.size] as? Int) ?? 0
            try esperar(peso > 100_000, "\(ruta) pesa muy poco")
        }
        let creditos = try String(contentsOfFile: "Recursos/Sonidos/CREDITOS.md", encoding: .utf8)
        for g in Catalogo.grabaciones {
            try esperar(creditos.contains(g.autor.components(separatedBy: ",")[0]), "CREDITOS.md no nombra a \(g.autor)")
        }
        // Las guías no son grabaciones de alguien tocando: las toca un programa con un vibráfono muestreado,
        // y el crédito es el del instrumento. Su licencia pide conservar los nombres de quienes lo hicieron.
        let v = Catalogo.vibrafono
        for archivo in deGuias {
            let ruta = "Recursos/Sonidos/\(archivo).m4a"
            let peso = (try? FileManager.default.attributesOfItem(atPath: ruta)[.size] as? Int) ?? 0
            try esperar(peso > 100_000, "\(ruta) falta o pesa muy poco")
            try esperar(creditos.contains("`\(archivo).m4a`"), "CREDITOS.md no nombra \(archivo).m4a")
        }
        try esperar(!v.nombre.isEmpty && !v.banco.isEmpty && !v.licencia.isEmpty)
        for enlace in [v.enlace, v.enlaceLicencia] { try esperar(URL(string: enlace)?.scheme == "https", "enlace raro: \(enlace)") }
        for autor in ["Frank Wen", "Michael Cowgill", "S. Christian Collins"] {
            try esperar(v.autores.contains(autor), "el crédito del vibráfono no nombra a \(autor)")
            try esperar(creditos.contains(autor), "CREDITOS.md no nombra a \(autor)")
        }
        try esperar(creditos.contains(v.banco) && creditos.contains("Permission is hereby granted"), "CREDITOS.md no trae la licencia del vibráfono")
        try esperar(Catalogo.notaVibrafono.contains(v.banco))
    }

    prueba("La guía explica los tres niveles de respaldo y los usa todos") {
        try igual(Respaldo.allCases.count, 3)
        try igual(Set(todos.map(\.respaldo)), Set(Respaldo.allCases))
        // Lo nuevo entra con el respaldo más bajo: un estudio chico cada uno, o resultados mixtos.
        for id in ["caja", "theta", "pulso"] { try igual(Catalogo.calma(id)!.respaldo, .inicial) }
        try esperar(Respaldo.fuerte > Respaldo.medio && Respaldo.medio > Respaldo.inicial)
        try igual(Set(Respaldo.allCases.map(\.nombre)).count, 3)
        // Lo que no tiene ensayos propios lo dice.
        for id in ["mar", "lluvia"] {
            try esperar(Catalogo.calma(id)!.queSeSabe.contains("no encontramos ensayos"))
            try igual(Catalogo.calma(id)!.respaldo, .inicial)
        }
    }
    prueba("Cada calma trae sus hallazgos en corto, y cada uno sale de un estudio de su lista") {
        try igual(Set(Catalogo.hallazgos.keys), Set(todos.map(\.id)))
        try igual(Set(Catalogo.ojo.keys), Set(todos.map(\.id)))
        for c in todos {
            try esperar((1...5).contains(c.hallazgos.count), "\(c.id): \(c.hallazgos.count) hallazgos")
            try esperar(c.ojo.count <= 4, "\(c.id): \(c.ojo.count) advertencias")
            try igual(Set(c.hallazgos.map(\.id)).count, c.hallazgos.count)
            try esperar(c.hallazgos.contains { $0.estudio != nil }, "\(c.id): ningún hallazgo cita un estudio")
            for h in c.hallazgos {
                if let e = h.estudio {
                    try esperar(c.estudios.contains(e), "\(c.id): \(e.corta) no está entre sus estudios")
                    try esperar(h.veredicto != .sinEstudios || h.cifra == "0", "\(c.id): \"sin estudios\" con un estudio que encontró algo")
                } else {
                    // Sin estudio al lado solo cuando el hallazgo es que no hay ninguno.
                    try igual(h.veredicto, .sinEstudios)
                    try igual(h.cifra, "0")
                }
            }
            // El primero es el más fuerte que tiene: nunca abre con lo que va en contra.
            try esperar(c.hallazgos[0].veredicto == .aFavor || c.hallazgos[0].veredicto == .aMedias, "\(c.id) abre con \(c.hallazgos[0].veredicto)")
        }
        // Los cuatro veredictos se usan y se explican distinto.
        try igual(Set(todos.flatMap(\.hallazgos).map(\.veredicto)), Set(Veredicto.allCases))
        try igual(Set(Veredicto.allCases.map(\.nombre)).count, 4)
        // Un sonido de respaldo fuerte no trae hallazgos en contra, y lo que no tiene ensayos propios lo dice con un cero.
        for c in todos where c.respaldo == .fuerte { try esperar(c.hallazgos.allSatisfy { $0.veredicto == .aFavor }) }
        for id in ["mar", "lluvia"] { try esperar(Catalogo.calma(id)!.hallazgos.contains { $0.veredicto == .sinEstudios && $0.unidad == "ensayos" }) }
    }

    prueba("La onda se explica sin prometer: ningún estudio la ha probado, y la ficha de Marea lo dice") {
        let h = Catalogo.hallazgoOnda
        try igual(h.veredicto, .sinEstudios)
        try igual(h.cifra, "0")
        try esperar(h.estudio == nil && h.frase.contains("ningún estudio la ha probado"))
        guard let marea = Catalogo.calma("marea") else { throw Falla(description: "no está Marea") }
        // Las dos guías a la vista que nombra el hallazgo son las de los estudios de Marea, y los dos están en su lista.
        for visto in ["un video", "una barra en la pantalla"] {
            try esperar(h.frase.contains(visto) && marea.limites.contains(visto), visto)
        }
        try esperar(marea.limites.contains("Magnon y cols.") && marea.limites.contains("Van Diest y cols."))
        try esperar(marea.estudios.contains(Catalogo.magnon2021) && marea.estudios.contains(Catalogo.vanDiest2014))
        try esperar(marea.limites.contains("la onda de Soothe") && marea.limites.contains("Ninguna de las dos se ha probado en un estudio"))
        try esperar(marea.ojo[0].contains("ni la onda") && marea.ojo[0].contains("apuesta"))
        // Ninguna otra ficha le atribuye un efecto.
        for c in todos where c.id != "marea" {
            try esperar(!(c.queEs + c.queSeSabe + c.limites).lowercased().contains("la onda"), c.id)
        }
        // El botón que nombra la guía es el del pie del panel.
        let c = Conductor(Preferencias(mezcla: []))
        try esperar(c.onda && Catalogo.notaOnda.contains("\"" + c.rotuloOnda + "\""))
    }

    prueba("La maceta se explica sin prometer: ningún estudio la ha probado, y dice por qué no cuenta rachas") {
        let h = Catalogo.hallazgosMaceta
        try igual(h.map(\.veredicto), [.sinEstudios, .enContra, .aFavor])
        try igual(h[0].cifra, "0")
        try esperar(h[0].estudio == nil && h[0].frase.contains("No encontramos ningún estudio") && h[0].frase.contains("no hace que una pausa calme más"))
        try esperar(h[1].estudio == Catalogo.six2021 && h[2].estudio == Catalogo.silverman2023)
        try esperar(h[2].frase.contains("no de pausas") && h[2].frase.contains("no cuenta días seguidos ni se marchita"))
        // Los dos estudios están en la lista de la guía y el detalle los nombra, con sus números.
        for e in [Catalogo.six2021, Catalogo.silverman2023] { try esperar(Catalogo.estudiosGenerales.contains(e)) }
        try igual(Catalogo.estudiosGenerales.count, 15)
        for dicho in ["Six y cols. (2021)", "Silverman y Barasch (2023)", "38 estudios", "8110 participantes", "siete experimentos",
                      "no el artículo completo"] {
            try esperar(Catalogo.macetaDetalle.contains(dicho), dicho)
        }
        for hallazgo in h { try revisarNumeros(hallazgo.cifra + " " + hallazgo.frase, en: Catalogo.macetaDetalle, donde: "maceta") }
        // Lo que la guía dice de cómo crece es lo que hace la app.
        try esperar(Catalogo.maceta.contains("la hoja \(Maceta.hojas) florece") && Catalogo.maceta.contains("llega a su cuenco"))
        try igual(Maceta.minimoSinFin, 3 * 60)
        try esperar(Catalogo.notaMaceta.contains("después de tres minutos") && Catalogo.notaMaceta.contains("Parar antes del cuenco no suma"))
        try igual(Catalogo.etapasMaceta.map(\.pausas), [0, 1, 5, 10, Maceta.hojas])
        for etapa in Catalogo.etapasMaceta {
            try revisarForma(etapa.rotulo, donde: "maceta", punto: false)
            try esperar(etapa.rotulo.count <= 18 && etapa.hace.count <= 26, "maceta: \(etapa.rotulo)")
            if etapa.pausas > 0 { try esperar(etapa.rotulo.contains(String(etapa.pausas))) }
        }
        try esperar(Catalogo.maceta.count <= 170 && Catalogo.notaMaceta.count <= 290, "\(Catalogo.maceta.count), \(Catalogo.notaMaceta.count)")
        // Ninguna ficha de sonido le atribuye un efecto.
        for c in todos { try esperar(!(c.queEs + c.queSeSabe + c.limites).lowercased().contains("maceta"), c.id) }
    }

    prueba("Los hallazgos son cortos, bien escritos, y caben en su lugar") {
        var cortos: [(String, Hallazgo)] = todos.flatMap { c in c.hallazgos.map { (c.id, $0) } }
        cortos += Catalogo.hallazgosMezclar.map { ("mezclar", $0) } + Catalogo.hallazgosUso.map { ("uso", $0) }
        cortos += Catalogo.hallazgosMaceta.map { ("maceta", $0) }
        cortos.append(("onda", Catalogo.hallazgoOnda))
        for m in Catalogo.movimientosOnda {
            try revisarForma(m.pasa, donde: "onda", punto: false)
            try esperar(m.pasa.count <= 18 && m.hace.count <= 26, "onda: \(m.pasa)")
        }
        try esperar(Catalogo.ondaRespirar.count <= 100 && Catalogo.notaOnda.count <= 290)
        for (donde, h) in cortos {
            try revisarForma(h.frase, donde: "\(donde): \(h.cifra) \(h.unidad)")
            try esperar(h.frase.count <= 250, "\(donde): la frase de \(h.cifra) \(h.unidad) tiene \(h.frase.count) caracteres")
            try esperar(!h.cifra.isEmpty && h.cifra.count <= 7, "\(donde): cifra \"\(h.cifra)\"")
            try esperar(!h.unidad.isEmpty && h.unidad.count <= 16, "\(donde): unidad \"\(h.unidad)\"")
            try revisarForma(h.cifra, donde: donde, punto: false)
            try revisarForma(h.unidad, donde: donde, punto: false)
            if let comparacion = h.comparacion {
                try esperar((2...3).contains(comparacion.barras.count))
                try revisarForma(comparacion.titulo, donde: donde, punto: false)
                try igual(comparacion.barras.filter(\.destacada).count, 1)
                for b in comparacion.barras {
                    try esperar(b.valor > 0 && b.rotulo.count <= 28 && !b.texto.isEmpty, "\(donde): barra \(b.rotulo)")
                    try revisarForma(b.rotulo, donde: donde, punto: false)
                    // Lo que se lee al lado de la barra es su valor.
                    try igual(numeros(en: b.texto), [String(Int(b.valor))])
                }
            }
        }
        for c in todos {
            for linea in c.ojo {
                try revisarForma(linea, donde: "\(c.id), ojo")
                try esperar(linea.count <= 140, "\(c.id): una advertencia tiene \(linea.count) caracteres")
            }
        }
        for d in Catalogo.fuera { try esperar(d.corto.count <= 110, "\(d.nombre): \(d.corto.count) caracteres") }
        for f in Familia.allCases {
            try esperar(f.titular.count <= 90 && f.papel.count <= 22, "\(f.rawValue)")
            try igual(f.resumen, f.titular + " " + f.bajada)
            try esperar(f.capa.hasPrefix(f.papel))
        }
    }

    prueba("Cada número de un hallazgo está en el texto largo de su calma") {
        func textoLargo(_ c: Calma) -> String { [c.queEs, c.queSeSabe, c.limites, c.linea].joined(separator: " ") }
        for c in todos {
            let largo = textoLargo(c)
            for h in c.hallazgos {
                let donde = "\(c.id), \(h.cifra) \(h.unidad)"
                // Un mismo estudio respalda a varios sonidos (el metaanálisis de los sonidos naturales, la revisión del ruido):
                // sus números valen si están en la ficha de cualquiera de los que lo citan.
                let delEstudio = todos.filter { otra in h.estudio.map { otra.estudios.contains($0) } ?? false }.map(textoLargo)
                let fuente = ([largo] + delEstudio).joined(separator: " ")
                try revisarNumeros(h.cifra, en: fuente, donde: donde)
                try revisarNumeros(h.frase, en: fuente, donde: donde)
                for b in h.comparacion?.barras ?? [] { try revisarNumeros(b.texto, en: largo, donde: donde) }
            }
            for linea in c.ojo { try revisarNumeros(linea, en: largo, donde: "\(c.id), ojo") }
        }
        // Los de la guía salen de la guía misma o de la ficha del estudio que citan.
        let guia = (Catalogo.consejos.map(\.texto) + [Catalogo.mezclarSaber]).joined(separator: " ")
        let fichas = todos.map { $0.queSeSabe + " " + $0.limites }.joined(separator: " ")
        for h in Catalogo.hallazgosMezclar + Catalogo.hallazgosUso {
            try revisarNumeros(h.cifra + " " + h.frase, en: guia + " " + fichas, donde: "guía, \(h.cifra) \(h.unidad)")
            if let e = h.estudio { try esperar(Catalogo.estudiosGenerales.contains(e), "\(e.corta) no está entre los estudios de la guía") }
        }
        for d in Catalogo.fuera { try revisarNumeros(d.corto, en: d.motivo, donde: d.nombre) }
        // Lo que se dice de la onda sale de la ficha de Marea.
        if let marea = Catalogo.calma("marea") {
            try revisarNumeros(Catalogo.hallazgoOnda.cifra + " " + Catalogo.hallazgoOnda.frase, en: marea.limites, donde: "onda")
        }
        // Los números que se dibujan en "Para usarlo bien" son los que dicen los consejos.
        let consejos = Catalogo.consejos.map(\.texto).joined(separator: " ")
        for n in [Uso.decibeles.lowerBound, Uso.decibeles.upperBound, Uso.decibelesTonos.lowerBound, Uso.minutos.lowerBound,
                  Uso.minutos.upperBound, Uso.minutosTheta, Uso.minutosPausaCorta] {
            try esperar(numeros(en: consejos).contains(String(Int(n))), "los consejos no dicen \(Int(n))")
        }
        try igual(Uso.minutosSilencio, 2)
        try esperar(consejos.contains("dos minutos de silencio"))
        try igual(Catalogo.hallazgosUso.count, Catalogo.consejos.count)
        // Las revisiones de números funcionan: encuentran lo que falta y aceptan lo escrito con letras.
        try igual(numeros(en: "Bajó 26 %, de 5,5 a 8,5 en 2017, con 209,3."), ["26", "5,5", "8,5", "2017", "209,3"])
        var fallo = false
        do { try revisarNumeros("Con 77 personas.", en: "Con 70 personas.", donde: "") } catch { fallo = true }
        try esperar(fallo)
        try revisarNumeros("3 de 4 sonidos.", en: "con tres de los cuatro sonidos", donde: "")
    }

    prueba("La cita corta de cada estudio es su autor y su año") {
        try igual(Catalogo.alvarsson2010.corta, "Alvarsson, Wiens y Nilsson, 2010")
        try igual(Catalogo.laborde2022.corta, "Laborde y cols., 2022")
        try igual(Catalogo.lynn2014.corta, "Lynn, 2014")
        for e in todos.flatMap(\.estudios) + Catalogo.estudiosGenerales {
            guard let ficha = autorYAno(e) else { throw Falla(description: "cita rara: \(e.cita)") }
            try esperar(e.corta.hasPrefix(ficha.autor) && e.corta.hasSuffix(", " + ficha.ano), e.corta)
            try esperar(e.corta.count <= 42, "\(e.corta) es muy larga")
        }
    }

    prueba("Las mezclas de estudio y lo que quedó fuera se pueden mostrar en corto") {
        try igual(Catalogo.mezclasEstudiadas.count, 2)
        for m in Catalogo.mezclasEstudiadas {
            let calmas = m.sonidos.compactMap(Catalogo.calma)
            try igual(calmas.count, m.sonidos.count)
            // Son de filas distintas, y el panel las reconoce como mezcla de estudio.
            try igual(Set(calmas.map(\.familia)).count, calmas.count)
            try esperar(Mezcla.estudiada(calmas) != nil, m.id)
            try esperar(Catalogo.estudiosGenerales.contains(m.estudio))
            try esperar(Catalogo.mezclarSaber.contains(autorYAno(m.estudio)!.autor))
        }
        try igual(Catalogo.fuera.count, 7)
        // Cada idea lleva una sola marca: nada mezcla en una tarjeta lo que no tiene estudios con lo que salió en contra.
        try igual(Set(Catalogo.fuera.map(\.nombre)).count, Catalogo.fuera.count)
        // Lo descartado con veredicto en contra o a medias cita en su motivo el estudio que lo dice.
        for d in Catalogo.fuera where d.veredicto != .sinEstudios {
            try esperar(!anosCitados(en: d.motivo).isEmpty, "\(d.nombre) no cita ningún estudio")
        }
    }
}
