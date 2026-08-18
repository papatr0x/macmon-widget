import Foundation

enum MacmonStore {
    private static let parseDecoder: JSONDecoder = {
        let decoder = JSONDecoder()
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let fallbackFormatter = ISO8601DateFormatter()
        fallbackFormatter.formatOptions = [.withInternetDateTime]
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            if let date = isoFormatter.date(from: raw) { return date }
            if let date = fallbackFormatter.date(from: raw) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date: \(raw)")
        }
        return decoder
    }()

    /// Parses one JSON line emitted by `macmon pipe` into a snapshot.
    static func parse(line: String) -> MacmonSnapshot? {
        guard let data = line.data(using: .utf8) else { return nil }
        return try? parseDecoder.decode(MacmonSnapshot.self, from: data)
    }
}
