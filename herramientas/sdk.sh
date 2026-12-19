#!/bin/bash
# Imprime la ruta de un SDK de macOS que sirva con el compilador instalado.
# El SDK más nuevo de las Command Line Tools puede ser más reciente que el compilador:
# se prueba del más nuevo al más viejo hasta encontrar uno que compile.
for candidato in MacOSX26.5.sdk MacOSX26.sdk MacOSX15.4.sdk MacOSX15.sdk MacOSX.sdk; do
    ruta="/Library/Developer/CommandLineTools/SDKs/$candidato"
    if [ -d "$ruta" ] && echo 'print(1)' | swiftc -sdk "$ruta" -typecheck - >/dev/null 2>&1; then
        echo "$ruta"; exit 0
    fi
done
echo "No encontré un SDK de macOS compatible con este compilador." >&2
exit 1
