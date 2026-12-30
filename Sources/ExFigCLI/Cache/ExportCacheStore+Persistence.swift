import ExFigCore
import Foundation
import Logging

extension ExportCacheStore {
    private static let logger = Logger(label: "com.designpipe.exfig.export-cache-store")

    private struct Header: Decodable {
        let schemaVersion: Int
    }

    /// Loads the cache. Returns an empty cache when the file is missing, invalid or from a different schema.
    static func load(from path: URL) -> ExportCacheStore {
        guard FileManager.default.fileExists(atPath: path.path) else {
            return ExportCacheStore()
        }

        do {
            let data = try Data(contentsOf: path)
            let version = try JSONCodec.decode(Header.self, from: data).schemaVersion
            guard version == currentSchemaVersion else {
                logger.info("Cache schema is \(version), not \(currentSchemaVersion): the next export is a full export")
                return ExportCacheStore()
            }
            return try JSONCodec.decode(ExportCacheStore.self, from: data)
        } catch {
            logger.warning(
                "Cache file corrupted or incompatible, starting with empty cache",
                metadata: ["path": "\(path.path)", "error": "\(error.localizedDescription)"]
            )
            return ExportCacheStore()
        }
    }

    func save(to path: URL) throws {
        try JSONCodec.encodePretty(self).write(to: path, options: .atomic)
    }

    /// Resolves cache file path from optional custom path.
    static func resolvePath(customPath: String?) -> URL {
        URL(fileURLWithPath: customPath ?? defaultFileName)
    }
}
