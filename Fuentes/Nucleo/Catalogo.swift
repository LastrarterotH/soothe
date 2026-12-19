import Foundation

/// Las filas del tablero. De cada una suena un sonido a la vez, y los de filas distintas se mezclan.
/// Van en el orden en que se ven, de arriba abajo.
enum Familia: String, CaseIterable, Identifiable {
    case respirar, agua, bosque, ruido, tonos

    var id: String { rawValue }

    /// La pista del mezclador donde suena lo de esta fila.
    var pista: Int { Familia.allCases.firstIndex(of: self) ?? 0 }

    var titulo: String {
        switch self {
        case .respirar: return "Respirar"
        case .agua: return "Agua"
        case .bosque: return "Bosque"
        case .ruido: return "Ruido"
        case .tonos: return "Tonos"
        }
    }

    /// Lo primero que dice la ventana "La ciencia" al abrir la familia: qué es, en una frase.
    var titular: String {
        switch self {
        case .respirar: return "Notas de vibráfono marcan el ritmo y tú respiras con ellas."
        case .agua: return "Grabaciones reales de agua, sin sintetizar."
        case .bosque: return "Grabaciones reales: aves al amanecer y una fogata."
        case .ruido: return "Ruido parejo para tapar lo que distrae."
        case .tonos: return "Tonos puros que laten y un cuenco."
        }
    }

    /// Y lo que la investigación dice de la familia entera, en otra frase.
    var bajada: String {
        switch self {
        case .respirar: return "Es la familia con más respaldo: lo estudiado es respirar lento, y el sonido solo guía."
        case .agua: return "En los estudios, los sonidos de la naturaleza bajan el estrés y mejoran el ánimo, y los de agua son los de mayor efecto sobre la salud y el ánimo."
        case .bosque: return "En los estudios, los sonidos de la naturaleza bajan el estrés y mejoran el ánimo."
        case .ruido: return "No encontramos revisiones que muestren que baje el estrés o la ansiedad: su uso es tapar voces y ruidos."
        case .tonos: return "Hay estudios a favor, pero son pocos, chicos y con resultados mixtos."
        }
    }

    var resumen: String { titular + " " + bajada }

    /// Qué lugar ocupa en una mezcla, en dos o tres palabras.
    var papel: String {
        switch self {
        case .respirar: return "La guía"
        case .agua: return "El fondo continuo"
        case .bosque: return "Los sonidos sueltos"
        case .ruido: return "Lo que tapa"
        case .tonos: return "El tono"
        }
    }

    /// Por qué de esta fila suena uno solo.
    var unoSolo: String {
        switch self {
        case .respirar: return "No se pueden seguir dos ritmos de respiración a la vez."
        case .agua: return "Dos aguas juntas se tapan entre sí y terminan sonando a ruido."
        case .bosque: return "Cantos y crujidos van encima del fondo: dos a la vez se pisan."
        case .ruido: return "Dos ruidos sumados son solo otro ruido."
        case .tonos: return "Dos tonos a la vez chocan entre sí y ninguno se oye limpio."
        }
    }

    var capa: String { papel + ". " + unoSolo }
}

/// Cuánto respaldo tiene el uso que se propone para cada sonido.
enum Respaldo: Int, CaseIterable, Comparable {
    case inicial = 1, medio, fuerte

    static func < (a: Respaldo, b: Respaldo) -> Bool { a.rawValue < b.rawValue }

    var nombre: String {
        switch self {
        case .inicial: return "Respaldo inicial"
        case .medio: return "Respaldo medio"
        case .fuerte: return "Respaldo fuerte"
        }
    }

    var explicacion: String {
        switch self {
        case .inicial: return "Pocos estudios, chicos o con resultados mixtos."
        case .medio: return "Hay ensayos a favor, con límites claros."
        case .fuerte: return "Muchos estudios y metaanálisis que coinciden."
        }
    }
}

/// De dónde sale el sonido.
enum Fuente: Equatable {
    /// Notas de vibráfono que marcan un patrón de respiración: una grabación que se repite ciclo a ciclo.
    case respiracion(Guia)
    /// Ruido sintetizado.
    case ruido(ColorRuido)
    /// Un tono puro por oído, en hercios.
    case binaural(izquierda: Double, derecha: Double)
    /// Dos tonos mezclados en los dos oídos, separados por `pulso` hercios. Su centro sube de `desde` a `hasta`
    /// hercios en `tramo` segundos y vuelve a bajar en otros tantos.
    case monoaural(pulso: Double, desde: Double, hasta: Double, tramo: Double)
    /// Grabación en bucle: nombre del archivo de Recursos/Sonidos, sin extensión.
    case grabacion(String)
    /// Grabación corta que se toca cada tanto (segundos entre un toque y otro).
    case toques(String, cadaMinimo: Double, cadaMaximo: Double)

    /// El archivo que necesita, si usa uno.
    var archivo: String? {
        switch self {
        case .respiracion(let guia): return guia.archivo
        case .grabacion(let a): return a
        case .toques(let a, _, _): return a
        default: return nil
        }
    }
}

/// Un estudio citado: la referencia como se lee y su DOI.
struct Estudio: Equatable, Identifiable {
    var cita: String
    var doi: String
    var id: String { doi }
    var enlace: URL { URL(string: "https://doi.org/" + doi)! }

    /// Autor y año, como se nombra dentro de un texto: "Laborde y cols., 2022".
    var corta: String {
        guard let abre = cita.range(of: " ("), let cierra = cita.range(of: ")", range: abre.upperBound..<cita.endIndex) else { return cita }
        return cita[..<abre.lowerBound] + ", " + cita[abre.upperBound..<cierra.lowerBound]
    }
}

/// Un sonido del catálogo, con lo que la ciencia dice de él.
struct Calma: Equatable, Identifiable {
    var id: String
    var familia: Familia
    var nombre: String
    /// Una línea para el panel: qué se oye o qué hay que hacer.
    var linea: String
    var respaldo: Respaldo
    var fuente: Fuente
    /// Para qué sirve; el respaldo se refiere a este uso.
    var paraQue: String
    var queEs: String
    var queSeSabe: String
    var limites: String
    var estudios: [Estudio]

    /// Solo funciona si cada oído recibe su propio sonido.
    var pideAudifonos: Bool {
        if case .binaural = fuente { return true }
        return false
    }
}

/// Una idea popular que quedó fuera, y por qué.
struct Descartado: Equatable, Identifiable {
    var nombre: String
    /// Hacia dónde apunta lo que se sabe de ella.
    var veredicto: Veredicto
    /// El motivo en una línea.
    var corto: String
    var motivo: String
    var id: String { nombre }
}

/// Un consejo de uso con su fundamento.
struct Consejo: Equatable, Identifiable {
    var titulo: String
    var texto: String
    var id: String { titulo }
}

/// Una grabación ajena que la app usa, con su autor y su licencia.
struct Grabacion: Equatable, Identifiable {
    var archivo: String
    var nombre: String
    var autor: String
    var licencia: String
    /// Dónde está publicada la grabación.
    var enlace: String
    /// El texto de la licencia, si tiene uno publicado.
    var enlaceLicencia: String? = nil
    var id: String { archivo }
}

/// De dónde sale un instrumento muestreado: quién preparó sus notas y con qué licencia las publicó.
struct Instrumento: Equatable {
    var nombre: String
    /// La colección de sonidos que lo trae.
    var banco: String
    var autores: String
    var licencia: String
    /// Dónde está publicado el banco.
    var enlace: String
    var enlaceLicencia: String
}

/// Todo lo que la app ofrece y lo que afirma. Cada dato de "qué se sabe" sale del estudio citado al lado.
enum Catalogo {
    /// El archivo del cuenco: también es la campana que cierra cada pausa.
    static let archivoCuenco = "cuenco"
    /// Lo que viene conectado la primera vez que se abre la app.
    static let porDefecto = "marea"
    /// Sonidos que cambiaron de id desde la versión 1.
    static let renombradas = ["binaural": "alfa"]

    static func de(_ familia: Familia) -> [Calma] { calmas.filter { $0.familia == familia } }
    static func calma(_ id: String) -> Calma? { calmas.first { $0.id == id } }
    static func primera(de familia: Familia) -> Calma { de(familia)[0] }

    // MARK: Estudios

    static let laborde2022 = Estudio(
        cita: "Laborde y cols. (2022). Effects of voluntary slow breathing on heart rate and heart rate variability: a systematic review and a meta-analysis. Neuroscience & Biobehavioral Reviews, 138, 104711.",
        doi: "10.1016/j.neubiorev.2022.104711")
    static let zaccaro2018 = Estudio(
        cita: "Zaccaro y cols. (2018). How breath-control can change your life: a systematic review on psycho-physiological correlates of slow breathing. Frontiers in Human Neuroscience, 12, 353.",
        doi: "10.3389/fnhum.2018.00353")
    static let magnon2021 = Estudio(
        cita: "Magnon, Dutheil y Vallet (2021). Benefits from one session of deep and slow breathing on vagal tone and anxiety in young and older adults. Scientific Reports, 11, 19267.",
        doi: "10.1038/s41598-021-98736-9")
    static let vanDiest2014 = Estudio(
        cita: "Van Diest y cols. (2014). Inhalation/exhalation ratio modulates the effect of slow breathing on heart rate variability and relaxation. Applied Psychophysiology and Biofeedback, 39, 171-180.",
        doi: "10.1007/s10484-014-9253-x")
    static let balban2023 = Estudio(
        cita: "Balban y cols. (2023). Brief structured respiration practices enhance mood and reduce physiological arousal. Cell Reports Medicine, 4(1), 100895.",
        doi: "10.1016/j.xcrm.2022.100895")
    static let buxton2021 = Estudio(
        cita: "Buxton y cols. (2021). A synthesis of health benefits of natural sounds and their distribution in national parks. PNAS, 118(14), e2013097118.",
        doi: "10.1073/pnas.2013097118")
    static let alvarsson2010 = Estudio(
        cita: "Alvarsson, Wiens y Nilsson (2010). Stress recovery during exposure to nature sound and environmental noise. International Journal of Environmental Research and Public Health, 7(3), 1036-1046.",
        doi: "10.3390/ijerph7031036")
    static let hongisto2017 = Estudio(
        cita: "Hongisto y cols. (2017). Perception of water-based masking sounds: long-term experiment in an open-plan office. Frontiers in Psychology, 8, 1177.",
        doi: "10.3389/fpsyg.2017.01177")
    static let stobbe2022 = Estudio(
        cita: "Stobbe y cols. (2022). Birdsongs alleviate anxiety and paranoia in healthy participants. Scientific Reports, 12, 16414.",
        doi: "10.1038/s41598-022-20841-0")
    static let largoWight2016 = Estudio(
        cita: "Largo-Wight, O'Hara y Chen (2016). The efficacy of a brief nature sound intervention on muscle tension, pulse rate, and self-reported stress. HERD, 10(1), 45-51.",
        doi: "10.1177/1937586715619741")
    static let lynn2014 = Estudio(
        cita: "Lynn (2014). Hearth and campfire influences on arterial blood pressure: defraying the costs of the social brain through fireside relaxation. Evolutionary Psychology, 12(5), 983-1003.",
        doi: "10.1177/147470491401200509")
    static let nigg2024 = Estudio(
        cita: "Nigg y cols. (2024). Systematic review and meta-analysis: do white noise or pink noise help with task performance in youth with attention-deficit/hyperactivity disorder or with elevated attention problems? Journal of the American Academy of Child & Adolescent Psychiatry, 63(8), 778-788.",
        doi: "10.1016/j.jaac.2023.12.014")
    static let riedy2021 = Estudio(
        cita: "Riedy y cols. (2021). Noise as a sleep aid: a systematic review. Sleep Medicine Reviews, 55, 101385.",
        doi: "10.1016/j.smrv.2020.101385")
    static let messineo2017 = Estudio(
        cita: "Messineo y cols. (2017). Broadband sound administration improves sleep onset latency in healthy subjects in a model of transient insomnia. Frontiers in Neurology, 8, 718.",
        doi: "10.3389/fneur.2017.00718")
    static let isik2017 = Estudio(
        cita: "Isik y cols. (2017). Effectiveness of binaural beats in reducing preoperative dental anxiety. British Journal of Oral and Maxillofacial Surgery, 55(6), 571-574.",
        doi: "10.1016/j.bjoms.2017.02.014")
    static let padmanabhan2005 = Estudio(
        cita: "Padmanabhan, Hildreth y Laws (2005). A prospective, randomised, controlled study examining binaural beat audio and pre-operative anxiety in patients undergoing general anaesthesia for day case surgery. Anaesthesia, 60(9), 874-877.",
        doi: "10.1111/j.1365-2044.2005.04287.x")
    static let garciaArgibay2019 = Estudio(
        cita: "Garcia-Argibay, Santed y Reales (2019). Efficacy of binaural auditory beats in cognition, anxiety, and pain perception: a meta-analysis. Psychological Research, 83(2), 357-372.",
        doi: "10.1007/s00426-018-1066-8")
    static let ingendoh2023 = Estudio(
        cita: "Ingendoh, Posny y Heine (2023). Binaural beats to entrain the brain? A systematic review of the effects of binaural beat stimulation on brain oscillatory activity, and the implications for psychological research and intervention. PLOS ONE, 18(5), e0286023.",
        doi: "10.1371/journal.pone.0286023")
    static let landry2014 = Estudio(
        cita: "Landry (2014). Physiological and psychological effects of a Himalayan singing bowl in meditation practice: a quantitative analysis. American Journal of Health Promotion, 28(5), 306-309.",
        doi: "10.4278/ajhp.121031-ARB-528")
    static let goldsby2017 = Estudio(
        cita: "Goldsby y cols. (2017). Effects of singing bowl sound meditation on mood, tension, and well-being: an observational study. Journal of Evidence-Based Complementary & Alternative Medicine, 22(3), 401-406.",
        doi: "10.1177/2156587216668109")
    static let stanhope2020 = Estudio(
        cita: "Stanhope y Weinstein (2020). The human health effects of singing bowls: a systematic review. Complementary Therapies in Medicine, 51, 102412.",
        doi: "10.1016/j.ctim.2020.102412")
    static let mcConnell2014 = Estudio(
        cita: "McConnell y cols. (2014). Auditory driving of the autonomic nervous system: listening to theta-frequency binaural beats post-exercise increases parasympathetic activation and sympathetic withdrawal. Frontiers in Psychology, 5, 1248.",
        doi: "10.3389/fpsyg.2014.01248")
    static let gantt2017 = Estudio(
        cita: "Gantt y cols. (2017). The effect of binaural beat technology on the cardiovascular stress response in military service members with postdeployment stress. Journal of Nursing Scholarship, 49(4), 411-420.",
        doi: "10.1111/jnu.12304")
    static let jirakittayakorn2017 = Estudio(
        cita: "Jirakittayakorn y Wongsawat (2017). Brain responses to a 6-Hz binaural beat: effects on general theta rhythm and frontal midline theta activity. Frontiers in Neuroscience, 11, 365.",
        doi: "10.3389/fnins.2017.00365")
    static let wahbeh2007 = Estudio(
        cita: "Wahbeh y cols. (2007). Binaural beat technology in humans: a pilot study to assess neuropsychologic, physiologic, and electroencephalographic effects. Journal of Alternative and Complementary Medicine, 13(2), 199-206.",
        doi: "10.1089/acm.2006.6201")
    static let fatima2026 = Estudio(
        cita: "Fatima y cols. (2026). Efficacy of theta binaural beat therapy on pain, cognition and anxiety in adults: a systematic review and meta-analysis of randomized controlled trials. Explore, 22(5), 103471.",
        doi: "10.1016/j.explore.2026.103471")
    static let chaieb2017 = Estudio(
        cita: "Chaieb y cols. (2017). The impact of monaural beat stimulation on anxiety and cognition. Frontiers in Human Neuroscience, 11, 251.",
        doi: "10.3389/fnhum.2017.00251")
    static let akkurt2026 = Estudio(
        cita: "Akkurt y Ekici (2026). Effect of binaural beats and isochronic tones on anxiety during impacted mandibular third molar surgery: a randomized controlled trial. International Journal of Oral and Maxillofacial Surgery, en prensa.",
        doi: "10.1016/j.ijom.2026.07.006")
    static let vanDenHout2012 = Estudio(
        cita: "van den Hout y cols. (2012). Tones inferior to eye movements in the EMDR treatment of PTSD. Behaviour Research and Therapy, 50(5), 275-279.",
        doi: "10.1016/j.brat.2012.02.001")
    static let poerio2018 = Estudio(
        cita: "Poerio y cols. (2018). More than a feeling: autonomous sensory meridian response (ASMR) is characterized by reliable changes in affect and physiology. PLOS ONE, 13(6), e0196645.",
        doi: "10.1371/journal.pone.0196645")
    static let albulescu2022 = Estudio(
        cita: "Albulescu y cols. (2022). \"Give me a break!\" A systematic review and meta-analysis on the efficacy of micro-breaks for increasing well-being and performance. PLOS ONE, 17(8), e0272460.",
        doi: "10.1371/journal.pone.0272460")
    static let bernardi2006 = Estudio(
        cita: "Bernardi, Porta y Sleight (2006). Cardiovascular, cerebrovascular, and respiratory changes induced by different types of music in musicians and non-musicians: the importance of silence. Heart, 92(4), 445-452.",
        doi: "10.1136/hrt.2005.064600")
    static let calamassi2019 = Estudio(
        cita: "Calamassi y Pomponi (2019). Music tuned to 440 Hz versus 432 Hz and the health effects: a double-blind cross-over pilot study. Explore, 15(4), 283-290.",
        doi: "10.1016/j.explore.2019.04.001")
    static let calamassi2022 = Estudio(
        cita: "Calamassi y cols. (2022). The listening to music tuned to 440 Hz versus 432 Hz to reduce anxiety and stress in emergency nurses during the COVID-19 pandemic: a double-blind, randomized controlled pilot study. Acta Biomedica, 93(S2), e2022149.",
        doi: "10.23750/abm.v93is2.12915")
    static let deWitte2022 = Estudio(
        cita: "de Witte y cols. (2022). Music therapy for stress reduction: a systematic review and meta-analysis. Health Psychology Review, 16(1), 134-159.",
        doi: "10.1080/17437199.2020.1846580")

    // MARK: Calmas

    static let calmas: [Calma] = [
        // Respirar
        Calma(
            id: "marea", familia: .respirar, nombre: "Marea",
            linea: "Inhala cuando las notas suben, exhala cuando bajan.",
            respaldo: .fuerte,
            fuente: .respiracion(.marea),
            paraQue: "Bajar las revoluciones en pocos minutos.",
            queEs: "Notas de vibráfono, una por segundo: suben durante 4 segundos y bajan durante 6. Inhala por la nariz mientras suben y exhala mientras bajan: son seis respiraciones por minuto.",
            queSeSabe: "Respirar lento a voluntad aumenta la variabilidad del pulso que depende del nervio vago, la señal de que el cuerpo pasa a modo de descanso. Una revisión con metaanálisis que reunió 223 estudios lo encontró mientras se respira así, justo después de una sesión y tras varias sesiones (Laborde y cols., 2022). Una revisión de 15 estudios lo asocia con más relajación y menos ansiedad (Zaccaro y cols., 2018). Un solo ejercicio de 5 minutos que llega a este mismo ritmo, 4 segundos al inhalar y 6 al exhalar, bajó la ansiedad en adultos jóvenes y mayores (Magnon y cols., 2021). Exhalar más largo de lo que se inhala relaja más que lo contrario (Van Diest y cols., 2014).",
            limites: "El ritmo que mejor funciona cambia un poco de una persona a otra. Cada estudio guió la respiración a su manera: el de Magnon y cols., con un video; el de Van Diest y cols., con una barra en la pantalla y un tono agudo al inhalar y grave al exhalar. Las notas de Marea usan esa misma pista, la altura del sonido, y la onda de Soothe suma una pista a la vista: se levanta al inhalar y se aquieta al exhalar. Ninguna de las dos se ha probado en un estudio: que guíen igual de bien es una apuesta de esta app. Si te mareas, vuelve a respirar normal.",
            estudios: [laborde2022, zaccaro2018, magnon2021, vanDiest2014]),
        Calma(
            id: "suspiro", familia: .respirar, nombre: "Suspiro",
            linea: "Inhala, inhala un poco más y exhala largo.",
            respaldo: .inicial,
            fuente: .respiracion(.suspiro),
            paraQue: "Soltar tensión y mejorar el ánimo.",
            queEs: "El suspiro cíclico: inhala por la nariz, inhala un poco más hasta llenar los pulmones y suelta todo el aire lento por la boca. Las notas suben en dos tiempos, el segundo corto y rápido, y bajan en uno largo.",
            queSeSabe: "En un ensayo aleatorizado con 108 personas, 30 de ellas hicieron cinco minutos diarios de suspiro cíclico durante un mes: mejoraron el ánimo y bajaron la frecuencia respiratoria más que el grupo que hizo meditación de atención plena (Balban y cols., 2023).",
            limites: "Es un solo ensayo, hecho a distancia: el ánimo se midió con cuestionarios y el cuerpo con una pulsera. El estudio no fija segundos: los de esta app (2, 1 y 6) son una elección propia. El ensayo dejó fuera a personas con enfermedad cardíaca, glaucoma, convulsiones o embarazo.",
            estudios: [balban2023]),
        Calma(
            id: "caja", familia: .respirar, nombre: "Caja",
            linea: "Inhala, sostén, exhala y sostén: 4 segundos.",
            respaldo: .inicial,
            fuente: .respiracion(.caja),
            paraQue: "Bajar la ansiedad del momento.",
            queEs: "La respiración en caja, o cuadrada: inhalar, sostener el aire, exhalar y sostener otra vez, 4 segundos cada parte. Las notas suben, repiten la de arriba, bajan y repiten la de abajo: una por segundo, para contar hasta cuatro.",
            queSeSabe: "En el mismo ensayo del suspiro cíclico, 21 personas hicieron cinco minutos diarios de respiración en caja durante un mes. Después de cada sesión bajó la ansiedad y mejoró el ánimo (Balban y cols., 2023).",
            limites: "La ansiedad bajó lo mismo en el grupo que hizo meditación de atención plena, y ningún grupo se quedó sin hacer nada: no se sabe cuánto de la mejora viene de la respiración. El ánimo mejoró algo más que con la meditación, pero la diferencia no llegó a ser significativa: en ese ensayo solo el suspiro la superó. El estudio no fija los 4 segundos: cada persona usó entre 3 y 10 según cuánto tardaba en vaciar los pulmones. El ensayo dejó fuera a personas con enfermedad cardíaca, glaucoma, convulsiones o embarazo.",
            estudios: [balban2023]),

        // Agua
        Calma(
            id: "arroyo", familia: .agua, nombre: "Arroyo",
            linea: "Un arroyo de montaña.",
            respaldo: .medio,
            fuente: .grabacion("arroyo"),
            paraQue: "Bajar el estrés y mejorar el ánimo.",
            queEs: "La grabación de un arroyo chico en el Parque Nacional de las Montañas Rocosas, hecha por el servicio de parques de Estados Unidos.",
            queSeSabe: "Un metaanálisis de 18 estudios encontró que los sonidos naturales bajan el estrés y la molestia y mejoran el ánimo y otros indicadores de salud; los de agua fueron los de mayor efecto sobre la salud y el ánimo (Buxton y cols., 2021). Después de una tarea estresante, el cuerpo tendió a recuperarse más rápido con sonido de agua y aves a 50 decibeles que con ruido de tráfico (Alvarsson y cols., 2010).",
            limites: "Los estudios son muy distintos entre sí. En el de Alvarsson fue una tendencia y no se vio en la variabilidad del pulso. Para tapar voces no sirve: en una oficina real, con tres de los cuatro sonidos de agua que se probaron las voces molestaron más que con el ruido neutro (Hongisto y cols., 2017).",
            estudios: [buxton2021, alvarsson2010, hongisto2017]),
        Calma(
            id: "mar", familia: .agua, nombre: "Mar",
            linea: "Olas tranquilas en la orilla.",
            respaldo: .inicial,
            fuente: .grabacion("mar"),
            paraQue: "Descansar con un sonido natural.",
            queEs: "La grabación de olas tranquilas en una playa de la isla Whidbey, en la costa noroeste de Estados Unidos.",
            queSeSabe: "Para el mar por separado no encontramos ensayos. Vale lo que se sabe de los sonidos naturales en general: bajan el estrés y mejoran el ánimo (Buxton y cols., 2021). En un ensayo chico, 15 minutos de sonidos de la naturaleza bajaron la tensión muscular, el pulso y el estrés; con silencio o con música clásica no hubo cambios (Largo-Wight y cols., 2016).",
            limites: "El respaldo es el de los sonidos naturales en general, no el de este sonido en particular.",
            estudios: [buxton2021, largoWight2016]),
        Calma(
            id: "lluvia", familia: .agua, nombre: "Lluvia",
            linea: "Lluvia pareja sobre el bosque.",
            respaldo: .inicial,
            fuente: .grabacion("lluvia"),
            paraQue: "Descansar con un sonido natural.",
            queEs: "La grabación de una lluvia pareja en un bosque: las gotas caen sobre helechos, arbustos y pasto.",
            queSeSabe: "Para la lluvia por separado no encontramos ensayos. Vale lo que se sabe de los sonidos naturales en general: bajan el estrés y mejoran el ánimo, y los de agua son los de mayor efecto sobre la salud y el ánimo (Buxton y cols., 2021).",
            limites: "El respaldo es el de los sonidos naturales en general, no el de este sonido en particular.",
            estudios: [buxton2021]),

        // Bosque
        Calma(
            id: "aves", familia: .bosque, nombre: "Aves",
            linea: "El coro de aves del amanecer.",
            respaldo: .medio,
            fuente: .grabacion("aves"),
            paraQue: "Bajar la ansiedad.",
            queEs: "La grabación de un coro del amanecer: petirrojo, jilguero y zorzal, a las 4 de la mañana de un día de mayo.",
            queSeSabe: "En un experimento con 295 personas, seis minutos de canto de aves bajaron la ansiedad y los pensamientos paranoides; con ruido de tráfico, en cambio, subió el ánimo depresivo (Stobbe y cols., 2022). En el metaanálisis de Buxton y cols. (2021), las aves fueron el sonido natural de mayor efecto sobre el estrés y la molestia.",
            limites: "El experimento fue en línea y no tuvo un grupo en silencio. No cambió la memoria ni la atención. En el metaanálisis, el dato de las aves sale de solo dos estudios.",
            estudios: [stobbe2022, buxton2021]),
        Calma(
            id: "fogata", familia: .bosque, nombre: "Fogata",
            linea: "Leña que cruje.",
            respaldo: .inicial,
            fuente: .grabacion("fogata"),
            paraQue: "Descansar con un sonido natural.",
            queEs: "La grabación de una fogata en un bosque.",
            queSeSabe: "En dos experimentos con unos 160 adultos, mirar el video de una fogata con su sonido bajó la presión arterial más que el mismo video sin sonido (Lynn, 2014).",
            limites: "El estudio usó imagen y sonido juntos: el sonido solo no se probó. La presión de partida era más alta justo en la prueba con sonido, y el propio autor lo deja anotado como una duda.",
            estudios: [lynn2014]),

        // Ruido
        Calma(
            id: "manto", familia: .ruido, nombre: "Manto",
            linea: "Grave y suave. Tapa voces y ruido de fondo.",
            respaldo: .medio,
            fuente: .ruido(.manto),
            paraQue: "Tapar voces y ruidos cercanos.",
            queEs: "Ruido cuyo nivel baja 5 decibeles por octava entre 125 y 8000 hercios: el espectro que usan los estudios para tapar conversaciones en oficinas. Suena grave y suave, parecido al llamado ruido marrón.",
            queSeSabe: "En varios experimentos de laboratorio, un ruido parejo con este espectro redujo cuánto molestan las conversaciones ajenas y mejoró el rendimiento (citados en Hongisto y cols., 2017).",
            limites: "Sirve para tapar: los estudios no lo prueban como calmante. Va bajo: no se recomienda pasar de 45 decibeles (Hongisto y cols., 2017). Una revisión que buscó estudios sobre el ruido marrón y los problemas de atención no encontró ninguno (Nigg y cols., 2024).",
            estudios: [hongisto2017, nigg2024]),
        Calma(
            id: "rosa", familia: .ruido, nombre: "Rosa",
            linea: "La misma energía en cada octava.",
            respaldo: .inicial,
            fuente: .ruido(.rosa),
            paraQue: "Tapar ruidos de fondo.",
            queEs: "Ruido con la misma energía en cada octava. Suena más lleno y menos chillón que el blanco.",
            queSeSabe: "En niños y jóvenes con TDAH o con problemas de atención, el ruido blanco o rosa mejoró un poco el rendimiento en tareas (13 estudios, efecto pequeño). En quienes no los tienen lo empeoró un poco (Nigg y cols., 2024).",
            limites: "No encontramos revisiones que muestren que el ruido baje el estrés o la ansiedad. Para dormir, una revisión de 38 estudios calificó la evidencia de muy baja y advirtió que el ruido continuo también podría perjudicar el sueño y la audición (Riedy y cols., 2021).",
            estudios: [nigg2024, riedy2021]),
        Calma(
            id: "blanco", familia: .ruido, nombre: "Blanco",
            linea: "Todas las frecuencias con la misma fuerza.",
            respaldo: .inicial,
            fuente: .ruido(.blanco),
            paraQue: "Tapar ruidos de fondo.",
            queEs: "Ruido con la misma energía en cada frecuencia. Es el más brillante y el que mejor tapa los sonidos agudos.",
            queSeSabe: "En niños y jóvenes con TDAH o con problemas de atención, el ruido blanco o rosa mejoró un poco el rendimiento en tareas (13 estudios, efecto pequeño); en quienes no los tienen lo empeoró un poco (Nigg y cols., 2024). En 18 personas sanas que se acostaron 90 minutos antes de lo habitual, un ruido de banda ancha a 46 decibeles acortó el tiempo para dormirse: la mediana bajó de 19 a 13 minutos (Messineo y cols., 2017).",
            limites: "No encontramos revisiones que muestren que el ruido baje el estrés o la ansiedad. El ruido del estudio de Messineo era de banda ancha y estaba ajustado a la sala: no era blanco puro. Para dormir, una revisión de 38 estudios calificó la evidencia de muy baja y advirtió que el ruido continuo también podría perjudicar el sueño y la audición (Riedy y cols., 2021).",
            estudios: [nigg2024, messineo2017, riedy2021]),

        // Tonos
        Calma(
            id: "alfa", familia: .tonos, nombre: "Alfa",
            linea: "Pulso binaural de 9 por segundo. Con audífonos.",
            respaldo: .inicial,
            fuente: .binaural(izquierda: 200, derecha: 209.3),
            paraQue: "Bajar la ansiedad antes de algo que te pone nervioso.",
            queEs: "Un pulso binaural: un tono de 200 hercios en el oído izquierdo y otro de 209,3 en el derecho. El cerebro percibe un latido de unas 9 veces por segundo que no existe en el aire, al ritmo de las ondas cerebrales alfa. Debajo va un ruido rosa muy tenue. Solo funciona con audífonos.",
            queSeSabe: "Con estos mismos tonos, 10 minutos de escucha bajaron la ansiedad antes de una cirugía dental en un ensayo con 60 pacientes; en la mitad que esperó sin escuchar nada, no cambió (Isik y cols., 2017). Antes de otras cirugías, la ansiedad bajó 26 % con pulsos binaurales, 11 % con el mismo audio sin pulsos y 4 % sin nada (Padmanabhan y cols., 2005). Un metaanálisis de 22 estudios encontró un efecto medio sobre la cognición, la ansiedad y el dolor, mayor mientras más tiempo se escucha (Garcia-Argibay y cols., 2019).",
            limites: "La explicación de moda, que el cerebro se sincroniza con el pulso, no está demostrada: de 14 estudios con electroencefalograma, 5 la apoyan, 8 la contradicen y 1 es mixto (Ingendoh y cols., 2023). Los ensayos son chicos y muy distintos entre sí, y no todos resultan: en uno con 90 pacientes de cirugía dental, los pulsos binaurales no bajaron la ansiedad más que no escuchar nada (Akkurt y Ekici, 2026). En el de Isik la comparación fue con no escuchar nada, así que no separa lo que hace el pulso de lo que hace ponerse audífonos y esperar. En el de Padmanabhan los pulsos iban dentro de una banda sonora y eran más lentos que los de Alfa: otro artículo los describe como delta (Chaieb y cols., 2017). El ruido rosa de fondo es una elección de esta app; en el metaanálisis, los pulsos rindieron parecido con ruido debajo y sin él.",
            estudios: [isik2017, padmanabhan2005, garciaArgibay2019, ingendoh2023, akkurt2026, chaieb2017]),
        Calma(
            id: "theta", familia: .tonos, nombre: "Theta",
            linea: "Pulso binaural de 6 por segundo. Con audífonos.",
            respaldo: .inicial,
            fuente: .binaural(izquierda: 250, derecha: 256),
            paraQue: "Aflojar el cuerpo después de un esfuerzo.",
            queEs: "Un pulso binaural más lento: un tono de 250 hercios en el oído izquierdo y otro de 256 en el derecho. El cerebro percibe un latido de 6 veces por segundo, al ritmo de las ondas cerebrales theta. Debajo va un ruido rosa muy tenue. Solo funciona con audífonos.",
            queSeSabe: "Después de hacer ejercicio, 21 personas descansaron 20 minutos con pulsos theta sobre ruido rosa y, otro día, con el mismo audio sin pulsos, sin saber cuál era cuál. Con los pulsos dijeron sentirse más relajadas. En la primera mitad de la escucha, la variabilidad de su ritmo cardíaco se movió hacia el descanso con los pulsos y hacia la alerta sin ellos, aunque comparados momento a momento los dos días no se diferenciaron (McConnell y cols., 2014). En 74 militares con estrés tras volver de una misión, cuatro semanas de música con pulsos theta al acostarse dejaron en el ritmo cardíaco señales de menos alerta y más descanso; con la misma música sin pulsos pasó lo contrario (Gantt y cols., 2017). Con los mismos tonos de esta app, sin ruido debajo, la actividad theta del cerebro aumentó a los 10 minutos de escucha en 17 personas, y no en otras 11 que estuvieron en silencio (Jirakittayakorn y Wongsawat, 2017).",
            limites: "En el estudio de McConnell, al terminar los 20 minutos ya no había diferencia en el ritmo cardíaco; la relajación se preguntó solo al final, y el día de los pulsos las personas partieron con el cuerpo más cerca del descanso. El pulso binaural de ese audio no era de 6 por segundo: oscilaba entre 5,5 y 8,5, sobre acordes. En el de Jirakittayakorn, quienes escucharon 30 minutos terminaron menos preocupados, pero también más confundidos y de peor ánimo. En una prueba con 4 personas, 30 minutos de pulsos theta no cambiaron las ondas cerebrales y empeoraron un poco el ánimo y la memoria (Wahbeh y cols., 2007). Una revisión de 13 ensayos no pudo combinar sus resultados sobre la ansiedad, porque cada uno la midió a su manera (Fatima y cols., 2026).",
            estudios: [mcConnell2014, gantt2017, jirakittayakorn2017, wahbeh2007, fatima2026]),
        Calma(
            id: "pulso", familia: .tonos, nombre: "Pulso",
            linea: "Dos tonos que laten 10 veces por segundo.",
            respaldo: .inicial,
            fuente: .monoaural(pulso: 10, desde: 110, hasta: 220, tramo: 60),
            paraQue: "Bajar la ansiedad del momento.",
            queEs: "Un pulso monoaural: dos tonos separados por 10 hercios que suenan mezclados, así que el volumen sube y baja 10 veces por segundo. A diferencia del binaural, el latido existe en el aire y se oye sin audífonos. Como en el estudio, el tono sube durante un minuto y baja durante el siguiente, entre 110 y 220 hercios. El ruido rosa muy tenue que va debajo es un agregado de esta app.",
            queSeSabe: "En un experimento con 25 personas sanas, cinco minutos de pulsos monoaurales bajaron la ansiedad del momento frente a un tono sin pulsos. Pasó con los tres ritmos que se probaron: 6, 10 y 40 por segundo (Chaieb y cols., 2017).",
            limites: "Es un solo estudio, chico y con personas sanas, que escucharon con audífonos, a 60 decibeles y sin ruido debajo. Mientras escuchaban tenían una tarea: apretar una tecla cada vez que el tono cambiaba de dirección. Cada ritmo se comparó con el tono sin pulsos sin corregir por haber hecho varias comparaciones, así que el resultado es menos firme. No cambió la memoria ni la atención sostenida, y el ánimo casi no cambió. Los propios autores piden más estudios para entender por qué funciona.",
            estudios: [chaieb2017]),
        Calma(
            id: "cuenco", familia: .tonos, nombre: "Cuenco",
            linea: "Un cuenco cantor que suena cada tanto.",
            respaldo: .inicial,
            fuente: .toques(archivoCuenco, cadaMinimo: 17, cadaMaximo: 25),
            paraQue: "Acompañar una pausa quieta.",
            queEs: "La grabación de un cuenco cantor de bronce, forjado a mano en Nepal y tocado con una baqueta. Suena, se apaga solo y vuelve a sonar cada 20 segundos más o menos.",
            queSeSabe: "En un estudio cruzado con 51 personas, doce minutos de cuenco antes de una relajación guiada bajaron más la presión sistólica y el pulso que doce minutos de silencio (Landry, 2014). En un estudio sin grupo de comparación, 62 personas reportaron menos tensión y mejor ánimo después de una hora de meditación con cuencos, gongs y campanas (Goldsby y cols., 2017).",
            limites: "Una revisión sistemática encontró solo cuatro estudios y concluyó que todavía no se pueden recomendar como terapia (Stanhope y Weinstein, 2020).",
            estudios: [landry2014, goldsby2017, stanhope2020]),
    ]

    // MARK: Lo general

    static let introduccion = "Cada sonido de Soothe se apoya en estudios publicados, sobre ese sonido o sobre su familia. No todos pesan lo mismo: las barras dicen cuánto respaldo tiene cada sonido, y las marcas, qué encontró cada estudio."

    static let notaRespaldo = "Las barras hablan del uso que se indica para cada sonido. Un mismo sonido puede servir mucho para una cosa y poco para otra."

    static let consejos: [Consejo] = [
        Consejo(titulo: "Volumen bajo",
                texto: "Los estudios que informan el volumen usaron entre 43 y 65 decibeles; los de tonos, entre 60 y 65. Es el nivel de una conversación o menos: si tienes que alzar la voz para hablar encima del sonido, está muy fuerte."),
        Consejo(titulo: "Pocos minutos bastan",
                texto: "Varios estudios vieron cambios con sesiones de 5 a 15 minutos; los de pulsos theta usaron 20 minutos o más. Las pausas cortas, de hasta 10 minutos, suben la energía y bajan el cansancio (Albulescu y cols., 2022)."),
        Consejo(titulo: "El silencio también cuenta",
                texto: "En un estudio con música, una pausa de dos minutos de silencio bajó el pulso, la presión y la ventilación por debajo del punto de partida (Bernardi y cols., 2006). Por eso cada pausa termina en silencio, con un toque de cuenco que avisa."),
    ]

    static let six2021 = Estudio(
        cita: "Six y cols. (2021). Examining the effectiveness of gamification in mental health apps for depression: systematic review and meta-analysis. JMIR Mental Health, 8(11), e32199.",
        doi: "10.2196/32199")
    static let silverman2023 = Estudio(
        cita: "Silverman y Barasch (2023). On or off track: how (broken) streaks affect consumer decisions. Journal of Consumer Research, 49(6), 1095-1117.",
        doi: "10.1093/jcr/ucac029")

    static let estudiosGenerales: [Estudio] = [albulescu2022, bernardi2006, alvarsson2010, mcConnell2014, padmanabhan2005,
                                               garciaArgibay2019, stobbe2022, akkurt2026, vanDenHout2012, poerio2018, calamassi2019,
                                               calamassi2022, deWitte2022, six2021, silverman2023]

    // MARK: La onda

    /// Qué es la onda y dónde se ve: el título de su figura en la guía.
    static let onda = "Mientras suena una pausa, la onda de Soothe se mueve en una ventana chica y en el ícono de la barra de menús. Cada movimiento sale de algo que está pasando."

    /// Los movimientos de la onda: qué pasa y qué hace el dibujo. Van en el orden de `Figuras.movimientosOnda`.
    static let movimientosOnda: [(pasa: String, hace: String)] = [
        ("Inhalas", "La onda se levanta."),
        ("Exhalas", "La onda se aquieta."),
        ("Suena una nota", "El punto late."),
    ]

    /// Lo que la figura no alcanza a decir, y cómo se oculta la ventana.
    static let notaOnda = "Lo que acompaña a la guía, como el mar o la lluvia, le riza apenas el trazo; en el ícono, por su tamaño, no. Sin una guía de respirar, el alto de la onda sigue el volumen de lo que suena. La ventana se oculta con su × o con \"Ocultar la onda\", al pie del panel."

    /// Bajo la figura de cada guía de respirar: la onda en cada momento de esa respiración.
    static let ondaRespirar = "La onda de Soothe muestra lo mismo: se levanta cuando entra el aire y se aquieta cuando sale."

    // MARK: La maceta

    /// Qué es la maceta y cómo crece: el título de su figura en la guía.
    static let maceta = "En la cabecera del panel hay una maceta. Cada pausa que llega a su cuenco le suma una hoja; con la hoja \(Maceta.hojas) florece, y la pausa siguiente siembra otra."

    /// La maceta en cinco momentos, de la semilla a la flor: cuántas pausas van y qué se ve.
    static let etapasMaceta: [(pausas: Int, rotulo: String, hace: String)] = [
        (0, "Sin pausas", "La semilla."),
        (1, "Pausa 1", "La primera hoja."),
        (5, "Pausa 5", "Cinco hojas."),
        (10, "Pausa 10", "Diez hojas."),
        (Maceta.hojas, "Pausa \(Maceta.hojas)", "Florece."),
    ]

    /// Qué cuenta como una pausa, y qué pasa con las macetas que florecen.
    static let notaMaceta = "Parar antes del cuenco no suma. Una pausa sin fin suma si la paras después de tres minutos. La maceta no cuenta días seguidos ni se marchita: si pasas un mes sin abrir Soothe, sigue igual. Las que florecen quedan en la repisa: toca la maceta del panel para verlas."

    /// De dónde sale lo que se dice de la maceta, entero.
    static let macetaDetalle = "No encontramos ningún estudio que pruebe una planta, un jardín o una mascota que crezca con cada pausa. Lo más cercano son los estudios de elementos de juego en apps de salud. Six y cols. (2021) reunieron 38 estudios de apps para la depresión, con 8110 participantes; 27 de ellos usaban elementos de juego, como puntos, insignias, niveles o barras de avance. En conjunto las apps ayudaron un poco, pero las que traían esos elementos no bajaron más los síntomas ni consiguieron que más personas siguieran usándolas. Silverman y Barasch (2023) hicieron siete experimentos con rachas de días seguidos en apps de ejercicio, idiomas y juegos: quienes veían su racha rota seguían menos que quienes la veían intacta. De ese trabajo leímos el resumen y una nota de sus autoras, no el artículo completo. Por eso la maceta suma y nunca resta: no cuenta días seguidos, no se marchita y no manda avisos."

    // MARK: Mezclar

    static let mezclar = "Cada fila del panel es una capa de la mezcla. Conecta un sonido de cada fila que quieras y suenan juntos. Dos de la misma fila no: ocuparían el mismo lugar. Estas reglas son de acústica y de uso, no salen de estudios."

    static let mezclarSaber = "Casi todos los estudios prueban un sonido a la vez. Dos mezclas sí salen de estudios. Una es agua con aves: en el estudio de Alvarsson y cols. (2010), el sonido natural era una fuente de agua con cantos de aves. La otra son los pulsos binaurales sobre otro sonido: iban sobre ruido rosa en McConnell y cols. (2014) y dentro de una banda sonora en Padmanabhan y cols. (2005). Sobre si mezclar ayuda hay un dato: en un metaanálisis, los pulsos binaurales rindieron parecido con ruido debajo y sin él (Garcia-Argibay y cols., 2019). Con el canto de las aves, la ansiedad bajó tanto con muchas especies como con pocas; el ánimo decaído mejoró solo con muchas (Stobbe y cols., 2022). Fuera de eso no encontramos estudios que comparen una mezcla con un sonido solo: mezclar es cuestión de gusto, y cada sonido conserva su propio respaldo."

    static let mezclarNivel = "Al mezclar, Soothe baja cada sonido para que el conjunto suene tan fuerte como uno solo, y deja el ruido y los tonos un poco más atrás."

    static let fuera: [Descartado] = [
        Descartado(nombre: "Ruido marrón y ruido verde", veredicto: .sinEstudios,
                   corto: "Populares, pero no encontramos estudios que los prueben para calmar ni para concentrarse.",
                   motivo: "Son populares, pero no encontramos estudios que los prueben para calmar ni para concentrarse. Un ruido parecido al marrón sí se usa para tapar voces en oficinas, y de ahí viene Manto."),
        Descartado(nombre: "Tonos isocrónicos", veredicto: .enContra,
                   corto: "En un ensayo con 90 pacientes no bajaron la ansiedad más que no escuchar nada.",
                   motivo: "Son los pitidos rápidos que circulan en redes: un tono que se enciende y se apaga varias veces por segundo. En un ensayo con 90 pacientes de cirugía dental, ni estos tonos ni los pulsos binaurales bajaron la ansiedad más que no escuchar nada (Akkurt y Ekici, 2026). Su pariente más cercano con un estudio a favor es Pulso."),
        Descartado(nombre: "Audio 8D", veredicto: .sinEstudios,
                   corto: "No encontramos ensayos que lo prueben para calmar a personas adultas.",
                   motivo: "El audio 8D es un efecto que hace girar el sonido alrededor de la cabeza: no encontramos ensayos que lo prueben para calmar a personas adultas."),
        Descartado(nombre: "Sonidos que saltan de un oído al otro", veredicto: .enContra,
                   corto: "Imitan una terapia guiada. Ahí, con 12 pacientes, rindieron menos que mover los ojos.",
                   motivo: "Los audios que alternan un tono entre un oído y el otro imitan una parte de la terapia EMDR, que guía un terapeuta. Ahí, con 12 pacientes, los tonos alternados rindieron menos que mover los ojos, y no quedó claro que aportaran algo (van den Hout y cols., 2012)."),
        Descartado(nombre: "ASMR", veredicto: .aMedias,
                   corto: "Bajó el pulso y mejoró el ánimo solo en quienes sienten el hormigueo; los estudios usan videos.",
                   motivo: "En el laboratorio, los videos de ASMR bajaron el pulso y mejoraron el ánimo solo en quienes sienten ese hormigueo, y en ellos también subió la conductancia de la piel, que es una señal de activación. Los estudios usan videos, no el sonido solo (Poerio y cols., 2018)."),
        Descartado(nombre: "432 hercios", veredicto: .aMedias,
                   corto: "Dos estudios piloto: muy poco para sacar conclusiones.",
                   motivo: "Hay dos estudios piloto con música afinada a 432 hercios en vez de 440. En uno, con 33 personas, el pulso bajó un poco más. En el otro, con 54, la ansiedad bajó también en quienes no escucharon música (Calamassi y cols., 2019 y 2022). Es muy poco para sacar conclusiones."),
        Descartado(nombre: "Música", veredicto: .aFavor,
                   corto: "Tiene buen respaldo, pero es otra cosa: aquí no hay canciones.",
                   motivo: "La musicoterapia tiene buen respaldo para bajar el estrés (de Witte y cols., 2022), pero es otra cosa: aquí hay ruidos y patrones, no canciones."),
    ]

    static let aviso = "Soothe no es un tratamiento ni reemplaza a un profesional de la salud. Si haces los ejercicios de respiración y te mareas, para y respira normal. Si tienes una enfermedad del corazón o de los pulmones, consulta antes de hacerlos."

    static let nombre = "Soothe significa calmar. Viene del inglés antiguo sōðian, \"probar que algo es verdad\": la misma raíz de soothsayer, el adivino, que al pie de la letra es \"el que dice la verdad\"."

    // MARK: Grabaciones

    /// De dónde sale cada grabación. La licencia del cuenco pide nombrar a su autor y decir que se modificó.
    private static let licenciaCC0 = "https://creativecommons.org/publicdomain/zero/1.0/deed.es"

    static let grabaciones: [Grabacion] = [
        Grabacion(archivo: "arroyo", nombre: "Arroyo", autor: "J. Job, National Park Service", licencia: "Dominio público",
                  enlace: "https://www.nps.gov/romo/learn/photosmultimedia/sounds-ambient-soundscapes.htm"),
        Grabacion(archivo: "aves", nombre: "Aves", autor: "squashy555", licencia: "CC0",
                  enlace: "https://freesound.org/people/squashy555/sounds/573080/",
                  enlaceLicencia: licenciaCC0),
        Grabacion(archivo: "mar", nombre: "Mar", autor: "SamsterBirdies", licencia: "CC0",
                  enlace: "https://freesound.org/people/SamsterBirdies/sounds/578524/",
                  enlaceLicencia: licenciaCC0),
        Grabacion(archivo: "lluvia", nombre: "Lluvia", autor: "newlocknew", licencia: "CC0",
                  enlace: "https://freesound.org/people/newlocknew/sounds/865323/",
                  enlaceLicencia: licenciaCC0),
        Grabacion(archivo: "fogata", nombre: "Fogata", autor: "kyles", licencia: "CC0",
                  enlace: "https://freesound.org/people/kyles/sounds/453784/",
                  enlaceLicencia: licenciaCC0),
        Grabacion(archivo: archivoCuenco, nombre: "Cuenco", autor: "JAMBATI eu", licencia: "CC BY 4.0",
                  enlace: "https://commons.wikimedia.org/wiki/File:Sound_recording_of_a_hand-forged_Nepalese_Full_Moon_singing_bowl_(346.3_Hz,_F4).wav",
                  enlaceLicencia: "https://creativecommons.org/licenses/by/4.0/deed.es"),
    ]

    static let notaGrabaciones = "A cada grabación se le recortó un tramo y se le ajustó el volumen."

    // MARK: El vibráfono

    /// Las guías de respirar: las tres comparten instrumento.
    static let guias: [Guia] = calmas.compactMap { calma -> Guia? in
        if case .respiracion(let guia) = calma.fuente { return guia }
        return nil
    }

    /// El vibráfono de las guías no es la grabación de alguien tocando: un programa (`herramientas/sonidos/guias.sh`)
    /// toca las notas de cada `Guia` con las muestras de vibráfono de este banco de sonidos. Su licencia pide
    /// conservar los nombres de sus autores: van en Recursos/Sonidos/CREDITOS.md.
    static let vibrafono = Instrumento(
        nombre: "Vibráfono", banco: "MuseScore General", autores: "Frank Wen, Michael Cowgill y S. Christian Collins",
        licencia: "MIT",
        enlace: "https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/",
        enlaceLicencia: "https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/MuseScore_General_License.md")

    static let notaVibrafono = "Las guías de Respirar las toca un programa, nota por nota, con las muestras de vibráfono de MuseScore General."
}
