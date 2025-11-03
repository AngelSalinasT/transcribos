# estranscribe - Aplicación macOS

Aplicación nativa de macOS para transcripción de audio y video con Whisper.cpp.

## 📦 Instalación

### Opción 1: Usar la aplicación ya creada
La aplicación está instalada en:
```
~/Applications/estranscribe.app
```

### Opción 2: Crear la app desde código
```bash
cd ~/Documents/projects/transcribir
./scripts/build-app.sh
```

El script te preguntará dónde quieres instalarla:
1. `/Applications` (requiere sudo, disponible para todos los usuarios)
2. `~/Applications` (solo para tu usuario)
3. Dejarla en `.build-app/` (para testing)

## 🚀 Uso

1. **Abrir la app:**
   - Desde Finder: Ve a `~/Applications` y haz doble click en `estranscribe.app`
   - Desde Spotlight: Presiona `Cmd+Space` y escribe "estranscribe"
   - Agregar al Dock: Arrastra la app desde `~/Applications` al Dock

2. **Primera vez:**
   - La app cargará automáticamente todas tus transcripciones existentes
   - Verás el panel lateral con tu biblioteca de transcripciones

3. **Nueva transcripción:**
   - Click en el botón "+" en la parte superior del sidebar
   - O simplemente arrastra un archivo de audio/video a la ventana
   - Formatos soportados: MP4, MOV, MP3, M4A, WAV, AAC, FLAC, OGG, OPUS

4. **Ver transcripciones anteriores:**
   - Click en cualquier transcripción del sidebar para ver su contenido
   - Usa la búsqueda para encontrar transcripciones por texto
   - Filtra por fecha: Hoy, Esta semana, Este mes, Este año

5. **Acciones en transcripciones:**
   - **Copiar:** Copia el texto al portapapeles
   - **Compartir:** Comparte vía Share Sheet de macOS
   - **Mostrar en Finder:** Abre la ubicación del archivo
   - **Abrir Audio:** Reproduce el audio original (si existe)

## 🔄 Actualizar la app

Cuando hagas cambios al código:

```bash
cd ~/Documents/projects/transcribir
./scripts/build-app.sh
```

Elige la opción 2 para reemplazar la app en `~/Applications`.

## 🛠️ Desarrollo

### Ejecutar en modo desarrollo (sin crear .app)
```bash
cd ~/Documents/projects/transcribir
swift run --package-path ui/mac/estranscribe-ui
```

### Compilar manualmente
```bash
cd ~/Documents/projects/transcribir
swift build --package-path ui/mac/estranscribe-ui -c release
```

El ejecutable estará en:
```
ui/mac/estranscribe-ui/.build/release/estranscribe-ui
```

## 📁 Estructura de archivos

```
ui/mac/estranscribe-ui/
├── Sources/estranscribe-ui/
│   ├── estranscribe_ui.swift       # Entry point
│   ├── ContentView.swift            # Vista principal con NavigationSplitView
│   ├── Models/
│   │   └── TranscriptionItem.swift  # Modelo de datos
│   ├── Managers/
│   │   └── TranscriptionLibraryManager.swift  # Gestión de biblioteca
│   ├── Views/
│   │   ├── LibrarySidebarView.swift           # Panel lateral
│   │   ├── TranscriptionCardView.swift        # Tarjetas de transcripción
│   │   ├── TranscriptionDetailView.swift      # Vista de detalle
│   │   └── NewTranscriptionView.swift         # Nueva transcripción
│   └── TranscriptionManager.swift   # Manager de transcripción
└── Package.swift
```

## 🐛 Troubleshooting

### La app no encuentra el ejecutable `estranscribe`
La app busca automáticamente en ubicaciones comunes:
- `~/Documents/projects/transcribir`
- `~/Documents/transcribir`
- `~/Projects/transcribir`

Asegúrate de que el proyecto está en una de estas ubicaciones y que has compilado el ejecutable principal:
```bash
cd ~/Documents/projects/transcribir
cmake -B build
make -C build
```

### La app no carga transcripciones
Verifica que la carpeta `transcripciones/` existe:
```bash
ls ~/Documents/projects/transcribir/transcripciones/
```

### Permisos
Si macOS bloquea la app por ser de "desarrollador no identificado":
1. Click derecho en la app → Abrir
2. O ve a Preferencias del Sistema → Privacidad y Seguridad → permitir la app

## 📝 Notas

- La app se compila en modo **Release** para mejor rendimiento
- Todas las transcripciones se guardan en `transcripciones/año/mes/`
- Los audios originales se mueven a `transcripciones/archivos_originales/`
- La app usa aceleración Metal automáticamente en chips Apple Silicon

## 🔗 Enlaces útiles

- [Documentación Whisper.cpp](https://github.com/ggerganov/whisper.cpp)
- [Descargar modelos Whisper](https://huggingface.co/ggerganov/whisper.cpp)
