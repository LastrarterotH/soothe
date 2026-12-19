#!/bin/bash
# Pasa las grabaciones por el clasificador de sonidos de macOS, que corre en el equipo, y dice qué oye en cada una
# y si en algún momento aparece algo de personas o de máquinas. Es un primer filtro: no reemplaza al oído.
#   herramientas/escuchar.sh [archivos]      sin archivos, las grabaciones de Recursos/Sonidos
set -e
cd "$(dirname "$0")/.."
sdk="$(herramientas/sdk.sh)"
mkdir -p .build
swiftc -swift-version 5 -O -sdk "$sdk" -target arm64-apple-macosx14.0 herramientas/escuchar/main.swift -o .build/escuchar
if [ $# -eq 0 ]; then set -- Recursos/Sonidos/*.m4a; fi
./.build/escuchar "$@"
