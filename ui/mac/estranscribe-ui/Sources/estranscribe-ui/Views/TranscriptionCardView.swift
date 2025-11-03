import SwiftUI

struct TranscriptionCardView: View {
    let item: TranscriptionItem
    let isSelected: Bool
    @State private var preview: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Encabezado con nombre y fecha
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "doc.text.fill")
                    .foregroundStyle(isSelected ? .white : .blue)
                    .font(.body)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.nombre)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text(item.fechaRelativa)
                        .font(.caption)
                        .foregroundStyle(isSelected ? .white.opacity(0.8) : .secondary)
                }

                Spacer()
            }

            // Preview del contenido
            if !preview.isEmpty {
                Text(preview)
                    .font(.caption)
                    .foregroundStyle(isSelected ? .white.opacity(0.7) : .secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }

            // Footer con metadata
            HStack {
                Label(item.tamañoFormateado, systemImage: "doc")
                    .font(.caption2)
                    .foregroundStyle(isSelected ? .white.opacity(0.6) : .secondary.opacity(0.6))

                Spacer()

                if item.rutaAudioOriginal != nil {
                    Image(systemName: "waveform")
                        .font(.caption2)
                        .foregroundStyle(isSelected ? .white.opacity(0.6) : .secondary.opacity(0.6))
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isSelected ? Color.accentColor : Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(
                    isSelected ? Color.clear : Color.secondary.opacity(0.2),
                    lineWidth: 1
                )
        )
        .contentShape(Rectangle())
        .onAppear {
            // Cargar preview asíncronamente
            Task {
                preview = await Task.detached {
                    item.cargarPreview()
                }.value
            }
        }
    }
}
