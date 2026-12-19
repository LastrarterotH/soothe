import Foundation

/// Hacia dónde apunta un resultado. Es la marca que lleva cada hallazgo en "La ciencia".
enum Veredicto: String, CaseIterable {
    case aFavor, aMedias, enContra, sinEstudios

    var nombre: String {
        switch self {
        case .aFavor: return "A favor"
        case .aMedias: return "A medias"
        case .enContra: return "En contra"
        case .sinEstudios: return "Sin estudios"
        }
    }

    var explicacion: String {
        switch self {
        case .aFavor: return "El estudio encontró el efecto."
        case .aMedias: return "A favor con reparos, mixto o sin conclusión."
        case .enContra: return "No encontró efecto, o salió peor."
        case .sinEstudios: return "Buscamos y no encontramos ninguno."
        }
    }
}

/// Una barra de una comparación: qué se compara, cuánto dio y cómo se lee.
struct Barra: Equatable, Identifiable {
    var rotulo: String
    var valor: Double
    var texto: String
    /// La barra de la que habla el hallazgo va en tinta; las demás, en gris.
    var destacada = false
    var id: String { rotulo }
}

/// Los números de un estudio puestos lado a lado.
struct Comparacion: Equatable {
    var titulo: String
    var barras: [Barra]
}

/// Un resultado dicho en corto: una cifra para recordar, una frase y el estudio del que sale.
/// Todo lo que dice está, con más detalle, en `queSeSabe` y `limites` de su calma.
struct Hallazgo: Equatable, Identifiable {
    var veredicto: Veredicto
    var cifra: String
    var unidad: String
    var frase: String
    /// Sin estudio cuando el hallazgo es que no hay ninguno.
    var estudio: Estudio?
    var comparacion: Comparacion?

    var id: String { cifra + "|" + unidad + "|" + frase }

    init(_ veredicto: Veredicto, _ cifra: String, _ unidad: String, _ frase: String, _ estudio: Estudio? = nil,
         comparacion: Comparacion? = nil) {
        self.veredicto = veredicto
        self.cifra = cifra
        self.unidad = unidad
        self.frase = frase
        self.estudio = estudio
        self.comparacion = comparacion
    }
}

/// Una mezcla que sonó en un estudio.
struct MezclaEstudiada: Equatable, Identifiable {
    /// Los sonidos de esta app que más se le parecen.
    var sonidos: [String]
    var nota: String
    var estudio: Estudio
    var id: String { sonidos.joined(separator: "+") }
}

/// Los números de "Para usarlo bien", para dibujarlos. Son los mismos que dicen los consejos.
enum Uso {
    /// Decibeles que usaron los estudios que informan el volumen, y dentro de ellos los de tonos.
    static let decibeles = 43.0...65.0
    static let decibelesTonos = 60.0...65.0
    /// Minutos de las sesiones con las que varios estudios vieron cambios.
    static let minutos = 5.0...15.0
    /// Los estudios de pulsos theta usaron esto o más.
    static let minutosTheta = 20.0
    /// Hasta aquí llegan las pausas cortas de Albulescu y cols. (2022).
    static let minutosPausaCorta = 10.0
    /// El silencio del estudio de Bernardi y cols. (2006).
    static let minutosSilencio = 2.0
}

extension Calma {
    /// Lo que encontraron los estudios, en corto.
    var hallazgos: [Hallazgo] { Catalogo.hallazgos[id] ?? [] }
    /// Lo que hay que tener presente antes de fiarse: los límites, uno por línea.
    var ojo: [String] { Catalogo.ojo[id] ?? [] }
}

extension Catalogo {
    private static let naturalesBuxton = "Los sonidos naturales bajan el estrés y mejoran el ánimo, y los de agua son los de mayor efecto sobre la salud y el ánimo."
    private static let ruidoNigg = "En niños y jóvenes con TDAH o con problemas de atención, el ruido blanco o rosa mejoró un poco el rendimiento en tareas. En quienes no los tienen lo empeoró un poco."
    private static let ruidoRiedy = "Para dormir, una revisión calificó la evidencia de muy baja y advirtió que el ruido continuo también podría perjudicar el sueño y la audición."
    private static let ruidoSinRevisiones = "No encontramos ninguna revisión que muestre que el ruido baje el estrés o la ansiedad."
    private static let soloNaturales = "El respaldo es el de los sonidos naturales en general, no el de este sonido en particular."
    private static let exclusionesBalban = "El ensayo dejó fuera a personas con enfermedad cardíaca, glaucoma, convulsiones o embarazo."

    static let hallazgos: [String: [Hallazgo]] = [
        "marea": [
            Hallazgo(.aFavor, "223", "estudios",
                     "Respirar lento a voluntad sube la variabilidad del pulso que depende del nervio vago, la señal de que el cuerpo pasa a modo de descanso.",
                     laborde2022),
            Hallazgo(.aFavor, "15", "estudios", "Lo asocian con más relajación y menos ansiedad.", zaccaro2018),
            Hallazgo(.aFavor, "5", "minutos",
                     "Un solo ejercicio que llega a este ritmo, 4 segundos al inhalar y 6 al exhalar, bajó la ansiedad en adultos jóvenes y mayores.",
                     magnon2021),
            Hallazgo(.aFavor, "1", "estudio", "Exhalar más largo de lo que se inhala relaja más que lo contrario.", vanDiest2014),
        ],
        "suspiro": [
            Hallazgo(.aFavor, "108", "personas",
                     "En un ensayo aleatorizado, 30 de ellas hicieron cinco minutos diarios de suspiro cíclico durante un mes: mejoraron el ánimo y bajaron la frecuencia respiratoria más que el grupo que hizo meditación de atención plena.",
                     balban2023),
        ],
        "caja": [
            Hallazgo(.aMedias, "21", "personas",
                     "En el mismo ensayo del suspiro hicieron cinco minutos diarios durante un mes: después de cada sesión bajó la ansiedad y mejoró el ánimo. La ansiedad bajó lo mismo en el grupo que hizo meditación de atención plena.",
                     balban2023),
        ],
        "arroyo": [
            Hallazgo(.aFavor, "18", "estudios",
                     "Los sonidos naturales bajan el estrés y la molestia y mejoran el ánimo. Los de agua fueron los de mayor efecto sobre la salud y el ánimo.",
                     buxton2021),
            Hallazgo(.aMedias, "50", "decibeles",
                     "A ese volumen, después de una tarea estresante el cuerpo tendió a recuperarse más rápido con sonido de agua y aves que con ruido de tráfico. Fue una tendencia, y no se vio en la variabilidad del pulso.",
                     alvarsson2010),
            Hallazgo(.enContra, "3 de 4", "sonidos de agua",
                     "Para tapar voces no sirve: en una oficina real, con tres de los cuatro que se probaron las voces molestaron más que con el ruido neutro.",
                     hongisto2017),
        ],
        "mar": [
            Hallazgo(.aFavor, "18", "estudios", "Los sonidos naturales en general bajan el estrés y mejoran el ánimo.", buxton2021),
            Hallazgo(.aFavor, "15", "minutos",
                     "En un ensayo chico, ese rato de sonidos de la naturaleza bajó la tensión muscular, el pulso y el estrés. Con silencio o con música clásica no hubo cambios.",
                     largoWight2016),
            Hallazgo(.sinEstudios, "0", "ensayos", "Para el mar por separado no encontramos ninguno."),
        ],
        "lluvia": [
            Hallazgo(.aFavor, "18", "estudios", naturalesBuxton, buxton2021),
            Hallazgo(.sinEstudios, "0", "ensayos", "Para la lluvia por separado no encontramos ninguno."),
        ],
        "aves": [
            Hallazgo(.aFavor, "295", "personas",
                     "Seis minutos de canto de aves bajaron la ansiedad y los pensamientos paranoides. Con ruido de tráfico, en cambio, subió el ánimo depresivo.",
                     stobbe2022),
            Hallazgo(.aMedias, "2", "estudios",
                     "En un metaanálisis, las aves fueron el sonido natural de mayor efecto sobre el estrés y la molestia, pero ese dato sale de solo dos estudios.",
                     buxton2021),
        ],
        "fogata": [
            Hallazgo(.aMedias, "2", "experimentos",
                     "Con unos 160 adultos: mirar el video de una fogata con su sonido bajó la presión arterial más que el mismo video sin sonido. La presión de partida era más alta justo en la prueba con sonido.",
                     lynn2014),
        ],
        "manto": [
            Hallazgo(.aFavor, "Varios", "experimentos",
                     "En el laboratorio, un ruido parejo con este espectro redujo cuánto molestan las conversaciones ajenas y mejoró el rendimiento. Los cita el estudio enlazado.",
                     hongisto2017),
            Hallazgo(.sinEstudios, "0", "estudios",
                     "Una revisión buscó estudios sobre el ruido marrón y los problemas de atención, y no encontró ninguno.",
                     nigg2024),
        ],
        "rosa": [
            Hallazgo(.aMedias, "13", "estudios", ruidoNigg, nigg2024),
            Hallazgo(.aMedias, "38", "estudios", ruidoRiedy, riedy2021),
            Hallazgo(.sinEstudios, "0", "a favor", ruidoSinRevisiones),
        ],
        "blanco": [
            Hallazgo(.aMedias, "13", "estudios", ruidoNigg, nigg2024),
            Hallazgo(.aMedias, "18", "personas",
                     "Sanas, se acostaron 90 minutos antes de lo habitual: con un ruido de banda ancha a 46 decibeles tardaron menos en dormirse. El ruido estaba ajustado a la sala y no era blanco puro.",
                     messineo2017,
                     comparacion: Comparacion(titulo: "Minutos hasta dormirse (mediana)", barras: [
                        Barra(rotulo: "Sin el ruido", valor: 19, texto: "19"),
                        Barra(rotulo: "Con el ruido", valor: 13, texto: "13", destacada: true),
                     ])),
            Hallazgo(.aMedias, "38", "estudios", ruidoRiedy, riedy2021),
            Hallazgo(.sinEstudios, "0", "a favor", ruidoSinRevisiones),
        ],
        "alfa": [
            Hallazgo(.aFavor, "60", "pacientes",
                     "Con estos mismos tonos, 10 minutos de escucha bajaron la ansiedad antes de una cirugía dental. En la mitad que esperó sin escuchar nada, no cambió.",
                     isik2017),
            Hallazgo(.aFavor, "26 %", "menos ansiedad",
                     "Antes de otras cirugías, la ansiedad bajó más con pulsos binaurales que con el mismo audio sin pulsos o que sin nada.",
                     padmanabhan2005,
                     comparacion: Comparacion(titulo: "Cuánto bajó la ansiedad", barras: [
                        Barra(rotulo: "Con pulsos binaurales", valor: 26, texto: "26 %", destacada: true),
                        Barra(rotulo: "El mismo audio sin pulsos", valor: 11, texto: "11 %"),
                        Barra(rotulo: "Sin nada", valor: 4, texto: "4 %"),
                     ])),
            Hallazgo(.aFavor, "22", "estudios",
                     "Un metaanálisis encontró un efecto medio sobre la cognición, la ansiedad y el dolor, mayor mientras más tiempo se escucha.",
                     garciaArgibay2019),
            Hallazgo(.aMedias, "14", "estudios",
                     "La explicación de moda, que el cerebro se sincroniza con el pulso, no está demostrada. Así salieron los estudios con electroencefalograma.",
                     ingendoh2023,
                     comparacion: Comparacion(titulo: "Estudios con electroencefalograma", barras: [
                        Barra(rotulo: "La apoyan", valor: 5, texto: "5"),
                        Barra(rotulo: "La contradicen", valor: 8, texto: "8", destacada: true),
                        Barra(rotulo: "Mixto", valor: 1, texto: "1"),
                     ])),
            Hallazgo(.enContra, "90", "pacientes",
                     "En otro ensayo de cirugía dental, los pulsos binaurales no bajaron la ansiedad más que no escuchar nada.",
                     akkurt2026),
        ],
        "theta": [
            Hallazgo(.aMedias, "21", "personas",
                     "Tras el ejercicio descansaron 20 minutos con pulsos theta sobre ruido rosa: dijeron sentirse más relajadas que con el mismo audio sin pulsos. El ritmo cardíaco fue hacia el descanso solo en la primera mitad, y momento a momento no hubo diferencia.",
                     mcConnell2014),
            Hallazgo(.aFavor, "74", "militares",
                     "Tenían estrés tras volver de una misión. Cuatro semanas de música con pulsos theta al acostarse dejaron en el ritmo cardíaco señales de menos alerta y más descanso; con la misma música sin pulsos pasó lo contrario.",
                     gantt2017),
            Hallazgo(.aMedias, "17", "personas",
                     "Con estos mismos tonos, sin ruido debajo, la actividad theta del cerebro aumentó a los 10 minutos, y no en otras 11 personas que estuvieron en silencio. Tras 30 minutos de escucha terminaron menos preocupadas, pero más confundidas y de peor ánimo.",
                     jirakittayakorn2017),
            Hallazgo(.enContra, "4", "personas",
                     "Treinta minutos de pulsos theta no cambiaron las ondas cerebrales y empeoraron un poco el ánimo y la memoria.",
                     wahbeh2007),
            Hallazgo(.aMedias, "13", "ensayos",
                     "Una revisión no pudo combinar sus resultados sobre la ansiedad, porque cada uno la midió a su manera.",
                     fatima2026),
        ],
        "pulso": [
            Hallazgo(.aMedias, "25", "personas",
                     "Sanas. Cinco minutos de pulsos monoaurales bajaron la ansiedad del momento frente a un tono sin pulsos. Pasó con los tres ritmos que se probaron: 6, 10 y 40 por segundo.",
                     chaieb2017),
        ],
        "cuenco": [
            Hallazgo(.aFavor, "51", "personas",
                     "Doce minutos de cuenco antes de una relajación guiada bajaron más la presión sistólica y el pulso que doce minutos de silencio.",
                     landry2014),
            Hallazgo(.aMedias, "62", "personas",
                     "Reportaron menos tensión y mejor ánimo después de una hora de meditación con cuencos, gongs y campanas. El estudio no tuvo grupo de comparación.",
                     goldsby2017),
            Hallazgo(.aMedias, "4", "estudios",
                     "Es todo lo que encontró una revisión sistemática, que concluyó que todavía no se pueden recomendar como terapia.",
                     stanhope2020),
        ],
    ]

    static let ojo: [String: [String]] = [
        "marea": [
            "Ni las notas de Marea ni la onda se han probado en un estudio: que guíen igual de bien es una apuesta de esta app.",
            "El ritmo que mejor funciona cambia un poco de una persona a otra.",
            "Si te mareas, vuelve a respirar normal.",
        ],
        "suspiro": [
            "Es un solo ensayo, hecho a distancia: el ánimo se midió con cuestionarios y el cuerpo con una pulsera.",
            "El estudio no fija segundos: los de esta app (2, 1 y 6) son una elección propia.",
            exclusionesBalban,
        ],
        "caja": [
            "Ningún grupo se quedó sin hacer nada: no se sabe cuánto de la mejora viene de la respiración.",
            "El ánimo mejoró algo más que con la meditación, pero la diferencia no llegó a ser significativa.",
            "El estudio no fija los 4 segundos: cada persona usó entre 3 y 10 según cuánto tardaba en vaciar los pulmones.",
            exclusionesBalban,
        ],
        "arroyo": [
            "Los estudios son muy distintos entre sí.",
        ],
        "mar": [soloNaturales],
        "lluvia": [soloNaturales],
        "aves": [
            "El experimento fue en línea y no tuvo un grupo en silencio.",
            "No cambió la memoria ni la atención.",
        ],
        "fogata": [
            "El estudio usó imagen y sonido juntos: el sonido solo no se probó.",
            "La diferencia en la presión de partida la deja anotada el propio autor como una duda.",
        ],
        "manto": [
            "Sirve para tapar: los estudios no lo prueban como calmante.",
            "Va bajo: no se recomienda pasar de 45 decibeles.",
        ],
        "rosa": [],
        "blanco": [],
        "alfa": [
            "Los ensayos son chicos y muy distintos entre sí, y no todos resultan.",
            "En el de 60 pacientes se comparó con no escuchar nada: no separa lo que hace el pulso de lo que hace ponerse audífonos y esperar.",
            "En el del 26 %, los pulsos iban dentro de una banda sonora y eran más lentos que los de Alfa.",
            "El ruido rosa de fondo es una elección de esta app.",
        ],
        "theta": [
            "En el estudio de las 21 personas el pulso no era de 6 por segundo: oscilaba entre 5,5 y 8,5, sobre acordes.",
            "El día de los pulsos partieron con el cuerpo más cerca del descanso, y la relajación se preguntó solo al final.",
            "Al terminar los 20 minutos ya no había diferencia en el ritmo cardíaco.",
        ],
        "pulso": [
            "Es un solo estudio, chico, con audífonos, a 60 decibeles y sin ruido debajo.",
            "Mientras escuchaban tenían una tarea: apretar una tecla cada vez que el tono cambiaba de dirección.",
            "Cada ritmo se comparó sin corregir por haber hecho varias comparaciones: el resultado es menos firme.",
            "No cambió la memoria ni la atención sostenida, y el ánimo casi no cambió.",
        ],
        "cuenco": [],
    ]

    /// Las dos mezclas que salen de estudios.
    static let mezclasEstudiadas: [MezclaEstudiada] = [
        MezclaEstudiada(sonidos: ["arroyo", "aves"],
                        nota: "El sonido natural del estudio era una fuente de agua con cantos de aves.",
                        estudio: alvarsson2010),
        MezclaEstudiada(sonidos: ["theta", "rosa"],
                        nota: "Los pulsos binaurales del estudio iban sobre ruido rosa.",
                        estudio: mcConnell2014),
    ]

    /// Lo que se sabe de mezclar, en corto.
    static let hallazgosMezclar: [Hallazgo] = [
        Hallazgo(.enContra, "22", "estudios",
                 "En un metaanálisis, los pulsos binaurales rindieron parecido con ruido debajo y sin él: el ruido no sumó ni restó.",
                 garciaArgibay2019),
        Hallazgo(.aMedias, "295", "personas",
                 "Con el canto de las aves, la ansiedad bajó tanto con muchas especies como con pocas; el ánimo decaído mejoró solo con muchas.",
                 stobbe2022),
        Hallazgo(.sinEstudios, "0", "estudios",
                 "Fuera de eso no encontramos ninguno que compare una mezcla con un sonido solo: mezclar es cuestión de gusto, y cada sonido conserva su propio respaldo."),
    ]

    /// Lo que se sabe de la onda, en corto: nada propio. Lo que dice de los estudios de Marea está en su ficha.
    static let hallazgoOnda = Hallazgo(.sinEstudios, "0", "estudios",
        "La onda es un dibujo de esta app: ningún estudio la ha probado. Dos de los estudios de la ficha de Marea guiaron la respiración con algo que se ve: un video y una barra en la pantalla.")

    /// Lo que se sabe de la maceta: nada directo, y dos cosas cercanas que explican cómo está hecha.
    static let hallazgosMaceta: [Hallazgo] = [
        Hallazgo(.sinEstudios, "0", "estudios",
                 "No encontramos ningún estudio de una planta que crezca con cada pausa. La maceta acompaña el hábito de forma simpática: no hace que una pausa calme más."),
        Hallazgo(.enContra, "38", "estudios",
                 "En un metaanálisis de apps para la depresión, las que traían elementos de juego, como puntos, niveles o barras de avance, no bajaron más los síntomas ni se siguieron usando más que las demás.",
                 six2021),
        Hallazgo(.aFavor, "7", "experimentos",
                 "Ver rota una racha de días seguidos quitó ganas de seguir, comparado con verla intacta. Fue en apps de ejercicio, idiomas y juegos, no de pausas. Por eso la maceta no cuenta días seguidos ni se marchita.",
                 silverman2023),
    ]

    /// Lo que respalda cada consejo de uso, en corto. Van en el mismo orden que `consejos`.
    static let hallazgosUso: [Hallazgo] = [
        Hallazgo(.aFavor, "43 a 65", "decibeles",
                 "Es lo que usaron los estudios que informan el volumen; los de tonos, entre 60 y 65. Si tienes que alzar la voz para hablar encima del sonido, está muy fuerte."),
        Hallazgo(.aFavor, "5 a 15", "minutos",
                 "Con sesiones así varios estudios vieron cambios; los de pulsos theta usaron 20 minutos o más. El estudio enlazado es de pausas cortas, de hasta 10 minutos: suben la energía y bajan el cansancio.",
                 albulescu2022),
        Hallazgo(.aFavor, "2", "minutos",
                 "En un estudio con música, una pausa de silencio de ese largo bajó el pulso, la presión y la ventilación por debajo del punto de partida. Por eso cada pausa termina en silencio, con un toque de cuenco que avisa.",
                 bernardi2006),
    ]
}
