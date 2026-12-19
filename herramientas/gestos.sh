#!/bin/bash
# Ensayo de los gestos del tablero: compila la app y le pide que se mande a sí misma clics y cables sobre su panel
# (clic para conectar y sacar, cable entre filas, cable al botón, todo eso con una pausa en curso) y que compruebe
# qué quedó conectado. También ensaya la maceta con pausas completas (el reloj se adelanta). La ventana no se ve, el mouse
# no se mueve, no se oye nada y no se guarda nada. Dura cerca de dos minutos.
#   herramientas/gestos.sh
set -e
cd "$(dirname "$0")/.."
./build.sh --local > /dev/null
./.build/Soothe.app/Contents/MacOS/Soothe --gestos
