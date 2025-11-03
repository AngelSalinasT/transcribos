#!/bin/bash

# Script para crear una aplicación .app de macOS desde el proyecto Swift
# Uso: ./scripts/build-app.sh

set -e

# Colores
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[✓]${NC} $1"
}

print_error() {
    echo -e "${RED}[✗]${NC} $1"
}

# Configuración
APP_NAME="estranscribe"
BUNDLE_ID="com.yourdomain.estranscribe"
VERSION="1.0.0"

# Directorios
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
UI_PATH="$PROJECT_ROOT/ui/mac/estranscribe-ui"
BUILD_DIR="$PROJECT_ROOT/.build-app"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"

print_info "Construyendo $APP_NAME.app..."
echo ""

# Limpiar build anterior si existe
if [ -d "$BUILD_DIR" ]; then
    rm -rf "$BUILD_DIR"
fi
mkdir -p "$BUILD_DIR"

# Compilar en modo release
print_info "Compilando en modo Release..."
cd "$PROJECT_ROOT"
swift build --package-path "$UI_PATH" -c release

print_success "Compilación completada"

# Crear estructura del bundle
print_info "Creando bundle de la aplicación..."
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Copiar ejecutable
EXECUTABLE_PATH="$UI_PATH/.build/release/estranscribe-ui"
if [ ! -f "$EXECUTABLE_PATH" ]; then
    print_error "No se encontró el ejecutable compilado"
    exit 1
fi

cp "$EXECUTABLE_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# Copiar icono si existe
ICON_PATH="$SCRIPT_DIR/AppIcon.icns"
if [ -f "$ICON_PATH" ]; then
    cp "$ICON_PATH" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
    print_success "Icono agregado"
fi

# Crear Info.plist
cat > "$APP_BUNDLE/Contents/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>es</string>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2025. All rights reserved.</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

print_success "Bundle creado exitosamente"

# Crear PkgInfo
echo "APPL????" > "$APP_BUNDLE/Contents/PkgInfo"

print_success "Aplicación lista: $APP_BUNDLE"
echo ""

# Preguntar si mover a Applications
echo "¿Deseas instalar la aplicación?"
echo "  1) Copiar a /Applications (requiere sudo)"
echo "  2) Copiar a ~/Applications"
echo "  3) Dejar en $BUILD_DIR"
echo ""
read -p "Selecciona una opción [1-3]: " option

case $option in
    1)
        print_info "Copiando a /Applications..."
        sudo cp -R "$APP_BUNDLE" /Applications/
        print_success "Aplicación instalada en /Applications/$APP_NAME.app"
        ;;
    2)
        mkdir -p ~/Applications
        print_info "Copiando a ~/Applications..."
        cp -R "$APP_BUNDLE" ~/Applications/
        print_success "Aplicación instalada en ~/Applications/$APP_NAME.app"
        ;;
    3)
        print_info "Aplicación disponible en: $APP_BUNDLE"
        ;;
    *)
        print_info "Aplicación disponible en: $APP_BUNDLE"
        ;;
esac

echo ""
print_success "¡Listo! Puedes abrir la aplicación desde el Finder o con:"
echo "  open '$APP_BUNDLE'"
