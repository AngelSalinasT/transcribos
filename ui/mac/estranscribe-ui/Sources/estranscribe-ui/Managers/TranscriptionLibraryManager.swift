import Foundation

@MainActor
final class TranscriptionLibraryManager: ObservableObject {
    @Published var transcripciones: [TranscriptionItem] = []
    @Published var isLoading = false
    @Published var error: String?

    private let fileManager = FileManager.default

    func cargarTranscripciones(desdeRaiz repoRoot: URL) async {
        isLoading = true
        error = nil

        do {
            let transcripcionesDir = repoRoot.appendingPathComponent("transcripciones")

            guard fileManager.fileExists(atPath: transcripcionesDir.path) else {
                transcripciones = []
                isLoading = false
                return
            }

            let items = try await escanearDirectorioTranscripciones(transcripcionesDir)
            transcripciones = items.sorted { $0.fecha > $1.fecha } // Más recientes primero
            isLoading = false
        } catch {
            self.error = "Error al cargar transcripciones: \(error.localizedDescription)"
            isLoading = false
        }
    }

    private func escanearDirectorioTranscripciones(_ baseDir: URL) async throws -> [TranscriptionItem] {
        var items: [TranscriptionItem] = []

        // Buscar en estructura año/mes
        let años = try fileManager.contentsOfDirectory(at: baseDir, includingPropertiesForKeys: nil)
            .filter { $0.hasDirectoryPath && !$0.lastPathComponent.starts(with: ".") }
            .filter { $0.lastPathComponent != "archivos_originales" && $0.lastPathComponent != "pruebas" }

        for añoDir in años {
            let año = añoDir.lastPathComponent

            let meses = try fileManager.contentsOfDirectory(at: añoDir, includingPropertiesForKeys: nil)
                .filter { $0.hasDirectoryPath && !$0.lastPathComponent.starts(with: ".") }

            for mesDir in meses {
                let mes = mesDir.lastPathComponent

                // Buscar archivos .txt
                let archivos = try fileManager.contentsOfDirectory(at: mesDir, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey])
                    .filter { $0.pathExtension == "txt" }

                for archivoTxt in archivos {
                    let nombreBase = archivoTxt.deletingPathExtension().lastPathComponent
                    let archivoSrt = mesDir.appendingPathComponent(nombreBase + ".srt")

                    // Solo agregar si existe el par .txt y .srt
                    guard fileManager.fileExists(atPath: archivoSrt.path) else {
                        continue
                    }

                    // Obtener metadatos
                    let attributes = try fileManager.attributesOfItem(atPath: archivoTxt.path)
                    let fecha = attributes[.modificationDate] as? Date ?? Date()
                    let tamaño = attributes[.size] as? Int64 ?? 0

                    // Buscar audio original (puede no existir)
                    let audioOriginal = buscarAudioOriginal(para: nombreBase, enRaiz: baseDir.deletingLastPathComponent())

                    let item = TranscriptionItem(
                        nombre: nombreBase,
                        fecha: fecha,
                        rutaTxt: archivoTxt,
                        rutaSrt: archivoSrt,
                        rutaAudioOriginal: audioOriginal,
                        tamaño: tamaño,
                        añoMes: "\(año)/\(mes)"
                    )

                    items.append(item)
                }
            }
        }

        return items
    }

    private func buscarAudioOriginal(para nombreBase: String, enRaiz raiz: URL) -> URL? {
        let originalesDir = raiz.appendingPathComponent("transcripciones/archivos_originales")

        guard fileManager.fileExists(atPath: originalesDir.path) else {
            return nil
        }

        // Buscar por nombre exacto con diferentes extensiones
        let extensionesAudio = ["m4a", "mp3", "wav", "opus", "aac", "flac", "ogg"]

        for ext in extensionesAudio {
            let audioURL = originalesDir.appendingPathComponent(nombreBase + "." + ext)
            if fileManager.fileExists(atPath: audioURL.path) {
                return audioURL
            }
        }

        return nil
    }

    func filtrarTranscripciones(busqueda: String, filtroFecha: TranscriptionItem.DateFilter) -> [TranscriptionItem] {
        var resultado = transcripciones

        // Aplicar filtro de fecha
        if filtroFecha != .all {
            resultado = resultado.filter { filtroFecha.matches(date: $0.fecha) }
        }

        // Aplicar búsqueda de texto
        if !busqueda.isEmpty {
            resultado = resultado.filter { $0.matches(query: busqueda) }
        }

        return resultado
    }

    func eliminarTranscripcion(_ item: TranscriptionItem) async throws {
        // Eliminar archivos .txt y .srt
        try fileManager.removeItem(at: item.rutaTxt)
        try fileManager.removeItem(at: item.rutaSrt)

        // Eliminar audio original si existe
        if let audioURL = item.rutaAudioOriginal {
            try? fileManager.removeItem(at: audioURL)
        }

        // Actualizar lista
        transcripciones.removeAll { $0.id == item.id }
    }
}
