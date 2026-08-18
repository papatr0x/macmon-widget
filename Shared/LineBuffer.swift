import Foundation

/// Accumulates piped bytes and hands back whole newline-terminated lines,
/// holding any trailing partial line until the rest of it arrives.
///
/// One instance per launched process, captured by that process's readability
/// handler: a partial line left behind by a dead macmon can never bleed into
/// the next launch, and two handlers can never share state. FileHandle
/// serializes callbacks per handle, so no extra locking is needed.
final class LineBuffer {
    private var data = Data()
    private static let newline = Data([0x0A])

    func lines(appending chunk: Data) -> [String] {
        data.append(chunk)
        var lines: [String] = []
        while let newline = data.range(of: Self.newline) {
            let lineData = data.subdata(in: data.startIndex..<newline.lowerBound)
            data.removeSubrange(data.startIndex..<newline.upperBound)
            if let line = String(data: lineData, encoding: .utf8), !line.isEmpty {
                lines.append(line)
            }
        }
        return lines
    }
}
