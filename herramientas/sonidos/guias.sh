#!/bin/bash
# Arma las guías de respirar (Recursos/Sonidos/guia-*.m4a): las notas de cada `Guia` de Fuentes/Nucleo/Guia.swift,
# tocadas con el vibráfono del banco de sonidos MuseScore General.
#   herramientas/sonidos/guias.sh
# Escribe la partitura de cada guía, FluidSynth la toca, se cortan los dos primeros ciclos (el que parte del
# silencio y el que se repite), se nivelan y se guardan sin pérdida.
# Necesita FluidSynth (brew install fluid-synth; probado con la versión 2.6.1) y afconvert (viene con macOS).
# El banco MuseScore_General.sf2 (215 MB, licencia MIT) se baja a .build/sonidos/fuentes si no está ahí;
# con SOOTHE_SF2=/ruta/al/banco.sf2 se usa uno que ya esté en el equipo.
# Los .m4a que deja se guardan en el repositorio: solo hace falta correr esto para cambiar las notas.
set -e
cd "$(dirname "$0")/../.."

fluidsynth="$(command -v fluidsynth || true)"
[ -n "$fluidsynth" ] || { echo "Falta FluidSynth (brew install fluid-synth)."; exit 1; }
sdk="$(herramientas/sdk.sh)"
trabajo=".build/sonidos"
mkdir -p "$trabajo/fuentes" "$trabajo/guia" "$trabajo/vuelta" Recursos/Sonidos

# El banco, versión 0.2. Es el que se usó para medir cuánto desafina cada nota del vibráfono (está en guias.swift):
# con otro archivo las notas quedarían corridas, así que se comprueba su huella.
huella="ee51d2c4b1525e70f19a45909c4fd7a2e26d91d115fa89dbf5a6bc413d8b9bf3"
banco="${SOOTHE_SF2:-$trabajo/fuentes/MuseScore_General.sf2}"
if [ ! -s "$banco" ]; then
    echo "Bajando MuseScore_General.sf2 (215 MB)…"
    curl -sS -L --fail --max-time 1800 -A "Mozilla/5.0 (Macintosh) audio-fetch" -o "$banco.parte" \
        "https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/MuseScore_General.sf2"
    mv "$banco.parte" "$banco"
fi
leida="$(shasum -a 256 "$banco" | cut -d' ' -f1)"
[ "$leida" = "$huella" ] || { echo "$banco no es MuseScore_General.sf2 versión 0.2 (su huella es $leida)."; exit 1; }

swiftc -swift-version 5 -O -sdk "$sdk" -target arm64-apple-macosx14.0 \
    Fuentes/Nucleo/*.swift herramientas/sonidos/*.swift -o "$trabajo/sonidos"

rm -f "$trabajo"/guia/*
echo "Partituras:"
"$trabajo/sonidos" partituras "$trabajo/guia"

echo "Tocando con $("$fluidsynth" --version | head -1)…"
for partitura in "$trabajo"/guia/*.mid; do
    nombre="$(basename "$partitura" .mid)"
    # Sin coro y con la reverberación de una sala mediana, que une cada nota con la siguiente.
    # Sale a 48 kHz y 24 bits, sin subir ni bajar el nivel: eso se hace después.
    "$fluidsynth" -n -i -q -F "$trabajo/guia/$nombre.render.wav" -T wav -O s24 -r 48000 -g 1.0 \
        -o synth.chorus.active=0 -o synth.reverb.active=1 -o synth.reverb.room-size=0.6 \
        -o synth.reverb.damp=0.4 -o synth.reverb.level=0.6 -o synth.reverb.width=1 \
        "$banco" "$partitura" </dev/null
done

echo "Cortando los dos ciclos de cada una:"
"$trabajo/sonidos" guias "$trabajo/guia"
for partitura in "$trabajo"/guia/*.mid; do
    nombre="$(basename "$partitura" .mid)"
    # Sin pérdida: cada cuadro tiene que quedar en su lugar para que el ciclo se repita sin costura.
    afconvert -f m4af -d alac "$trabajo/guia/$nombre.wav" "Recursos/Sonidos/$nombre.m4a"
done

# Lo que de verdad va a sonar: cada archivo se decodifica y se vuelve a medir.
echo
echo "Ya codificadas:"
for partitura in "$trabajo"/guia/*.mid; do
    nombre="$(basename "$partitura" .mid)"
    afconvert -f WAVE -d LEI16 "Recursos/Sonidos/$nombre.m4a" "$trabajo/vuelta/$nombre.wav"
    "$trabajo/sonidos" medir "$trabajo/vuelta/$nombre.wav"
done
echo
ls -l Recursos/Sonidos/guia-*.m4a | awk '{printf "%8.1f MB  %s\n", $5 / 1048576, $9}'
