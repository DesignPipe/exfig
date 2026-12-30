import Foundation

/// Removes the output of the previous export, at most one time for each directory.
///
/// Entries of one export run in parallel and can share a directory.
/// Without this memory, the last entry deletes the files that the other entries wrote.
///
/// Call `clean(_:)` only when the new files are ready: after the download and the conversion.
/// Then a failure before that point keeps the previous output.
public final class OutputDirectoryCleaner: @unchecked Sendable {
    private let lock = NSLock()
    /// Path components of each directory that this export cleaned.
    private var cleaned: [[String]] = []

    public init() {}

    /// Removes `directory`, except the parts that this export already cleaned.
    public func clean(_ directory: URL) {
        lock.lock()
        defer { lock.unlock() }

        let target = directory.standardizedFileURL
        let path = target.pathComponents
        guard !cleaned.contains(where: { path.starts(with: $0) }) else { return }

        remove(target, keeping: cleaned.filter { $0.starts(with: path) })
        cleaned.append(path)
    }

    private func remove(_ url: URL, keeping kept: [[String]]) {
        guard !kept.isEmpty else {
            try? FileManager.default.removeItem(at: url)
            return
        }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
        for name in names {
            let child = url.appendingPathComponent(name)
            let path = child.pathComponents
            guard !kept.contains(path) else { continue }
            remove(child, keeping: kept.filter { $0.starts(with: path) })
        }
    }
}
