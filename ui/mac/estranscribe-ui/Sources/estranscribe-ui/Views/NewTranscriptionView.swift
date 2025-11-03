import SwiftUI
import AppKit
import UniformTypeIdentifiers

// Vista separada para crear nueva transcripción
struct NewTranscriptionView: View {
    @StateObject private var viewModel = TranscriptionViewModel()
    @State private var isDragging = false

    var onTranscriptionComplete: (() -> Void)?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                dropZone
                actionRow
                statusRow

                if viewModel.transcriptionText != nil || !viewModel.outputFiles.isEmpty {
                    Divider()
                        .padding(.vertical, 4)
                }

                transcriptionPreview
                outputSection
                logSection
            }
            .padding(28)
        }
        .frame(minWidth: 680, minHeight: 600)
        .background(Color(nsColor: .windowBackgroundColor))
        .alert(item: $viewModel.activeError) { error in
            Alert(
                title: Text("Error"),
                message: Text(error.message),
                dismissButton: .default(Text("Entendido"))
            )
        }
        .onChange(of: viewModel.outputFiles) { files in
            if !files.isEmpty {
                onTranscriptionComplete?()
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: "waveform.circle.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(.blue.gradient)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Nueva Transcripción")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                    Text("Transcribe audio y video con Whisper.cpp")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.bottom, 8)
    }

    private var dropZone: some View {
        VStack(spacing: 12) {
            if let file = viewModel.selectedFile {
                // Selected file card
                HStack(spacing: 16) {
                    Image(systemName: fileIcon(for: file))
                        .font(.system(size: 32))
                        .foregroundStyle(.blue)
                        .frame(width: 48, height: 48)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.blue.opacity(0.1))
                        )

                    VStack(alignment: .leading, spacing: 4) {
                        Text(file.lastPathComponent)
                            .font(.headline)
                        Text(file.path(percentEncoded: false))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(fileSizeString(for: file))
                            .font(.caption2)
                            .foregroundStyle(.secondary.opacity(0.6))
                    }

                    Spacer()

                    Button {
                        viewModel.pickFile()
                    } label: {
                        Text("Cambiar")
                    }
                    .disabled(viewModel.isProcessing)
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.blue.opacity(0.3), lineWidth: 1)
                )
            } else {
                // Drop zone
                VStack(spacing: 12) {
                    Image(systemName: isDragging ? "arrow.down.circle.fill" : "doc.badge.plus")
                        .font(.system(size: 40))
                        .foregroundStyle(isDragging ? .blue : .secondary)

                    Text(isDragging ? "Suelta aquí" : "Arrastra un archivo de audio o video")
                        .font(.headline)
                        .foregroundStyle(isDragging ? .blue : .primary)

                    Text("o")
                        .font(.caption)
                        .foregroundStyle(.secondary.opacity(0.6))

                    Button("Elegir archivo…") {
                        viewModel.pickFile()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    Text("Formatos: MP4, MOV, MP3, M4A, WAV, AAC, FLAC, OGG")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(isDragging ? Color.blue.opacity(0.1) : Color(nsColor: .controlBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(
                            style: StrokeStyle(lineWidth: 2, dash: isDragging ? [] : [8, 4])
                        )
                        .foregroundStyle(isDragging ? .blue : Color.secondary.opacity(0.3))
                )
                .onDrop(of: [.fileURL], isTargeted: $isDragging) { providers in
                    handleDrop(providers: providers)
                }
            }
        }
    }

    private var actionRow: some View {
        HStack(spacing: 12) {
            Button {
                viewModel.transcribe()
            } label: {
                HStack(spacing: 8) {
                    if viewModel.isProcessing {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .controlSize(.small)
                    } else {
                        Image(systemName: "waveform.badge.mic")
                    }
                    Text(viewModel.isProcessing ? "Procesando…" : "Transcribir")
                        .fontWeight(.semibold)
                }
                .frame(minWidth: 140)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(viewModel.selectedFile == nil || viewModel.isProcessing)

            Spacer()

            Button {
                viewModel.reset()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.counterclockwise")
                    Text("Limpiar")
                }
            }
            .disabled(!canReset)
        }
    }

    private var statusRow: some View {
        HStack(spacing: 8) {
            if viewModel.isProcessing {
                Image(systemName: "clock")
                    .foregroundStyle(.blue)
            } else if !viewModel.outputFiles.isEmpty {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }

            Text(viewModel.statusMessage)
                .font(.subheadline)
                .foregroundStyle(viewModel.isProcessing ? .blue : .secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var transcriptionPreview: some View {
        if let text = viewModel.transcriptionText {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Transcripción", systemImage: "doc.text.fill")
                        .font(.headline)
                    Spacer()
                    Button {
                        viewModel.copyTranscription()
                    } label: {
                        Label("Copiar", systemImage: "doc.on.doc")
                            .labelStyle(.iconOnly)
                    }
                    .help("Copiar transcripción al portapapeles")
                }

                ScrollView {
                    Text(text)
                        .font(.body)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                }
                .frame(minHeight: 150, maxHeight: 250)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(nsColor: .textBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.secondary.opacity(0.2))
                )
            }
        }
    }

    @ViewBuilder
    private var outputSection: some View {
        if !viewModel.outputFiles.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Label("Archivos generados", systemImage: "folder.fill")
                    .font(.headline)

                VStack(spacing: 8) {
                    ForEach(viewModel.outputFiles, id: \.self) { file in
                        outputRow(url: file)
                    }
                }
            }
        }
    }

    private func outputRow(url: URL) -> some View {
        HStack(spacing: 12) {
            Image(systemName: fileTypeIcon(for: url.pathExtension))
                .font(.title2)
                .foregroundStyle(.green)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(url.lastPathComponent)
                    .font(.subheadline)
                    .fontWeight(.medium)
                Text(url.deletingLastPathComponent().path(percentEncoded: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            Button {
                viewModel.open(url: url)
            } label: {
                Label("Abrir", systemImage: "arrow.up.right.square")
                    .labelStyle(.iconOnly)
            }
            .help("Abrir archivo")

            Button {
                viewModel.reveal(url: url)
            } label: {
                Label("Mostrar", systemImage: "folder")
                    .labelStyle(.iconOnly)
            }
            .help("Mostrar en Finder")
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
    }

    private var logSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Registro de proceso", systemImage: "terminal")
                    .font(.headline)
                Spacer()
                if !viewModel.logText.isEmpty {
                    Button {
                        viewModel.clearLog()
                    } label: {
                        Label("Limpiar", systemImage: "xmark.circle.fill")
                            .labelStyle(.iconOnly)
                    }
                    .help("Limpiar registro")
                }
            }

            if !viewModel.logText.isEmpty {
                ScrollViewReader { proxy in
                    ScrollView {
                        Text(viewModel.logText)
                            .font(.system(.caption, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .lineLimit(nil)
                            .id("logBottom")
                            .textSelection(.enabled)
                    }
                    .frame(minHeight: 100, maxHeight: 180)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(nsColor: .textBackgroundColor))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.secondary.opacity(0.2))
                    )
                    .onChange(of: viewModel.logText) { _ in
                        withAnimation {
                            proxy.scrollTo("logBottom", anchor: .bottom)
                        }
                    }
                }
            }
        }
    }

    // Helper functions
    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }

        _ = provider.loadObject(ofClass: URL.self) { url, error in
            guard let url = url, error == nil else { return }

            DispatchQueue.main.async {
                if SupportedFileTypes.contentTypes.contains(where: { $0.preferredFilenameExtension == url.pathExtension }) {
                    viewModel.selectedFile = url
                    viewModel.outputFiles = []
                    viewModel.wavFile = nil
                    viewModel.logText = ""
                    viewModel.statusMessage = "Archivo listo: \(url.lastPathComponent)"
                }
            }
        }

        return true
    }

    private func fileIcon(for url: URL) -> String {
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "mp4", "mov", "mkv":
            return "video.fill"
        case "mp3", "m4a", "wav", "aac", "flac", "ogg", "opus":
            return "music.note"
        default:
            return "doc.fill"
        }
    }

    private func fileTypeIcon(for ext: String) -> String {
        switch ext.lowercased() {
        case "txt":
            return "doc.text.fill"
        case "srt", "vtt":
            return "captions.bubble.fill"
        case "wav":
            return "waveform"
        default:
            return "doc.fill"
        }
    }

    private func fileSizeString(for url: URL) -> String {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let fileSize = attributes[.size] as? Int64 else {
            return ""
        }

        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: fileSize)
    }

    private var canReset: Bool {
        guard !viewModel.isProcessing else { return false }
        return viewModel.selectedFile != nil ||
            !viewModel.logText.isEmpty ||
            viewModel.wavFile != nil ||
            !viewModel.outputFiles.isEmpty
    }
}
