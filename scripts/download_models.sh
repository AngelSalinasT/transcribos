#!/bin/bash

# Asegurar que usamos bash con arrays asociativos
if [ -z "$BASH_VERSION" ]; then
    exec /bin/bash "$0" "$@"
fi

set -e

echo "📥 Descargador de modelos Whisper para estranscribe"
echo "=================================================="

# Colores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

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

# URLs base para modelos
WHISPER_BASE_URL="https://huggingface.co/ggerganov/whisper.cpp/resolve/main"

# Definir modelos disponibles con metadatos
declare -A MODELS
MODELS[tiny]="ggml-tiny.bin|39MB|~32x realtime|Muy rápido, calidad básica"
MODELS[tiny-q5_1]="ggml-tiny-q5_1.bin|31MB|~32x realtime|Tiny cuantizado, balance velocidad/calidad"
MODELS[base]="ggml-base.bin|147MB|~16x realtime|Rápido, calidad decente"
MODELS[base-q5_1]="ggml-base-q5_1.bin|99MB|~16x realtime|Base cuantizado, buen balance"
MODELS[small]="ggml-small.bin|488MB|~6x realtime|Equilibrado - RECOMENDADO"
MODELS[small-q5_1]="ggml-small-q5_1.bin|182MB|~6x realtime|Small cuantizado - MUY RECOMENDADO"
MODELS[medium]="ggml-medium.bin|1.5GB|~2x realtime|Alta calidad, lento"
MODELS[medium-q5_0]="ggml-medium-q5_0.bin|540MB|~2x realtime|Medium cuantizado, buena calidad"
MODELS[large-v1]="ggml-large-v1.bin|2.9GB|~1x realtime|Máxima calidad v1, muy lento"
MODELS[large-v2]="ggml-large-v2.bin|2.9GB|~1x realtime|Máxima calidad v2, muy lento"
MODELS[large-v3]="ggml-large-v3.bin|2.9GB|~1x realtime|Máxima calidad v3, muy lento"

show_usage() {
    echo "Uso: $0 <modelo> [modelo2] [...]"
    echo ""
    echo "Modelos disponibles:"
    echo "==================="
    for model in tiny tiny-q5_1 base base-q5_1 small small-q5_1 medium medium-q5_0 large-v1 large-v2 large-v3; do
        IFS='|' read -r filename size speed desc <<< "${MODELS[$model]}"
        printf "  %-12s %s (%s, %s)\n" "$model" "$desc" "$size" "$speed"
    done
    echo ""
    echo "Ejemplos:"
    echo "  $0 small              # Descargar modelo small (recomendado)"
    echo "  $0 small-q5_1         # Descargar modelo small cuantizado"
    echo "  $0 small medium       # Descargar múltiples modelos"
    echo "  $0 all                # Descargar todos los modelos (no recomendado)"
    echo ""
    echo "💡 RECOMENDACIONES:"
    echo "   - Para uso general: small o small-q5_1"
    echo "   - Para transcripción rápida: base o base-q5_1"  
    echo "   - Para máxima calidad: medium o medium-q5_0"
    echo "   - Modelos cuantizados (*-q5_1, *-q5_0) son más pequeños con calidad similar"
}

download_model() {
    local model_key="$1"
    
    if [[ -z "${MODELS[$model_key]}" ]]; then
        print_error "Modelo desconocido: $model_key"
        return 1
    fi
    
    IFS='|' read -r filename size speed desc <<< "${MODELS[$model_key]}"
    local url="$WHISPER_BASE_URL/$filename"
    local output_path="models/$filename"
    
    # Crear directorio si no existe
    mkdir -p models
    
    # Verificar si ya existe
    if [[ -f "$output_path" ]]; then
        print_warning "Modelo $model_key ya existe: $output_path"
        return 0
    fi
    
    print_status "Descargando $model_key ($desc, $size)..."
    print_status "URL: $url"
    
    # Descargar con curl, mostrando progreso
    if command -v curl &> /dev/null; then
        if curl -L --progress-bar -o "$output_path" "$url"; then
            print_success "Descargado: $output_path"
            
            # Verificar tamaño básico (archivo no vacío)
            if [[ -s "$output_path" ]]; then
                local file_size
                if command -v stat &> /dev/null; then
                    file_size=$(stat -f%z "$output_path" 2>/dev/null || stat -c%s "$output_path" 2>/dev/null || echo "desconocido")
                    print_success "Tamaño: $file_size bytes"
                fi
            else
                print_error "Archivo descargado está vacío"
                rm -f "$output_path"
                return 1
            fi
        else
            print_error "Error descargando $model_key"
            rm -f "$output_path"  # Limpiar archivo parcial
            return 1
        fi
    else
        print_error "curl no está disponible"
        return 1
    fi
}

# Función para descargar todos los modelos (cuidado!)
download_all_models() {
    print_warning "¡Descargando TODOS los modelos! Esto ocupará ~11GB de espacio"
    read -p "¿Está seguro? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        print_status "Descarga cancelada"
        return 1
    fi
    
    local failed_models=()
    for model in "${!MODELS[@]}"; do
        if ! download_model "$model"; then
            failed_models+=("$model")
        fi
    done
    
    if [[ ${#failed_models[@]} -gt 0 ]]; then
        print_error "Modelos que fallaron: ${failed_models[*]}"
        return 1
    fi
    
    print_success "¡Todos los modelos descargados exitosamente!"
}

# Verificar argumentos
if [[ $# -eq 0 ]]; then
    print_error "Se requiere especificar al menos un modelo"
    echo ""
    show_usage
    exit 1
fi

# Verificar que estamos en el directorio correcto
if [[ ! -f "CMakeLists.txt" ]] || [[ ! -d "src" ]]; then
    print_error "Ejecute este script desde la raíz del proyecto estranscribe"
    exit 1
fi

# Procesar argumentos
failed_downloads=()
successful_downloads=()

for arg in "$@"; do
    if [[ "$arg" == "help" ]] || [[ "$arg" == "--help" ]] || [[ "$arg" == "-h" ]]; then
        show_usage
        exit 0
    elif [[ "$arg" == "all" ]]; then
        if download_all_models; then
            print_success "Descarga masiva completada"
        else
            print_error "Descarga masiva falló"
            exit 1
        fi
        exit 0
    else
        if download_model "$arg"; then
            successful_downloads+=("$arg")
        else
            failed_downloads+=("$arg")
        fi
    fi
done

# Resumen final
echo ""
echo "📊 RESUMEN DE DESCARGAS:"
echo "======================="

if [[ ${#successful_downloads[@]} -gt 0 ]]; then
    print_success "Exitosos (${#successful_downloads[@]}): ${successful_downloads[*]}"
fi

if [[ ${#failed_downloads[@]} -gt 0 ]]; then
    print_error "Fallidos (${#failed_downloads[@]}): ${failed_downloads[*]}"
fi

# Listar modelos disponibles
echo ""
print_status "Modelos disponibles localmente:"
if [[ -d "models" ]] && [[ -n "$(ls -A models/ 2>/dev/null)" ]]; then
    for model_file in models/ggml-*.bin; do
        if [[ -f "$model_file" ]]; then
            local size
            if command -v stat &> /dev/null; then
                size=$(stat -f%z "$model_file" 2>/dev/null || stat -c%s "$model_file" 2>/dev/null)
                size_mb=$((size / 1024 / 1024))
                echo "  - $(basename "$model_file") (${size_mb}MB)"
            else
                echo "  - $(basename "$model_file")"
            fi
        fi
    done
else
    print_warning "No hay modelos descargados aún"
fi

echo ""
print_status "Para probar la transcripción:"
echo "  ./build/estranscribe --in audio.mp3 --model models/ggml-small.bin"

# Código de salida
if [[ ${#failed_downloads[@]} -gt 0 ]]; then
    exit 1
else
    exit 0
fi