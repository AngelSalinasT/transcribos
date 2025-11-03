#!/bin/bash

# Script de conveniencia para transcripción rápida
# Uso: ./scripts/transcribe.sh archivo.mp3 [modelo]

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

# Verificar argumentos
if [[ $# -lt 1 ]]; then
    echo "Uso: $0 <archivo_audio> [modelo]"
    echo ""
    echo "Ejemplos:"
    echo "  $0 recording.mp3"
    echo "  $0 podcast.m4a models/ggml-medium.bin"
    echo ""
    echo "Si no se especifica modelo, usa models/ggml-small.bin por defecto"
    exit 1
fi

INPUT_FILE="$1"
MODEL="${2:-models/ggml-small.bin}"

# Verificar que el archivo de entrada existe
if [[ ! -f "$INPUT_FILE" ]]; then
    print_error "Archivo no encontrado: $INPUT_FILE"
    exit 1
fi

# Verificar que el ejecutable existe
if [[ ! -f "build/estranscribe" ]]; then
    print_error "Ejecutable no encontrado. Ejecute primero: ./scripts/setup.sh"
    exit 1
fi

# Verificar que el modelo existe
if [[ ! -f "$MODEL" ]]; then
    print_error "Modelo no encontrado: $MODEL"
    print_info "Descarge modelos con: ./scripts/download_models.sh small"
    exit 1
fi

# Mostrar información
echo "🎙️  Transcripción rápida con estranscribe"
echo "========================================"
print_info "Archivo: $INPUT_FILE"
print_info "Modelo: $MODEL"
print_info "Idioma: Español (forzado)"

# Ejecutar transcripción
print_info "Iniciando transcripción..."
echo ""

./build/estranscribe \
    --in "$INPUT_FILE" \
    --model "$MODEL" \
    --lang es \
    --output-format srt,txt

# Los archivos se generan automáticamente en estructura organizada
echo ""
print_success "Transcripción completada"
print_info "Los archivos se guardaron en la estructura organizada:"
print_info "  - Transcripciones: transcripciones/año/mes/"
print_info "  - Audio original: transcripciones/archivos_originales/"

# Buscar archivos generados en la estructura organizada
CURRENT_YEAR=$(date +%Y)
CURRENT_MONTH_NUM=$(date +%m)

# Convertir número de mes a nombre en español
case $CURRENT_MONTH_NUM in
    01) CURRENT_MONTH="enero" ;;
    02) CURRENT_MONTH="febrero" ;;
    03) CURRENT_MONTH="marzo" ;;
    04) CURRENT_MONTH="abril" ;;
    05) CURRENT_MONTH="mayo" ;;
    06) CURRENT_MONTH="junio" ;;
    07) CURRENT_MONTH="julio" ;;
    08) CURRENT_MONTH="agosto" ;;
    09) CURRENT_MONTH="septiembre" ;;
    10) CURRENT_MONTH="octubre" ;;
    11) CURRENT_MONTH="noviembre" ;;
    12) CURRENT_MONTH="diciembre" ;;
esac

INPUT_BASE=$(basename "$INPUT_FILE" | sed 's/\.[^.]*$//')
TRANSCRIPTION_DIR="transcripciones/$CURRENT_YEAR/$CURRENT_MONTH"
TXT_FILE="$TRANSCRIPTION_DIR/${INPUT_BASE}.txt"
SRT_FILE="$TRANSCRIPTION_DIR/${INPUT_BASE}.srt"

# Mostrar preview del texto si existe y es corto
if [[ -f "$TXT_FILE" ]]; then
    txt_size=$(wc -c < "$TXT_FILE" 2>/dev/null || echo 0)
    if [[ $txt_size -lt 500 ]]; then
        echo ""
        print_info "Preview del texto:"
        echo "---"
        cat "$TXT_FILE"
        echo "---"
    fi
    
    print_success "Archivos disponibles en:"
    print_success "  - Texto: $TXT_FILE"
    if [[ -f "$SRT_FILE" ]]; then
        print_success "  - Subtítulos: $SRT_FILE"
    fi
else
    print_info "Busca los archivos en: $TRANSCRIPTION_DIR"
fi