import Foundation

enum TranscriptionProgress: Sendable {
    case preparing(inputName: String)
    case converting(targetName: String)
    case transcribing(modelName: String)
    case completed

    var statusText: String {
        switch self {
        case .preparing(let input):
            return "Preparando \(input)…"
        case .converting(let target):
            return "Convirtiendo a WAV (\(target))…"
        case .transcribing(let model):
            return "Transcribiendo con \(model)… (la primera vez puede tardar mientras carga el modelo)"
        case .completed:
            return "Transcripción completada."
        }
    }
}

struct TranscriptionResult: Sendable {
    let wavFile: URL
    let outputFiles: [URL]
    let logText: String
}

actor TranscriptionManager {
    private let fileManager = FileManager.default
    private var cachedRepoRoot: URL?

    func transcribe(
        inputURL: URL,
        progress: @Sendable (TranscriptionProgress) -> Void = { _ in },
        logHandler: @escaping @Sendable (String) -> Void = { _ in }
    ) async throws -> TranscriptionResult {
        progress(.preparing(inputName: inputURL.lastPathComponent))

        let repoRoot = try resolveRepositoryRoot()
        let originalsDir = repoRoot
            .appendingPathComponent("transcripciones")
            .appendingPathComponent("archivos_originales", isDirectory: true)

        try fileManager.createDirectory(at: originalsDir, withIntermediateDirectories: true)

        let wavFile = makeTargetWavURL(for: inputURL, in: originalsDir)
        progress(.converting(targetName: wavFile.lastPathComponent))

        if fileManager.fileExists(atPath: wavFile.path) {
            try fileManager.removeItem(at: wavFile)
        }

        // Keep a copy of the original for referencia, matching CLI behaviour.
        let originalsCopy = originalsDir.appendingPathComponent(inputURL.lastPathComponent)
        if fileManager.fileExists(atPath: originalsCopy.path) == false {
            do {
                try fileManager.copyItem(at: inputURL, to: originalsCopy)
            } catch {
                // Ignoramos si falla la copia, principalmente por archivos ya existentes.
            }
        }

        let ffmpegArgs = [
            "-y",
            "-hide_banner",
            "-i", inputURL.path,
            "-ar", "16000",
            "-ac", "1",
            "-c:a", "pcm_s16le",
            wavFile.path
        ]

        logHandler("$ ffmpeg \(shellEscapedArguments(ffmpegArgs))\n")
        let ffmpegLog = try await runProcess(
            command: "ffmpeg",
            arguments: ffmpegArgs,
            workingDirectory: repoRoot,
            onChunk: { chunk in
                logHandler("[ffmpeg] \(chunk)")
            }
        )
        logHandler("[ffmpeg] Conversión completada.\n")

        let executableURL = repoRoot.appendingPathComponent("build/estranscribe")
        guard fileManager.isExecutableFile(atPath: executableURL.path) else {
            throw ManagerError.executableNotFound(executableURL)
        }

        let modelURL = repoRoot.appendingPathComponent("models/ggml-small.bin")
        guard fileManager.fileExists(atPath: modelURL.path) else {
            throw ManagerError.modelNotFound(modelURL)
        }

        progress(.transcribing(modelName: modelURL.lastPathComponent))

        let estranscribeArgs = [
            "--in", wavFile.path,
            "--model", modelURL.path,
            "--lang", "es",
            "--output-format", "txt,srt"
        ]

        logHandler("$ \(shellEscaped(executableURL.path)) \(shellEscapedArguments(estranscribeArgs))\n")
        let estranscribeLog = try await runProcess(
            command: executableURL.path,
            arguments: estranscribeArgs,
            useEnv: false,
            workingDirectory: repoRoot,
            onChunk: { chunk in
                logHandler("[estranscribe] \(chunk)")
            }
        )
        logHandler("[estranscribe] Proceso completado.\n")

        let outputFiles = parseOutputFiles(from: estranscribeLog, repoRoot: repoRoot)

        let logText = """
        $ ffmpeg \(shellEscapedArguments(ffmpegArgs))
\(ffmpegLog)

        $ \(shellEscaped(executableURL.path)) \(shellEscapedArguments(estranscribeArgs))
\(estranscribeLog)
"""

        progress(.completed)

        return TranscriptionResult(
            wavFile: wavFile,
            outputFiles: outputFiles,
            logText: logText
        )
    }

    private func resolveRepositoryRoot() throws -> URL {
        if let cachedRepoRoot {
            return cachedRepoRoot
        }

        let markerFile = "CMakeLists.txt"

        // Estrategia 1: Buscar desde el directorio actual
        let currentURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        if let found = searchUpwards(from: currentURL, marker: markerFile) {
            cachedRepoRoot = found
            return found
        }

        // Estrategia 2: Buscar desde el directorio home en ubicaciones comunes
        let homeURL = FileManager.default.homeDirectoryForCurrentUser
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
                cachedRepoRoot = path
                return path
            }
        }

        // Estrategia 3: Buscar desde el bundle de la app (si está dentro del proyecto)
        let bundlePath = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        if let found = searchUpwards(from: bundlePath, marker: markerFile) {
            cachedRepoRoot = found
            return found
        }

        throw ManagerError.repositoryRootNotFound(currentURL)
    }

    private func searchUpwards(from startURL: URL, marker: String) -> URL? {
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

    private func makeTargetWavURL(for input: URL, in directory: URL) -> URL {
        let baseName = input.deletingPathExtension().lastPathComponent
        let safeBase = sanitizeFilename(baseName)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        let timestamp = formatter.string(from: Date())
        return directory.appendingPathComponent("\(safeBase)_\(timestamp).wav")
    }

    private func sanitizeFilename(_ name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        var result = ""
        for scalar in name.unicodeScalars {
            if allowed.contains(scalar) {
                result.append(String(scalar))
            } else {
                result.append("_")
            }
        }
        let collapsed = result.replacingOccurrences(of: "_+", with: "_", options: .regularExpression)
        return collapsed.trimmingCharacters(in: CharacterSet(charactersIn: "_")).isEmpty
            ? "audio"
            : collapsed
    }

    private func parseOutputFiles(from log: String, repoRoot: URL) -> [URL] {
        let prefixes = [
            "Archivo TXT creado:",
            "Archivo SRT creado:",
            "Archivo VTT creado:"
        ]

        var found: [URL] = []
        log.split(separator: "\n").forEach { line in
            for prefix in prefixes {
                if let range = line.range(of: prefix) {
                    let relativePath = line[range.upperBound...].trimmingCharacters(in: .whitespaces)
                    let url = URL(fileURLWithPath: relativePath, relativeTo: repoRoot).standardizedFileURL
                    found.append(url)
                    break
                }
            }
        }
        return found
    }

    private func runProcess(
        command: String,
        arguments: [String],
        useEnv: Bool = true,
        workingDirectory: URL,
        onChunk: @escaping @Sendable (String) -> Void = { _ in }
    ) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.currentDirectoryURL = workingDirectory

            if useEnv {
                // Para ffmpeg, buscar en ubicaciones comunes de Homebrew
                let resolvedCommand = resolveCommand(command)
                process.executableURL = URL(fileURLWithPath: resolvedCommand)
                process.arguments = arguments
            } else {
                process.executableURL = URL(fileURLWithPath: command)
                process.arguments = arguments
            }

            let outputPipe = Pipe()
            let errorPipe = Pipe()
            process.standardOutput = outputPipe
            process.standardError = errorPipe

            let outputCollector = OutputCollector()
            let errorCollector = OutputCollector()

            outputPipe.fileHandleForReading.readabilityHandler = { handle in
                let data = handle.availableData
                outputCollector.append(data)
                if let chunk = String(data: data, encoding: .utf8), !chunk.isEmpty {
                    onChunk(chunk)
                }
            }

            errorPipe.fileHandleForReading.readabilityHandler = { handle in
                let data = handle.availableData
                errorCollector.append(data)
                if let chunk = String(data: data, encoding: .utf8), !chunk.isEmpty {
                    onChunk(chunk)
                }
            }

            process.terminationHandler = { process in
                outputPipe.fileHandleForReading.readabilityHandler = nil
                errorPipe.fileHandleForReading.readabilityHandler = nil

                let outputString = outputCollector.text()
                let errorString = errorCollector.text()
                let combined = [outputString, errorString]
                    .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                    .joined(separator: "\n")

                if process.terminationStatus == 0 {
                    continuation.resume(returning: combined)
                } else {
                    continuation.resume(throwing: CommandError(
                        command: useEnv ? command : (command as NSString).lastPathComponent,
                        exitCode: process.terminationStatus,
                        output: combined
                    ))
                }
            }

            do {
                try process.run()
            } catch {
                outputPipe.fileHandleForReading.readabilityHandler = nil
                errorPipe.fileHandleForReading.readabilityHandler = nil
                continuation.resume(throwing: error)
            }
        }
    }

    private func shellEscapedArguments(_ arguments: [String]) -> String {
        arguments.map(shellEscaped).joined(separator: " ")
    }

    private func shellEscaped(_ string: String) -> String {
        if string.isEmpty { return "''" }
        let unsafeCharacters = CharacterSet.alphanumerics
            .inverted
            .subtracting(CharacterSet(charactersIn: "-_=./"))
        if string.rangeOfCharacter(from: unsafeCharacters) == nil {
            return string
        }
        let escaped = string.replacingOccurrences(of: "'", with: "'\\''")
        return "'\(escaped)'"
    }

    private func resolveCommand(_ command: String) -> String {
        // Si el comando tiene una ruta absoluta, usarlo directamente
        if command.hasPrefix("/") {
            return command
        }

        // Ubicaciones comunes para comandos
        let commonPaths = [
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "/usr/bin"
        ]

        for path in commonPaths {
            let fullPath = "\(path)/\(command)"
            if fileManager.isExecutableFile(atPath: fullPath) {
                return fullPath
            }
        }

        // Si no se encuentra, devolver el comando original
        return command
    }
}

enum ManagerError: LocalizedError, Sendable {
    case repositoryRootNotFound(URL)
    case executableNotFound(URL)
    case modelNotFound(URL)

    var errorDescription: String? {
        switch self {
        case .repositoryRootNotFound(let start):
            return """
            No se encontró la raíz del repositorio partiendo de \(start.path).
            Ejecuta la app con `swift run --package-path ui/mac/estranscribe-ui` desde la carpeta del proyecto.
            """
        case .executableNotFound(let url):
            return "No se encontró el ejecutable en \(url.path). Compila el proyecto (`cmake`/`make`) antes de usar la interfaz."
        case .modelNotFound(let url):
            return "No se encontró el modelo Whisper en \(url.path). Descárgalo con `./scripts/download_models.sh small`."
        }
    }
}

struct CommandError: LocalizedError, Sendable {
    let command: String
    let exitCode: Int32
    let output: String

    var errorDescription: String? {
        """
        El comando \(command) terminó con código \(exitCode).

\(output)
"""
    }
}

final class OutputCollector: @unchecked Sendable {
    private let queue = DispatchQueue(label: "estranscribe.ui.output.collector")
    private var buffer = Data()

    func append(_ data: Data) {
        guard !data.isEmpty else { return }
        queue.async {
            self.buffer.append(data)
        }
    }

    func text() -> String {
        queue.sync {
            String(data: buffer, encoding: .utf8) ?? ""
        }
    }
}
