#!/bin/bash
# Vuelve a dibujar las imágenes del README con la app compilada, para que muestren lo que la app hace hoy.
# Hay que correrlo cuando cambia el panel, la ventana de la Onda, la maceta o "La ciencia". Las deja en docs/img.
#   herramientas/imagenes.sh
set -e
cd "$(dirname "$0")/.."
sdk="$(herramientas/sdk.sh)"
app=".build/Soothe.app/Contents/MacOS/Soothe"
[ -x "$app" ] || ./build.sh --local
swiftc -swift-version 5 -O -sdk "$sdk" -target arm64-apple-macosx14.0 \
    herramientas/imagenes/main.swift -o .build/recortar
muestras="$(mktemp -d)"
trap 'rm -rf "$muestras"' EXIT
"$app" --dibujar "$muestras" > /dev/null
mkdir -p docs/img

# El panel con una pausa sonando, sobre gris y con su sombra.
cp "$muestras/portada.png" docs/img/panel.png

# La ventana de la Onda a lo largo de una respiración: la primera hilera de la muestra, al doble de tamaño.
./.build/recortar "$muestras/onda-ventanita-2x.png" docs/img/onda.png 2440 524

# El final de una pausa en esa ventana: la onda se vuelve suelo y sale la maceta. La primera hilera de su muestra.
./.build/recortar "$muestras/maceta-ventanita-2x.png" docs/img/maceta.png 2440 524

# La repisa con catorce macetas: la primera de su muestra, con el gris de alrededor.
./.build/recortar "$muestras/maceta-repisa-2x.png" docs/img/repisa.png 1080 618

# "La ciencia" abierta en la ficha de Marea, cortada entre dos resultados.
./.build/recortar "$muestras/ciencia-ventana-marea.png" docs/img/ciencia.png 1200 1322

ls -l docs/img
