#!/bin/bash
# Arma Recursos/Sonidos/*.m4a a partir de las grabaciones originales (la lista está en fuentes.tsv).
#   herramientas/sonidos/preparar.sh            todas
#   herramientas/sonidos/preparar.sh cuenco     solo las que se nombran
# Baja cada original a .build/sonidos/fuentes (si ya está, no lo vuelve a bajar), recorta el tramo elegido,
# lo lleva a 48 kHz estéreo, ajusta el nivel y lo codifica.
# Necesita ffmpeg (lee OGG y MP3) y afconvert (viene con macOS). Los .m4a que deja se guardan en el repositorio:
# solo hace falta correr esto para cambiar una grabación.
set -e
cd "$(dirname "$0")/../.."

command -v ffmpeg >/dev/null || { echo "Falta ffmpeg (brew install ffmpeg)."; exit 1; }
sdk="$(herramientas/sdk.sh)"
trabajo=".build/sonidos"
mkdir -p "$trabajo/fuentes" Recursos/Sonidos

swiftc -swift-version 5 -O -sdk "$sdk" -target arm64-apple-macosx14.0 \
    Fuentes/Nucleo/*.swift herramientas/sonidos/*.swift -o "$trabajo/sonidos"

while IFS=$'\t' read -r nombre modo inicio duracion altos objetivo tope codec extension direccion; do
    case "$nombre" in ''|\#*) continue ;; esac
    if [ $# -gt 0 ]; then
        pedida=no
        for cual in "$@"; do [ "$cual" = "$nombre" ] && pedida=si; done
        [ "$pedida" = si ] || continue
    fi
    original="$trabajo/fuentes/$nombre.$extension"
    if [ ! -s "$original" ]; then
        echo "Bajando $nombre…"
        curl -sS -L --fail --max-time 600 -A "Mozilla/5.0 (Macintosh) audio-fetch" -o "$original.parte" "$direccion"
        mv "$original.parte" "$original"
    fi
    echo "$nombre"
    filtros="aresample=48000:filter_size=64:cutoff=0.97"
    [ "$altos" != "0" ] && filtros="highpass=f=$altos:poles=2,$filtros"
    tramo=(-ss "$inicio")
    [ "$duracion" != "0" ] && tramo+=(-t "$duracion")
    ffmpeg -v error -y "${tramo[@]}" -i "$original" -af "$filtros" -ac 2 -c:a pcm_f32le "$trabajo/$nombre.crudo.wav" </dev/null
    if [ "$modo" = "bucle" ]; then
        "$trabajo/sonidos" bucle "$trabajo/$nombre.crudo.wav" "$trabajo/$nombre.wav" "$objetivo" "$tope"
    else
        "$trabajo/sonidos" golpe "$trabajo/$nombre.crudo.wav" "$trabajo/$nombre.wav" "$objetivo"
    fi
    if [ "$codec" = "alac" ]; then
        afconvert -f m4af -d alac "$trabajo/$nombre.wav" "Recursos/Sonidos/$nombre.m4a"
    else
        afconvert -f m4af -d aac -b 192000 -q 127 "$trabajo/$nombre.wav" "Recursos/Sonidos/$nombre.m4a"
    fi
done < herramientas/sonidos/fuentes.tsv

# Lo que de verdad va a sonar: cada archivo se decodifica y se vuelve a medir. Ningún pico debe llegar a 0 dBFS.
echo
echo "Ya codificados:"
mkdir -p "$trabajo/vuelta"
for archivo in Recursos/Sonidos/*.m4a; do
    nombre="$(basename "$archivo" .m4a)"
    afconvert -f WAVE -d LEF32 "$archivo" "$trabajo/vuelta/$nombre.wav"
done
"$trabajo/sonidos" medir "$trabajo"/vuelta/*.wav
echo
ls -l Recursos/Sonidos/*.m4a | awk '{printf "%8.1f MB  %s\n", $5 / 1048576, $9}'
