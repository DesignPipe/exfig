import Foundation

/// Exported file versions and node hashes of one consumer.
/// Used to skip exports when files haven't changed since last export.
///
/// `ExportCacheStore` keeps one such cache for each config and asset type.
struct ImageTrackingCache: Hashable {
    /// Cached file versions keyed by file ID.
    var files: [String: CachedFileInfo] = [:]

    /// Checks if file version has changed since last export.
    /// Returns true if export is needed (version changed or file not in cache).
    func needsExport(fileId: String, currentVersion: String) -> Bool {
        cachedVersion(for: fileId) != currentVersion
    }

    /// Returns cached version for a file, if available.
    func cachedVersion(for fileId: String) -> String? {
        files[fileId]?.version
    }

    /// Returns node IDs that have changed compared to cached hashes.
    ///
    /// - Parameters:
    ///   - fileId: The Figma file ID.
    ///   - currentHashes: Map of node ID to current hash for all nodes to export.
    /// - Returns: Array of node IDs that need re-export (new or changed).
    ///            Deleted nodes (in cache but not in currentHashes) are excluded.
    func changedNodeIds(fileId: String, currentHashes: [String: String]) -> [String] {
        guard let cachedHashes = files[fileId]?.nodeHashes else {
            // No cached hashes, all nodes need export
            return Array(currentHashes.keys)
        }
        return currentHashes.filter { cachedHashes[$0.key] != $0.value }.map(\.key)
    }
}

/// Information about a cached Figma file.
struct CachedFileInfo: Codable, Hashable {
    /// Figma file version identifier.
    /// Changes when library is published or version is manually saved.
    let version: String

    /// ISO 8601 timestamp of last successful export.
    let lastExport: String

    /// Optional: file name for debugging/display purposes.
    let fileName: String?

    /// Optional: per-node content hashes for granular change detection.
    /// Maps node ID (e.g., "1:23") to FNV-1a 64-bit hash hex string.
    /// Only populated when `--experimental-granular-cache` is used.
    var nodeHashes: [String: String]?

    init(
        version: String,
        lastExport: Date = Date(),
        fileName: String? = nil,
        nodeHashes: [String: String]? = nil
    ) {
        self.version = version
        self.lastExport = ISO8601DateFormatter().string(from: lastExport)
        self.fileName = fileName
        self.nodeHashes = nodeHashes
    }
}
