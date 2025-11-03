import SwiftUI

struct LibrarySidebarView: View {
    @ObservedObject var libraryManager: TranscriptionLibraryManager
    @Binding var seleccionada: TranscriptionItem?
    @State private var busqueda: String = ""
    @State private var filtroFecha: TranscriptionItem.DateFilter = .all

    var transcripcionesFiltradas: [TranscriptionItem] {
        libraryManager.filtrarTranscripciones(busqueda: busqueda, filtroFecha: filtroFecha)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerSection

            Divider()

            // Search bar
            searchSection

            // Date filter
            dateFilterSection

            Divider()

            // Transcriptions list
            if libraryManager.isLoading {
                loadingView
            } else if transcripcionesFiltradas.isEmpty {
                emptyView
            } else {
                transcriptionsList
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var headerSection: some View {
        HStack {
            Label("Biblioteca", systemImage: "books.vertical.fill")
                .font(.headline)
            Spacer()
            Text("\(transcripcionesFiltradas.count)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(Color.secondary.opacity(0.2))
                )
        }
        .padding()
    }

    private var searchSection: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)

            TextField("Buscar transcripciones...", text: $busqueda)
                .textFieldStyle(.plain)

            if !busqueda.isEmpty {
                Button {
                    busqueda = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(nsColor: .textBackgroundColor))
        )
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private var dateFilterSection: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TranscriptionItem.DateFilter.allCases, id: \.self) { filtro in
                    Button {
                        filtroFecha = filtro
                    } label: {
                        Text(filtro.rawValue)
                            .font(.caption)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(filtroFecha == filtro ? Color.accentColor : Color.secondary.opacity(0.15))
                            )
                            .foregroundStyle(filtroFecha == filtro ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    private var transcriptionsList: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(transcripcionesFiltradas) { item in
                    Button {
                        seleccionada = item
                    } label: {
                        TranscriptionCardView(
                            item: item,
                            isSelected: seleccionada?.id == item.id
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
        }
    }

    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Cargando transcripciones...")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyView: some View {
        VStack(spacing: 12) {
            Image(systemName: busqueda.isEmpty ? "tray" : "magnifyingglass")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)

            Text(busqueda.isEmpty ? "No hay transcripciones" : "No se encontraron resultados")
                .font(.headline)

            if !busqueda.isEmpty {
                Text("Intenta con otros términos de búsqueda")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}
