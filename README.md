# estranscribe 🎙️

**Transcripción de audio en español con Whisper.cpp y aceleración Metal para macOS**

estranscribe es una herramienta de línea de comandos que permite transcribir archivos de audio a texto de manera local en Mac con chips Apple (M1-M4), utilizando la implementación optimizada de Whisper.cpp con aceleración Metal.

## ✨ Características principales

- 🚀 **Aceleración Metal**: Aprovecha los chips Apple Silicon para transcripción ultrarrápida
- 🇪🇸 **Optimizado para español**: Configurado por defecto para idioma español
- 📁 **Múltiples formatos**: Soporta MP3, M4A, WAV, AAC, FLAC, OGG
- 📝 **Múltiples salidas**: Genera archivos TXT, SRT y VTT
- ⚡ **Conversión automática**: Convierte internamente a WAV mono 16kHz usando FFmpeg
- 🎛️ **Control total**: Flags avanzados para hilos, temperatura, contexto y más

## 🛠️ Instalación rápida

```bash
# 1. Clonar el repositorio
git clone https://github.com/tu-usuario/estranscribe.git
cd estranscribe

# 2. Ejecutar configuración automática (instala deps, compila, etc.)
./scripts/setup.sh

# 3. Descargar modelo recomendado
./scripts/download_models.sh small

# 4. ¡Listo! Transcribir tu primer archivo
./build/estranscribe --in tu_audio.mp3
```

## 📋 Requisitos

- **Sistema**: macOS 11.0+ (Big Sur o superior)
- **Arquitectura**: Apple Silicon (M1, M2, M3, M4) recomendado, Intel compatible
- **Dependencias**: FFmpeg, CMake (instaladas automáticamente por setup.sh)
- **Espacio**: ~500MB para modelo small, hasta 3GB para modelos large
- **RAM**: Mínimo 4GB, recomendado 8GB+ para modelos grandes

## 🎯 Uso básico

### Transcripción simple
```bash
./build/estranscribe --in audio.mp3
# Genera: audio.srt y audio.txt
```

### Con modelo específico
```bash
./build/estranscribe --in podcast.m4a --model models/ggml-medium.bin
```

### Usando script de conveniencia
```bash
./scripts/transcribe.sh recording.wav
```

## 🚀 Opciones avanzadas

```bash
./build/estranscribe \
    --in "ruta/al/audio.mp3" \
    --model "models/ggml-small.bin" \
    --lang es \
    --auto-lang false \
    --threads 4 \
    --metal auto \
    --output-format srt,txt,vtt \
    --out-prefix "salida/transcripcion" \
    --temperature 0.0 \
    --translate
```

### Descripción de flags

| Flag | Valores | Default | Descripción |
|------|---------|---------|-------------|
| `--in` | archivo | **requerido** | Archivo de audio de entrada |
| `--model` | archivo.bin | `models/ggml-small.bin` | Modelo Whisper a usar |
| `--lang` | código | `es` | Idioma forzado (es, en, fr, etc.) |
| `--auto-lang` | - | `false` | Habilitar detección automática |
| `--threads` | número | auto | Hilos de CPU (auto = 4 o num_cores) |
| `--metal` | auto/on/off | `auto` | Aceleración Metal |
| `--output-format` | txt,srt,vtt | `srt,txt` | Formatos de salida |
| `--out-prefix` | prefijo | nombre_input | Prefijo archivos salida |
| `--translate` | - | `false` | Traducir a inglés |
| `--temperature` | 0.0-1.0 | `0.0` | Creatividad del modelo |
| `--max-context` | número | auto | Contexto máximo de texto |
| `--max-len` | número | auto | Longitud máxima por segmento |

## 📊 Modelos disponibles

### Recomendaciones por uso

| Modelo | Tamaño | Velocidad | RAM | Calidad | Uso recomendado |
|--------|--------|-----------|-----|---------|-----------------|
| `tiny` | 39MB | ~32x | 1GB | Básica | Testing rápido |
| `base` | 147MB | ~16x | 2GB | Decente | Transcripción rápida |
| **`small`** | 488MB | ~6x | 4GB | **Buena** | **Uso general** ⭐ |
| **`small-q5_1`** | 182MB | ~6x | 3GB | **Buena** | **Equilibrado** ⭐ |
| `medium` | 1.5GB | ~2x | 6GB | Muy buena | Calidad alta |
| `medium-q5_0` | 540MB | ~2x | 4GB | Muy buena | Calidad/tamaño |
| `large-v3` | 2.9GB | ~1x | 8GB | Excelente | Máxima calidad |

### Descargar modelos
```bash
# Modelo recomendado (equilibrado)
./scripts/download_models.sh small

# Modelo cuantizado (más pequeño)
./scripts/download_models.sh small-q5_1

# Múltiples modelos
./scripts/download_models.sh base small medium-q5_0

# Ver todas las opciones
./scripts/download_models.sh help
```

## 💡 Consejos de calidad

### Para mejores resultados
- ✅ **Usa `--lang es`** (español forzado) en lugar de auto-detección
- ✅ **Graba en mono** cuando sea posible 
- ✅ **16kHz de sampling** es ideal para Whisper
- ✅ **Audio limpio** sin ruido de fondo excesivo
- ✅ **Volumen consistente** a lo largo del archivo

### Configuraciones por escenario
```bash
# Podcasts/entrevistas (calidad-velocidad)
./build/estranscribe --in podcast.mp3 --model models/ggml-small-q5_1.bin

# Conferencias/presentaciones (máxima calidad)
./build/estranscribe --in conferencia.m4a --model models/ggml-medium.bin

# Transcripción rápida (testing)
./build/estranscribe --in quick_test.wav --model models/ggml-base.bin --threads 8
```

## 🔧 Troubleshooting

### ❌ Problemas comunes

**"Modelo no encontrado"**
```bash
# Descargar modelo
./scripts/download_models.sh small
```

**"FFmpeg no está disponible"**
```bash
# Instalar FFmpeg
brew install ffmpeg
```

**"Metal no funciona"**
```bash
# Verificar Apple Silicon
uname -m  # debe mostrar 'arm64'

# Forzar deshabilitado si hay problemas
./build/estranscribe --in audio.mp3 --metal off
```

**"Audio estéreo no se convierte"**
```bash
# Verificar FFmpeg funcional
ffmpeg -version

# Conversión manual si es necesario
ffmpeg -i input.mp3 -ar 16000 -ac 1 output.wav
./build/estranscribe --in output.wav
```

**"Transcripción muy lenta"**
```bash
# Verificar que Metal está habilitado (Apple Silicon)
./build/estranscribe --in audio.mp3 --metal on --threads 8

# Usar modelo más rápido
./build/estranscribe --in audio.mp3 --model models/ggml-base.bin
```

**"Calidad de transcripción baja"**
```bash
# Forzar español y usar modelo más grande
./build/estranscribe --in audio.mp3 --lang es --model models/ggml-medium.bin

# Ajustar temperatura para más estabilidad
./build/estranscribe --in audio.mp3 --temperature 0.0
```

### 🩺 Diagnóstico del sistema
```bash
# Información del sistema
uname -a

# Verificar dependencias
which cmake ffmpeg

# Test básico de la aplicación
./build/estranscribe --help
```

## 📁 Estructura del proyecto

```
estranscribe/
├── CMakeLists.txt              # Configuración de build
├── README.md                   # Este archivo
├── LICENSE                     # Licencia MIT
├── .gitmodules                 # Configuración submódulos
├── third_party/
│   └── whisper.cpp/            # Submódulo whisper.cpp
├── src/
│   ├── main.cpp               # CLI principal
│   ├── audio.hpp              # Procesamiento audio
│   └── audio.cpp              # Implementación audio
├── scripts/
│   ├── setup.sh               # Setup automático
│   ├── download_models.sh     # Descarga modelos
│   └── transcribe.sh          # Script conveniencia
├── models/                    # Modelos Whisper (.bin)
├── tests/
│   └── sample_cli_tests.sh    # Tests básicos
└── build/                     # Archivos compilados
    └── estranscribe          # Ejecutable final
```

## 🧪 Testing

```bash
# Tests básicos de CLI
./tests/sample_cli_tests.sh

# Test con archivo real (requiere modelo descargado)
./scripts/transcribe.sh tests/samples/your_audio.mp3
```

## 🔄 Desarrollo

### Compilación manual
```bash
mkdir -p build && cd build
cmake .. -DCMAKE_BUILD_TYPE=Release
make -j$(nproc)
```

### Recompilar tras cambios
```bash
cd build && make -j$(nproc)
```

### Debug build
```bash
cd build
cmake .. -DCMAKE_BUILD_TYPE=Debug
make -j$(nproc)
```

## 📝 Ejemplos de salida

### Archivo TXT (texto corrido)
```
Hola, bienvenidos a este podcast sobre inteligencia artificial. Hoy vamos a hablar sobre los avances más recientes en el procesamiento de lenguaje natural.
```

### Archivo SRT (subtítulos)
```
1
00:00:00,000 --> 00:00:03,500
Hola, bienvenidos a este podcast sobre inteligencia artificial.

2
00:00:03,500 --> 00:00:08,200
Hoy vamos a hablar sobre los avances más recientes en el procesamiento de lenguaje natural.
```

## 🤝 Contribuciones

Las contribuciones son bienvenidas! Para contribuir:

1. Fork el repositorio
2. Crea una rama para tu feature (`git checkout -b feature/nueva-funcionalidad`)
3. Commit tus cambios (`git commit -m 'Add nueva funcionalidad'`)
4. Push a la rama (`git push origin feature/nueva-funcionalidad`)
5. Abre un Pull Request

## 📜 Licencia

Este proyecto está bajo la licencia MIT. Ver archivo [LICENSE](LICENSE) para más detalles.

## 🙏 Créditos

- **[Whisper.cpp](https://github.com/ggerganov/whisper.cpp)** - La increíble implementación de Whisper de Georgi Gerganov
- **[OpenAI Whisper](https://github.com/openai/whisper)** - El modelo original de OpenAI
- **Apple** - Por la aceleración Metal en Apple Silicon

## 📞 Soporte

- 🐛 **Issues**: [GitHub Issues](https://github.com/tu-usuario/estranscribe/issues)
- 📖 **Documentación**: Este README
- 💬 **Discusiones**: [GitHub Discussions](https://github.com/tu-usuario/estranscribe/discussions)

---

**⚡ Desarrollado con 🧠 para transcripción ultrarrápida en macOS con Apple Silicon**