import Foundation

/// The cache file: which version of each Figma file each consumer exported.
///
/// Schema versions:
/// - v1, v2: one version for each Figma file, shared by all configs and asset types.
///   Such a cache does not say who exported the file, so `load(from:)` ignores it.
///   The first export after the update is a full export.
/// - v3: one version for each consumer and Figma file.
struct ExportCacheStore: Codable, Hashable {
    static let currentSchemaVersion = 3
    static let defaultFileName = ".exfig-cache.json"

    let schemaVersion: Int

    /// Config key → asset type → Figma file ID → exported version.
    private(set) var exports: [String: [String: [String: CachedFileInfo]]] = [:]

    init() {
        schemaVersion = Self.currentSchemaVersion
    }

    /// The part of the cache that belongs to one consumer.
    func cache(for consumer: ExportConsumer) -> ImageTrackingCache {
        ImageTrackingCache(files: exports[consumer.config]?[consumer.asset.rawValue] ?? [:])
    }

    /// Saves the result of a complete export. The record replaces the previous one.
    mutating func apply(_ record: ExportRecord) {
        exports[record.consumer.config, default: [:]][record.consumer.asset.rawValue] = record.files
    }

    /// Forgets one export. Call it before an export that can replace an up-to-date output.
    mutating func forget(_ consumer: ExportConsumer) {
        exports[consumer.config]?[consumer.asset.rawValue] = nil
    }

    /// Forgets all exports of a config.
    mutating func forget(config: String) {
        exports[config] = nil
    }

    /// Whether each export of the config that uses the file has this version.
    func isUpToDate(fileId: String, version: String, config: String) -> Bool {
        let versions = (exports[config] ?? [:]).values.compactMap { $0[fileId]?.version }
        return !versions.isEmpty && versions.allSatisfy { $0 == version }
    }
}
