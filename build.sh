#!/bin/bash
# Compila Soothe, la firma y la instala en /Applications.
#   ./build.sh            compila e instala
#   ./build.sh --local    compila y deja la app en .build/ sin instalar
set -e
cd "$(dirname "$0")"

sdk="$(herramientas/sdk.sh)"
objetivo="arm64-apple-macosx14.0"

# La versión y el identificador salen de Marca.swift: un solo lugar para cambiarlos.
version="$(sed -n 's/.*static let version = "\(.*\)".*/\1/p' Fuentes/Nucleo/Marca.swift)"
identificador="$(sed -n 's/.*static let bundleID = "\(.*\)".*/\1/p' Fuentes/Nucleo/Marca.swift)"
[ -n "$version" ] && [ -n "$identificador" ] || { echo "No pude leer la versión o el identificador de Marca.swift."; exit 1; }

app=".build/Soothe.app"
rm -rf "${app:?}"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/Sonidos"

echo "Compilando con $(basename "$sdk")…"
swiftc -swift-version 5 -O -parse-as-library -sdk "$sdk" -target "$objetivo" \
    Fuentes/Nucleo/*.swift Fuentes/App/*.swift \
    -o "$app/Contents/MacOS/Soothe"

echo "Dibujando el ícono…"
swiftc -swift-version 5 -sdk "$sdk" -target "$objetivo" \
    Fuentes/Nucleo/DibujoMarca.swift herramientas/icono/main.swift -o .build/icono
rm -rf .build/Soothe.iconset
./.build/icono .build/Soothe.iconset
iconutil -c icns .build/Soothe.iconset -o "$app/Contents/Resources/Soothe.icns"

# Las grabaciones y sus créditos. Se regeneran con herramientas/sonidos/preparar.sh.
cp Recursos/Sonidos/*.m4a Recursos/Sonidos/CREDITOS.md "$app/Contents/Resources/Sonidos/"

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Soothe</string>
    <key>CFBundleDisplayName</key><string>Soothe</string>
    <key>CFBundleExecutable</key><string>Soothe</string>
    <key>CFBundleIconFile</key><string>Soothe</string>
    <key>CFBundleIdentifier</key><string>$identificador</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>CFBundleDevelopmentRegion</key><string>es</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.healthcare-fitness</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST

# Firma local. Los atributos extendidos que deja el Finder o iCloud invalidan la firma: se limpian antes,
# y la firma se verifica; si algo falla, el script se detiene y lo dice.
firmar() {
    xattr -cr "$1"
    codesign --force --options runtime --sign - "$1"
    codesign --verify --strict "$1"
}
firmar "$app"
echo "Lista: $app"

if [ "$1" = "--local" ]; then exit 0; fi

destino="/Applications"
[ -w "$destino" ] || { echo "No puedo escribir en $destino. La app quedó en $app."; exit 1; }
pkill -x "Soothe" 2>/dev/null || true
rm -rf "${destino:?}/Soothe.app"
ditto "$app" "$destino/Soothe.app"
# Copiar puede traer atributos de vuelta: se firma y se verifica de nuevo en su lugar.
firmar "$destino/Soothe.app"
echo "Instalada en $destino/Soothe.app"
