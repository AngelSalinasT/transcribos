import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var libraryManager = TranscriptionLibraryManager()
    @State private var selectedTranscription: TranscriptionItem?
    @State private var showingNewTranscription = true

    var body: some View {
        NavigationSplitView {
            // Sidebar con biblioteca
            LibrarySidebarView(
                libraryManager: libraryManager,
                seleccionada: $selectedTranscription
            )
            .frame(minWidth: 280, idealWidth: 320, maxWidth: 400)
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    Button {
                        showingNewTranscription = true
                        selectedTranscription = nil
                    } label: {
                        Label("Nueva Transcripción", systemImage: "plus.circle.fill")
                    }
                    .help("Crear nueva transcripción")
                }
            }
        } detail: {
            // Vista principal: Nueva transcripción o detalle
            if let selected = selectedTranscription {
                TranscriptionDetailView(item: selected)
            } else {
                NewTranscriptionView(onTranscriptionComplete: {
                    Task {
                        await refreshLibrary()
                    }
                })
            }
        }
        .frame(minWidth: 980, minHeight: 650)
        .task {
            await loadLibrary()
        }
        .onChange(of: selectedTranscription) { newValue in
            if newValue != nil {
                showingNewTranscription = false
            }
        }
    }

    private func loadLibrary() async {
        do {
            let repoRoot = try resolveRepositoryRoot()
            await libraryManager.cargarTranscripciones(desdeRaiz: repoRoot)
        } catch {
            print("Error loading library: \(error)")
        }
    }

    private func refreshLibrary() async {
        await loadLibrary()
    }

    private func resolveRepositoryRoot() throws -> URL {
        let markerFile = "CMakeLists.txt"
        let fileManager = FileManager.default

        // Estrategia 1: Buscar desde el directorio actual
        let currentURL = URL(fileURLWithPath: fileManager.currentDirectoryPath)
        if let found = searchUpwards(from: currentURL, marker: markerFile, using: fileManager) {
            return found
        }

        // Estrategia 2: Buscar desde el directorio home en ubicaciones comunes
        let homeURL = fileManager.homeDirectoryForCurrentUser
        let commonPaths = [
            homeURL.appendingPathComponent("Documents/projects/transcribir"),
            homeURL.appendingPathComponent("Documents/transcribir"),
            homeURL.appendingPathComponent("Projects/transcribir"),
            homeURL.appendingPathComponent("transcribir"),
            homeURL.appendingPathComponent("estranscribe")
        ]

        for path in commonPaths {
            let marker = path.appendingPathComponent(markerFile)
            if fileManager.fileExists(atPath: marker.path) {
                return path
            }
        }

        throw NSError(domain: "ContentView", code: 1, userInfo: [NSLocalizedDescriptionKey: "No se encontró el repositorio"])
    }

    private func searchUpwards(from startURL: URL, marker: String, using fileManager: FileManager) -> URL? {
        var candidate = startURL
        for _ in 0..<8 {
            let markerPath = candidate.appendingPathComponent(marker)
            if fileManager.fileExists(atPath: markerPath.path) {
                return candidate
            }
            guard candidate.pathComponents.count > 1 else { break }
            candidate.deleteLastPathComponent()
        }
        return nil
    }
}

// MARK: - Supporting Types

@MainActor
final class TranscriptionViewModel: ObservableObject {
    private let defaultStatus = "Selecciona un archivo para comenzar."

    @Published var selectedFile: URL?
    @Published var isProcessing = false
    @Published var logText = ""
    @Published var wavFile: URL?
    @Published var outputFiles: [URL] = []
    @Published var activeError: TranscriptionError?
    @Published var statusMessage: String
    @Published var transcriptionText: String?

    private let manager = TranscriptionManager()

    init() {
        statusMessage = defaultStatus
    }

    func clearLog() {
        logText = ""
    }

    func copyTranscription() {
        guard let text = transcriptionText else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    func pickFile() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = SupportedFileTypes.contentTypes

        if panel.runModal() == .OK {
            selectedFile = panel.url
            outputFiles = []
            wavFile = nil
            logText = ""
            transcriptionText = nil
             if let file = panel.url?.lastPathComponent {
                 statusMessage = "Archivo listo: \(file)"
             } else {
                 statusMessage = "Archivo listo para procesar."
             }
        }
    }

    func transcribe() {
        guard let fileURL = selectedFile else {
            activeError = TranscriptionError(message: "Selecciona un archivo antes de transcribir.")
            return
        }

        isProcessing = true
        logText = "Procesando \(fileURL.lastPathComponent)…\n"
        outputFiles = []
        wavFile = nil
        transcriptionText = nil
        statusMessage = "Preparando \(fileURL.lastPathComponent)…"

        Task {
            do {
                let result = try await manager.transcribe(
                    inputURL: fileURL,
                    progress: { [weak self] progress in
                        Task { @MainActor in
                            self?.handle(progress: progress)
                        }
                    },
                    logHandler: { [weak self] chunk in
                        Task { @MainActor in
                            guard let self else { return }
                            if self.logText.isEmpty {
                                self.logText = chunk
                            } else {
                                self.logText += chunk
                            }
                        }
                    }
                )

                await MainActor.run {
                    self.wavFile = result.wavFile
                    self.outputFiles = result.outputFiles

                    // Load the transcription text from the .txt file
                    if let txtFile = result.outputFiles.first(where: { $0.pathExtension == "txt" }) {
                        self.transcriptionText = try? String(contentsOf: txtFile, encoding: .utf8)
                    }

                    self.isProcessing = false
                    self.statusMessage = "Transcripción completada ✅"
                    if self.logText.last != "\n" {
                        self.logText += "\n"
                    }
                    self.logText += "-----\nTranscripción finalizada.\n"
                }
            } catch {
                await MainActor.run {
                    self.isProcessing = false
                    self.activeError = TranscriptionError(message: error.localizedDescription)
                    self.logText += "\n⚠️ Error: \(error.localizedDescription)\n"
                    self.statusMessage = "Error: \(error.localizedDescription)"
                }
            }
        }
    }

    func open(url: URL) {
        NSWorkspace.shared.open(url)
    }

    func reveal(url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func reset() {
        selectedFile = nil
        isProcessing = false
        logText = ""
        wavFile = nil
        outputFiles = []
        activeError = nil
        transcriptionText = nil
        statusMessage = defaultStatus
    }

    private func handle(progress: TranscriptionProgress) {
        statusMessage = progress.statusText
        switch progress {
        case .converting(let target):
            logText += "\n→ Exportando WAV: \(target)"
        case .transcribing:
            logText += "\n→ Iniciando Whisper..."
        default:
            break
        }
    }
}

struct TranscriptionError: Identifiable {
    let id = UUID()
    let message: String
}

struct SupportedFileTypes {
    static let contentTypes: [UTType] = {
        let extensions = ["mp4", "mov", "m4a", "mp3", "wav", "aac", "flac", "ogg", "mkv", "opus"]
        return extensions.compactMap { UTType(filenameExtension: $0) }
    }()
}
