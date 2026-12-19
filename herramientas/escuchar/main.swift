// Qué oye en cada grabación el clasificador de sonidos de macOS (SoundAnalysis). Corre en el equipo: nada sale a la red.
// Sirve para revisar una grabación sin escucharla entera: dice qué reconoce y si en algún momento aparece
// algo de personas o de máquinas (voces, pasos, motores, sirenas). No reemplaza al oído: es un primer filtro.
// Lo usa herramientas/escuchar.sh.
//
//   escuchar <archivo de audio> ...
import Foundation
import SoundAnalysis

/// Lo que no debería oírse en un sonido para calmar.
let ajenas: Set<String> = [
    // Personas
    "speech", "babble", "chatter", "whispering", "shout", "yell", "screaming", "children_shouting", "battle_cry",
    "laughter", "giggling", "chuckle_chortle", "belly_laugh", "snicker", "baby_laughter", "baby_crying", "crying_sobbing",
    "cough", "sneeze", "nose_blowing", "burp", "hiccup", "gasp", "singing", "choir_singing", "humming", "whistling", "rapping",
    "crowd", "cheering", "applause", "clapping", "booing", "person_walking", "person_running", "person_shuffling",
    // Vehículos y motores
    "engine", "engine_idling", "engine_starting", "engine_accelerating_revving", "engine_knocking", "car_passing_by", "car_horn",
    "traffic_noise", "truck", "bus", "motorcycle", "race_car", "vehicle_skidding", "aircraft", "airplane", "helicopter",
    "train", "train_horn", "train_whistle", "train_wheels_squealing", "rail_transport", "railroad_car", "subway_metro",
    "motorboat_speedboat", "boat_water_vehicle", "foghorn", "air_horn",
    // Alarmas y aparatos
    "siren", "police_siren", "ambulance_siren", "fire_engine_siren", "emergency_vehicle", "civil_defense_siren", "smoke_detector",
    "alarm_clock", "reverse_beeps", "telephone", "telephone_bell_ringing", "ringtone", "lawn_mower", "chainsaw", "power_tool",
    "drill", "hedge_trimmer", "air_conditioner", "mechanical_fan", "vacuum_cleaner", "door_slam", "door_bell", "dog_bark",
]
/// Confianza desde la que una etiqueta ajena se informa.
let pisoAjenas = 0.2

final class Oyente: NSObject, SNResultsObserving {
    var ventanas = 0
    var primeras: [String: Int] = [:]
    var maximas: [String: (confianza: Double, segundo: Double)] = [:]
    var falla: Error?

    func request(_ request: SNRequest, didProduce result: SNResult) {
        guard let r = result as? SNClassificationResult else { return }
        ventanas += 1
        if let p = r.classifications.first { primeras[p.identifier, default: 0] += 1 }
        for c in r.classifications where c.confidence > (maximas[c.identifier]?.confianza ?? 0) {
            maximas[c.identifier] = (c.confidence, r.timeRange.start.seconds)
        }
    }

    func request(_ request: SNRequest, didFailWithError error: Error) { falla = error }
    func requestDidComplete(_ request: SNRequest) {}
}

setvbuf(stdout, nil, _IOLBF, 0)
let rutas = Array(CommandLine.arguments.dropFirst())
guard !rutas.isEmpty else {
    FileHandle.standardError.write(Data("uso: escuchar <archivo de audio> ...\n".utf8))
    exit(64)
}
var conAjenas = 0, sinLeer = 0
for ruta in rutas {
    let url = URL(fileURLWithPath: ruta)
    let oyente = Oyente()
    do {
        let analizador = try SNAudioFileAnalyzer(url: url)
        let pedido = try SNClassifySoundRequest(classifierIdentifier: .version1)
        pedido.overlapFactor = 0.5
        try analizador.add(pedido, withObserver: oyente)
        analizador.analyze()
        if let falla = oyente.falla { throw falla }
    } catch {
        print("\n\(url.lastPathComponent): no pude analizarlo (\(error.localizedDescription))")
        sinLeer += 1
        continue
    }
    let n = max(1, oyente.ventanas)
    let principales = oyente.primeras.filter { 100 * $0.value >= n }.sorted { $0.value > $1.value }.prefix(3)
        .map { "\($0.key) (\(100 * $0.value / n) %)" }.joined(separator: ", ")
    let tambien = oyente.maximas.filter { $0.value.confianza >= 0.3 && oyente.primeras[$0.key] == nil && !ajenas.contains($0.key) }
        .sorted { $0.value.confianza > $1.value.confianza }.prefix(8)
        .map { String(format: "%@ %.2f", $0.key, $0.value.confianza) }.joined(separator: ", ")
    let raras = oyente.maximas.filter { ajenas.contains($0.key) && $0.value.confianza >= pisoAjenas }
        .sorted { $0.value.confianza > $1.value.confianza }
    print("\n\(url.lastPathComponent): \(oyente.ventanas) ventanas de 3 s")
    print("  se oye sobre todo: \(principales)")
    if !tambien.isEmpty { print("  también, por momentos: \(tambien)") }
    if raras.isEmpty {
        print("  de personas o máquinas: nada")
    } else {
        conAjenas += 1
        print("  de personas o máquinas: " + raras.map { String(format: "%@ %.2f a los %.0f s", $0.key, $0.value.confianza, $0.value.segundo) }
            .joined(separator: ", "))
    }
}
if sinLeer > 0 { print("\nNo pude analizar \(sinLeer).") }
print(conAjenas == 0 ? "\nEn las que analicé no hay nada de personas ni de máquinas."
                     : "\nHay \(conAjenas) para escuchar con atención en los segundos que se indican.")
exit(sinLeer == 0 ? 0 : 1)
