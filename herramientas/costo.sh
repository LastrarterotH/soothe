#!/bin/bash
# Costo de la Onda: compila la app y le pide que ponga su ícono y su ventanita de verdad, con una pausa muda, y que
# mida cuánto procesador gasta en silencio, con el ícono quieto, con el ícono en movimiento y con la ventanita.
# Se ven el ícono y la ventanita cerca de 40 segundos; no se oye nada y no se guarda nada. Conviene no tocar el
# equipo mientras corre: lo que gastan los procesos del sistema incluye todo lo demás que pase en la pantalla.
#   herramientas/costo.sh [segundos por tramo]      por defecto, 8
set -e
cd "$(dirname "$0")/.."
./build.sh --local > /dev/null
./.build/Soothe.app/Contents/MacOS/Soothe --costo "$@"
