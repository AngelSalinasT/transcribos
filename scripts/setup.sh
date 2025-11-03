#!/bin/bash

set -e  # Salir en caso de error

echo "🚀 Configurando estranscribe - Transcripción con Whisper.cpp"
echo "============================================================"

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[✓]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[!]${NC} $1"
}

print_error() {
    echo -e "${RED}[✗]${NC} $1"
}

# Verificar que estamos en el directorio correcto
if [[ ! -f "CMakeLists.txt" ]] || [[ ! -d "src" ]]; then
    print_error "Ejecute este script desde la raíz del proyecto estranscribe"
    exit 1
fi

# 1. Verificar/instalar Homebrew
print_status "Verificando Homebrew..."
if ! command -v brew &> /dev/null; then
    print_warning "Homebrew no encontrado. Instalando..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
else
    print_success "Homebrew disponible"
fi

# 2. Verificar/instalar dependencias
print_status "Verificando dependencias..."

dependencies=("cmake" "ffmpeg" "git")
missing_deps=()

for dep in "${dependencies[@]}"; do
    if ! command -v "$dep" &> /dev/null; then
        missing_deps+=("$dep")
    else
        print_success "$dep disponible"
    fi
done

if [[ ${#missing_deps[@]} -gt 0 ]]; then
    print_status "Instalando dependencias faltantes: ${missing_deps[*]}"
    brew install "${missing_deps[@]}"
else
    print_success "Todas las dependencias están disponibles"
fi

# 3. Verificar arquitectura y Metal
print_status "Verificando compatibilidad del sistema..."
ARCH=$(uname -m)
if [[ "$ARCH" == "arm64" ]]; then
    print_success "Apple Silicon detectado - Metal será habilitado"
elif [[ "$ARCH" == "x86_64" ]]; then
    print_warning "Intel Mac detectado - Metal no será habilitado"
else
    print_warning "Arquitectura desconocida: $ARCH"
fi

# 4. Inicializar submódulo whisper.cpp
print_status "Configurando submódulo whisper.cpp..."

if [[ ! -d "third_party/whisper.cpp/.git" ]]; then
    print_status "Inicializando submódulo whisper.cpp..."
    git submodule add https://github.com/ggerganov/whisper.cpp.git third_party/whisper.cpp 2>/dev/null || true
    git submodule update --init --recursive
else
    print_success "Submódulo whisper.cpp ya configurado"
    print_status "Actualizando submódulo..."
    git submodule update --recursive --remote
fi

# Verificar que whisper.cpp se descargó correctamente
if [[ ! -f "third_party/whisper.cpp/CMakeLists.txt" ]]; then
    print_error "Error: No se pudo configurar whisper.cpp"
    print_error "Intente manualmente: git submodule update --init --recursive"
    exit 1
fi

print_success "whisper.cpp configurado correctamente"

# 5. Crear directorio build
print_status "Preparando directorio de compilación..."
mkdir -p build
cd build

# 6. Configurar con CMake
print_status "Configurando proyecto con CMake..."
cmake .. -DCMAKE_BUILD_TYPE=Release

if [[ $? -ne 0 ]]; then
    print_error "Error en la configuración de CMake"
    exit 1
fi

print_success "Configuración completada"

# 7. Compilar proyecto
print_status "Compilando estranscribe..."
make -j$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)

if [[ $? -ne 0 ]]; then
    print_error "Error durante la compilación"
    exit 1
fi

print_success "Compilación completada"

# Volver al directorio raíz
cd ..

# 8. Verificar ejecutable
if [[ -f "build/estranscribe" ]]; then
    print_success "Ejecutable creado: build/estranscribe"
else
    print_error "Error: No se encontró el ejecutable"
    exit 1
fi

# 9. Probar funcionalidad básica
print_status "Probando funcionalidad básica..."
if ./build/estranscribe --help > /dev/null 2>&1; then
    print_success "estranscribe funciona correctamente"
else
    print_error "Error: estranscribe no responde correctamente"
    exit 1
fi

# 10. Sugerir descarga de modelos
echo ""
print_success "¡Configuración completada exitosamente!"
echo ""
print_warning "PRÓXIMOS PASOS:"
echo "1. Descargar modelos Whisper:"
echo "   ./scripts/download_models.sh small"
echo ""
echo "2. Probar transcripción:"
echo "   ./build/estranscribe --in su_audio.mp3"
echo ""
echo "3. Ver todas las opciones:"
echo "   ./build/estranscribe --help"
echo ""

# Mostrar información del sistema
echo "📊 INFORMACIÓN DEL SISTEMA:"
echo "   Arquitectura: $ARCH"
echo "   Hilos disponibles: $(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 'desconocido')"
echo "   CMAKE: $(cmake --version | head -n1)"
echo "   FFmpeg: $(ffmpeg -version 2>/dev/null | head -n1 | cut -d' ' -f1-3 || echo 'Error obteniendo versión')"

print_success "Setup completado - ¡Listo para transcribir!"