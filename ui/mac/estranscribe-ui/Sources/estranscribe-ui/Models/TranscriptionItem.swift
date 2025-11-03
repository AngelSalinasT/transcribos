import Foundation

struct TranscriptionItem: Identifiable, Hashable, Sendable {
    let id: UUID
    let nombre: String
    let fecha: Date
    let rutaTxt: URL
    let rutaSrt: URL
    let rutaAudioOriginal: URL?
    let tamaño: Int64
    let añoMes: String // "2025/octubre"

    init(
        id: UUID = UUID(),
        nombre: String,
        fecha: Date,
        rutaTxt: URL,
        rutaSrt: URL,
        rutaAudioOriginal: URL? = nil,
        tamaño: Int64,
        añoMes: String
    ) {
        self.id = id
        self.nombre = nombre
        self.fecha = fecha
        self.rutaTxt = rutaTxt
        self.rutaSrt = rutaSrt
        self.rutaAudioOriginal = rutaAudioOriginal
        self.tamaño = tamaño
        self.añoMes = añoMes
    }

    // Computed properties
    var fechaRelativa: String {
        let calendar = Calendar.current
        let now = Date()

        if calendar.isDateInToday(fecha) {
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm"
            return "Hoy a las \(formatter.string(from: fecha))"
        } else if calendar.isDateInYesterday(fecha) {
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm"
            return "Ayer a las \(formatter.string(from: fecha))"
        } else if let daysAgo = calendar.dateComponents([.day], from: fecha, to: now).day, daysAgo < 7 {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "es_ES")
            formatter.dateFormat = "EEEE HH:mm"
            return formatter.string(from: fecha)
        } else {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "es_ES")
            formatter.dateFormat = "d MMM yyyy"
            return formatter.string(from: fecha)
        }
    }

    var tamañoFormateado: String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: tamaño)
    }

    // Load preview (first 150 characters)
    func cargarPreview() -> String {
        guard let contenido = try? String(contentsOf: rutaTxt, encoding: .utf8) else {
            return "No se pudo cargar el contenido"
        }
        let preview = String(contenido.prefix(150))
        return preview.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // Load full content
    func cargarContenidoCompleto() -> String {
        guard let contenido = try? String(contentsOf: rutaTxt, encoding: .utf8) else {
            return "No se pudo cargar el contenido"
        }
        return contenido
    }

    // Check if matches search query
    func matches(query: String) -> Bool {
        guard !query.isEmpty else { return true }

        let lowercasedQuery = query.lowercased()

        // Search in filename
        if nombre.lowercased().contains(lowercasedQuery) {
            return true
        }

        // Search in content
        if let contenido = try? String(contentsOf: rutaTxt, encoding: .utf8),
           contenido.lowercased().contains(lowercasedQuery) {
            return true
        }

        return false
    }
}

// Extension for date filtering
extension TranscriptionItem {
    enum DateFilter: String, CaseIterable {
        case today = "Hoy"
        case thisWeek = "Esta semana"
        case thisMonth = "Este mes"
        case thisYear = "Este año"
        case all = "Todas"

        func matches(date: Date) -> Bool {
            let calendar = Calendar.current
            let now = Date()

            switch self {
            case .today:
                return calendar.isDateInToday(date)
            case .thisWeek:
                guard let weekAgo = calendar.date(byAdding: .day, value: -7, to: now) else { return false }
                return date >= weekAgo
            case .thisMonth:
                return calendar.isDate(date, equalTo: now, toGranularity: .month)
            case .thisYear:
                return calendar.isDate(date, equalTo: now, toGranularity: .year)
            case .all:
                return true
            }
        }
    }
}
