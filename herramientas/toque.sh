#!/bin/bash
# Ensayo de toque: compila la app y le pide que abra su panel, la bienvenida y "La ciencia" de verdad, a la vista,
# y que le pregunte al sistema, punto por punto, si un clic ahí le llegaría a esa ventana. Existe porque en macOS 27
# un clic sobre el resalte de un sonido se iba a la app de atrás y el panel se cerraba solo. Las ventanas se ven unos
# segundos; el mouse no se mueve, no se hace clic, no se oye nada y no se guarda nada. Conviene no tocar el equipo
# mientras corre: si algo tapa la pantalla (Mission Control, un cambio de escritorio), repite la pasada.
#   herramientas/toque.sh                    cada 2 pt, unos 20 segundos
#   herramientas/toque.sh --fino             punto por punto, cerca de un minuto y medio
#   herramientas/toque.sh carpeta [--fino]   además deja en la carpeta un mapa de cada medición (en rojo, lo que se pierde)
set -e
cd "$(dirname "$0")/.."
./build.sh --local > /dev/null
./.build/Soothe.app/Contents/MacOS/Soothe --toque "$@"
