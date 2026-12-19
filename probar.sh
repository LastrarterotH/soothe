#!/bin/bash
# Compila y corre las pruebas de Soothe. No usa Xcode ni dependencias.
#   ./probar.sh             las pruebas
#   ./probar.sh --hilos     las mismas, con el detector de carreras entre hilos
#   ./probar.sh --memoria   las mismas, con el detector de errores de memoria
# Las pruebas cubren el núcleo (la lógica y el sonido); la interfaz se revisa con las muestras:
#   .build/Soothe.app/Contents/MacOS/Soothe --dibujar .build/muestras
set -euo pipefail
cd "$(dirname "$0")"

sdk="$(herramientas/sdk.sh)"
mkdir -p .build

# Con --hilos o --memoria, las mismas pruebas corren bajo el detector de carreras entre hilos o el de errores
# de memoria. Tardan varias veces más. Cualquier aviso del detector cuenta como falla.
extra=""
salida=".build/pruebas"
case "${1:-}" in
    "") ;;
    --hilos) extra="-g -sanitize=thread"; salida=".build/pruebas-hilos" ;;
    --memoria) extra="-g -sanitize=address"; salida=".build/pruebas-memoria" ;;
    *) echo "Uso: ./probar.sh [--hilos | --memoria]"; exit 64 ;;
esac

# shellcheck disable=SC2086
swiftc -swift-version 5 -O $extra -sdk "$sdk" -target arm64-apple-macosx14.0 \
    Fuentes/Nucleo/*.swift Pruebas/*.swift -o "$salida"

if [ -z "$extra" ]; then
    "$salida"
else
    registro="$salida.txt"
    estado=0
    TSAN_OPTIONS="halt_on_error=0" "$salida" > "$registro" 2>&1 || estado=$?
    grep -v "^  ok" "$registro" | grep -v "^$" | tail -40
    if grep -q "WARNING: ThreadSanitizer\|ERROR: AddressSanitizer" "$registro" || [ "$estado" -ne 0 ]; then
        echo "El detector encontró algo o falló una prueba. El registro completo está en $registro"
        exit 1
    fi
    echo "Sin avisos del detector."
fi
