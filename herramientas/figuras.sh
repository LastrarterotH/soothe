#!/bin/bash
# Vuelve a medir lo que dibujan las figuras de "La ciencia" (siluetas de las grabaciones y espectro de los ruidos)
# y lo deja en Fuentes/Nucleo/FigurasMedidas.swift. Hay que correrlo cuando cambia una grabación o un ruido.
#   herramientas/figuras.sh
set -e
cd "$(dirname "$0")/.."
sdk="$(herramientas/sdk.sh)"
mkdir -p .build
# La primera vez el archivo de medidas no existe y el núcleo no compila sin él: se parte de uno vacío.
if [ ! -f Fuentes/Nucleo/FigurasMedidas.swift ]; then
    printf 'enum FigurasMedidas {\n    static let siluetas: [String: [UInt8]] = [:]\n    static let bandas: [String: [Double]] = [:]\n}\n' \
        > Fuentes/Nucleo/FigurasMedidas.swift
fi
swiftc -swift-version 5 -O -sdk "$sdk" -target arm64-apple-macosx14.0 \
    Fuentes/Nucleo/*.swift herramientas/figuras/main.swift -o .build/figuras
./.build/figuras
