#!/bin/bash
# Ensayo en vivo y en silencio: comprueba en este Mac que el motor de sonido de la app enciende, que cada calma
# llega a sonar, que una pausa completa hace lo que debe (empezar, cambiar, terminar con su cuenco, parar) y que la
# Onda sigue a lo que sale del mezclador. La salida va muda: no se oye nada. Dura cerca de dos minutos.
#   herramientas/ensayo.sh [carpeta de sonidos]
# Sin carpeta usa Recursos/Sonidos. Para ensayar con los sonidos de la app instalada:
#   herramientas/ensayo.sh /Applications/Soothe.app/Contents/Resources/Sonidos
set -e
cd "$(dirname "$0")/.."
sdk="$(herramientas/sdk.sh)"
mkdir -p .build
swiftc -swift-version 5 -O -sdk "$sdk" -target arm64-apple-macosx14.0 \
    Fuentes/Nucleo/*.swift Fuentes/App/MotorSonido.swift Fuentes/App/ModeloApp.swift Fuentes/App/EnteOnda.swift herramientas/ensayo/main.swift -o .build/ensayo
./.build/ensayo "$@"
