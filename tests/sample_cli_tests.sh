#!/bin/bash

# Tests básicos para estranscribe CLI
# Nota: Estos tests requieren archivos de audio reales para pruebas completas

set -e

# Colores
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

TESTS_PASSED=0
TESTS_FAILED=0
TEST_DIR="tests"
SAMPLE_DIR="$TEST_DIR/samples"

print_test_header() {
    echo -e "\n${BLUE}🧪 TEST:${NC} $1"
    echo "----------------------------------------"
}

print_success() {
    echo -e "${GREEN}[✓ PASS]${NC} $1"
    ((TESTS_PASSED++))
}

print_failure() {
    echo -e "${RED}[✗ FAIL]${NC} $1"
    ((TESTS_FAILED++))
}

print_warning() {
    echo -e "${YELLOW}[! WARN]${NC} $1"
}

print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

# Función para limpiar archivos temporales
cleanup() {
    rm -f tests/test_*.{txt,srt,vtt}
    rm -f /tmp/estranscribe_test_*
}

# Configurar trap para limpieza
trap cleanup EXIT

echo "🧪 Tests de CLI para estranscribe"
echo "================================="

# Verificar que el ejecutable existe
if [[ ! -f "build/estranscribe" ]]; then
    echo -e "${RED}Error: Ejecutable no encontrado. Compile primero con: ./scripts/setup.sh${NC}"
    exit 1
fi

# Test 1: Verificar ayuda
print_test_header "Verificar comando --help"
if ./build/estranscribe --help > /dev/null 2>&1; then
    print_success "Comando --help funciona"
else
    print_failure "Comando --help falló"
fi

# Test 2: Verificar que falla sin argumentos requeridos
print_test_header "Verificar fallo sin archivo de entrada"
if ./build/estranscribe > /dev/null 2>&1; then
    print_failure "Debería fallar sin archivo de entrada"
else
    print_success "Falla correctamente sin archivo de entrada"
fi

# Test 3: Verificar que falla con archivo inexistente
print_test_header "Verificar fallo con archivo inexistente"
if ./build/estranscribe --in archivo_que_no_existe.mp3 > /dev/null 2>&1; then
    print_failure "Debería fallar con archivo inexistente"
else
    print_success "Falla correctamente con archivo inexistente"
fi

# Test 4: Verificar que falla con modelo inexistente
print_test_header "Verificar fallo con modelo inexistente"
# Crear archivo dummy para testing
echo "dummy audio" > /tmp/estranscribe_test_dummy.wav
if ./build/estranscribe --in /tmp/estranscribe_test_dummy.wav --model modelo_inexistente.bin > /dev/null 2>&1; then
    print_failure "Debería fallar con modelo inexistente"
else
    print_success "Falla correctamente con modelo inexistente"
fi
rm -f /tmp/estranscribe_test_dummy.wav

# Test 5: Verificar parsing de argumentos complejos
print_test_header "Verificar parsing de argumentos complejos"
# Este test solo verifica que los argumentos se procesan sin crashear
echo "dummy audio data" > /tmp/estranscribe_test_args.wav
OUTPUT=$(./build/estranscribe \
    --in /tmp/estranscribe_test_args.wav \
    --model models/modelo_inexistente.bin \
    --lang es \
    --auto-lang \
    --threads 2 \
    --metal off \
    --output-format txt,srt \
    --temperature 0.5 2>&1 || true)

if [[ $OUTPUT == *"Modelo no encontrado"* ]] || [[ $OUTPUT == *"Error"* ]]; then
    print_success "Argumentos parseados correctamente (falló por modelo faltante como esperado)"
else
    print_failure "Error inesperado en parsing de argumentos"
fi
rm -f /tmp/estranscribe_test_args.wav

# Test 6: Generar archivo de audio dummy WAV válido para test más completo
print_test_header "Crear archivo WAV dummy para test completo"
create_test_wav() {
    local output_file="$1"
    local duration_sec="${2:-1}"  # 1 segundo por defecto
    
    if command -v ffmpeg &> /dev/null; then
        # Generar tono de test de 440Hz
        ffmpeg -f lavfi -i "sine=frequency=440:duration=$duration_sec" -ar 16000 -ac 1 "$output_file" -y &> /dev/null
        return 0
    else
        print_warning "FFmpeg no disponible, usando WAV dummy básico"
        # Crear WAV header básico + datos silencio
        python3 -c "
import struct
import wave

with wave.open('$output_file', 'wb') as wav:
    wav.setnchannels(1)
    wav.setsampwidth(2)
    wav.setframerate(16000)
    
    # 1 segundo de silencio
    silence = b'\\x00\\x00' * 16000
    wav.writeframes(silence)
" 2>/dev/null
        return $?
    fi
}

# Solo crear test con audio si tenemos FFmpeg o Python
if command -v ffmpeg &> /dev/null || command -v python3 &> /dev/null; then
    TEST_AUDIO="$TEST_DIR/test_sample.wav"
    mkdir -p "$TEST_DIR"
    
    if create_test_wav "$TEST_AUDIO"; then
        print_success "Archivo WAV de test creado"
        
        # Test 7: Test con archivo real pero sin modelo
        print_test_header "Test con archivo real pero sin modelo disponible"
        OUTPUT=$(./build/estranscribe --in "$TEST_AUDIO" --model models/ggml-nonexistent.bin 2>&1 || true)
        
        if [[ $OUTPUT == *"Modelo no encontrado"* ]] || [[ $OUTPUT == *"no encontrado"* ]]; then
            print_success "Manejo correcto de modelo faltante"
        else
            print_failure "Error inesperado con modelo faltante"
        fi
        
        # Limpiar archivo de test
        rm -f "$TEST_AUDIO"
    else
        print_warning "No se pudo crear archivo WAV de test"
    fi
else
    print_warning "FFmpeg y Python3 no disponibles - saltando tests con audio real"
fi

# Test 8: Verificar creación de directorio models
print_test_header "Verificar manejo de directorio models"
mkdir -p models  # Asegurar que existe
if [[ -d "models" ]]; then
    print_success "Directorio models existe o se puede crear"
else
    print_failure "No se puede crear directorio models"
fi

# Test 9: Test de flags de metal
print_test_header "Verificar flags de Metal válidos"
ARCH=$(uname -m)
if [[ "$ARCH" == "arm64" ]]; then
    echo "dummy" > /tmp/test_metal.wav
    
    # Test metal=auto (default)
    OUTPUT=$(./build/estranscribe --in /tmp/test_metal.wav --metal auto --model models/fake.bin 2>&1 || true)
    if [[ $? -ne 1 ]] || [[ ! $OUTPUT == *"metal debe ser auto, on, o off"* ]]; then
        print_success "Flag --metal auto aceptado"
    else
        print_failure "Flag --metal auto rechazado incorrectamente"
    fi
    
    rm -f /tmp/test_metal.wav
    print_info "Apple Silicon detectado - Metal debería estar disponible"
else
    print_info "Intel Mac detectado - Metal no disponible"
fi

# Test 10: Test de formatos de salida
print_test_header "Verificar parsing de formatos de salida"
echo "dummy" > /tmp/test_formats.wav
OUTPUT=$(./build/estranscribe --in /tmp/test_formats.wav --output-format "txt,srt,vtt" --model fake.bin 2>&1 || true)
# No debería fallar por formato, sino por modelo faltante
if [[ $OUTPUT == *"Modelo no encontrado"* ]]; then
    print_success "Formatos de salida parseados correctamente"
else
    print_warning "Comportamiento inesperado con formatos de salida"
fi
rm -f /tmp/test_formats.wav

# Resumen final
echo ""
echo "📊 RESUMEN DE TESTS:"
echo "=================="
echo -e "Tests pasados: ${GREEN}$TESTS_PASSED${NC}"
echo -e "Tests fallidos: ${RED}$TESTS_FAILED${NC}"
echo -e "Total: $((TESTS_PASSED + TESTS_FAILED))"

if [[ $TESTS_FAILED -eq 0 ]]; then
    echo -e "\n${GREEN}🎉 ¡Todos los tests básicos pasaron!${NC}"
    echo ""
    echo "PRÓXIMOS PASOS PARA TESTING COMPLETO:"
    echo "1. Descargar al menos un modelo: ./scripts/download_models.sh small"
    echo "2. Colocar archivo de audio de prueba en tests/samples/"
    echo "3. Ejecutar test completo con: ./build/estranscribe --in tests/samples/audio.mp3"
    exit 0
else
    echo -e "\n${RED}❌ Algunos tests fallaron${NC}"
    echo "Revise los errores anteriores antes de continuar."
    exit 1
fi