#!/bin/bash
# Mide las voces sintetizadas. Con una carpeta como argumento, además deja un WAV de cada una.
#   herramientas/medir.sh [carpeta]
set -e
cd "$(dirname "$0")/.."
sdk="$(herramientas/sdk.sh)"
mkdir -p .build
swiftc -swift-version 5 -O -sdk "$sdk" -target arm64-apple-macosx14.0 \
    Fuentes/Nucleo/*.swift herramientas/medir/main.swift -o .build/medir
./.build/medir "$@"
