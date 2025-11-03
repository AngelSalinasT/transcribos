# 📁 Transcripciones Organizadas

Esta carpeta contiene todas las transcripciones organizadas de manera automática por fecha.

## 🗂️ Estructura

```
transcripciones/
├── [año]/
│   ├── enero/
│   ├── febrero/
│   ├── marzo/
│   ├── abril/
│   ├── mayo/
│   ├── junio/
│   ├── julio/
│   ├── agosto/
│   ├── septiembre/
│   ├── octubre/
│   ├── noviembre/
│   └── diciembre/
├── archivos_originales/    # Copias de los archivos de audio originales
├── pruebas/               # Archivos de prueba y testing
└── README.md             # Este archivo
```

## 📋 Tipos de archivos generados

- **`.txt`** - Transcripción en texto corrido
- **`.srt`** - Subtítulos con marcas de tiempo
- **`.vtt`** - Subtítulos en formato WebVTT (opcional)

## 🎯 Cómo funciona

Cada vez que ejecutes `estranscribe`, los archivos se guardan automáticamente en:

1. **Transcripciones**: `transcripciones/[año]/[mes]/nombre_archivo.{txt,srt,vtt}`
2. **Audio original**: `transcripciones/archivos_originales/nombre_archivo.[extensión]`

## 🚀 Ejemplos de uso

```bash
# Transcribir un archivo - se organiza automáticamente
./build/estranscribe --in mi_audio.mp3

# Usar script de conveniencia
./scripts/transcribe.sh mi_podcast.m4a

# Con modelo específico
./build/estranscribe --in grabacion.wav --model models/ggml-medium.bin
```

Los archivos aparecerán organizados por fecha de transcripción, no por fecha de creación del audio original.