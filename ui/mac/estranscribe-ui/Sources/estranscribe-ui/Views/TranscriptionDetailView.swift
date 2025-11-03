import SwiftUI
import AppKit

struct TranscriptionDetailView: View {
    let item: TranscriptionItem
    @State private var contenido: String = ""
    @State private var isLoadingContent = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header con metadata
                headerSection

                Divider()

                // Contenido de la transcripción
                if isLoadingContent {
                    loadingView
                } else {
                    contentSection
                }
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .toolbar {
            ToolbarItemGroup {
                actionButtons
            }
        }
        .task {
            await cargarContenido()
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Título
            HStack {
                Image(systemName: "doc.text.fill")
                    .font(.title2)
                    .foregroundStyle(.blue)

                Text(item.nombre)
                    .font(.title2)
                    .fontWeight(.bold)
            }

            // Metadata
            HStack(spacing: 16) {
                Label(item.fechaRelativa, systemImage: "calendar")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Label(item.tamañoFormateado, systemImage: "doc")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if item.rutaAudioOriginal != nil {
                    Label("Audio disponible", systemImage: "waveform")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            // Ruta
            Text(item.añoMes)
                .font(.caption)
                .foregroundStyle(.secondary.opacity(0.6))
        }
    }

    private var contentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Transcripción")
                    .font(.headline)
                Spacer()
                Text("\(contenido.split(separator: " ").count) palabras")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(contenido)
                .font(.body)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(nsColor: .textBackgroundColor))
                )
        }
    }

    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Cargando contenido...")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 40)
    }

    @ViewBuilder
    private var actionButtons: some View {
        Button {
            copyToClipboard()
        } label: {
            Label("Copiar", systemImage: "doc.on.doc")
        }
        .help("Copiar texto al portapapeles")

        Button {
            shareTranscription()
        } label: {
            Label("Compartir", systemImage: "square.and.arrow.up")
        }
        .help("Compartir transcripción")

        Button {
            revealInFinder()
        } label: {
            Label("Mostrar en Finder", systemImage: "folder")
        }
        .help("Mostrar archivo en Finder")

        if let audioURL = item.rutaAudioOriginal {
            Button {
                openAudio(audioURL)
            } label: {
                Label("Abrir Audio", systemImage: "waveform")
            }
            .help("Abrir archivo de audio")
        }
    }

    // MARK: - Actions

    private func cargarContenido() async {
        isLoadingContent = true
        contenido = await Task.detached {
            item.cargarContenidoCompleto()
        }.value
        isLoadingContent = false
    }

    private func copyToClipboard() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(contenido, forType: .string)
    }

    private func shareTranscription() {
        let picker = NSSharingServicePicker(items: [item.rutaTxt])
        if let view = NSApp.keyWindow?.contentView {
            picker.show(relativeTo: .zero, of: view, preferredEdge: .minY)
        }
    }

    private func revealInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([item.rutaTxt])
    }

    private func openAudio(_ url: URL) {
        NSWorkspace.shared.open(url)
    }
}
