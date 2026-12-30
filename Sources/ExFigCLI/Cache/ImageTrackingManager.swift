import FigmaAPI
import Foundation
import Logging

/// Result of checking file versions for changes.
enum VersionCheckResult {
    /// All files have changed or are not in cache, full export needed.
    case exportNeeded(files: [FileVersionInfo])

    /// No files have changed, export can be skipped.
    case noChanges(files: [FileVersionInfo])

    /// Some files changed, some didn't (for multi-file exports).
    case partialChanges(changed: [FileVersionInfo], unchanged: [FileVersionInfo])
}

/// Information about a file's version status.
struct FileVersionInfo {
    let fileId: String
    let fileName: String
    let currentVersion: String
    let cachedVersion: String?
    let needsExport: Bool
}

/// Tracks the Figma file versions that one consumer (config + asset type) exported.
/// Used to skip exports when files haven't changed since last export.
///
/// ## Batch Mode
///
/// When `batchMode` is true, the manager reads the shared cache of the batch and does not write the cache file.
/// `BatchSession` writes it from the records that the export commands return.
final class ImageTrackingManager: @unchecked Sendable {
    private let client: Client
    private let consumer: ExportConsumer
    private let cachePath: URL
    private let logger: Logger
    private var cache: ImageTrackingCache

    /// Whether running in batch mode (defers cache saves).
    let batchMode: Bool

    /// Creates a new tracking manager.
    /// - Parameters:
    ///   - client: Figma API client for fetching file metadata.
    ///   - configPath: Path of the config file (nil uses the default name).
    ///   - asset: The asset type of the export.
    ///   - cachePath: Path to the cache file (nil uses default).
    ///   - logger: Logger for debug output.
    ///   - batchMode: If true, uses shared cache and defers saves.
    init(
        client: Client,
        configPath: String?,
        asset: ExportConsumer.Asset,
        cachePath: String? = nil,
        logger: Logger,
        batchMode: Bool = false
    ) {
        self.client = client
        self.logger = logger
        self.batchMode = batchMode

        // In batch mode, use shared cache if available
        if batchMode, let shared = BatchContextStorage.context?.granularCache {
            self.cachePath = shared.cachePath
            consumer = ExportConsumer(configPath: configPath, asset: asset, cachePath: shared.cachePath)
            cache = shared.cache.cache(for: consumer)
            logger.debug("Using shared granular cache (batch mode)")
        } else {
            let path = ExportCacheStore.resolvePath(customPath: cachePath)
            self.cachePath = path
            consumer = ExportConsumer(configPath: configPath, asset: asset, cachePath: path)
            cache = ExportCacheStore.load(from: path).cache(for: consumer)
        }
    }

    // MARK: - Version Checking

    /// Checks if any of the specified files have changed since last export.
    /// - Parameters:
    ///   - fileIds: List of Figma file IDs to check.
    ///   - force: If true, always returns exportNeeded regardless of cache.
    /// - Returns: Result indicating which files need export.
    func checkForChanges(fileIds: [String], force: Bool = false) async throws -> VersionCheckResult {
        // If force mode, skip cache check entirely
        if force {
            let infos = try await fetchFileVersions(fileIds: fileIds)
            return .exportNeeded(files: infos)
        }

        // Fetch current versions from Figma API
        let infos = try await fetchFileVersions(fileIds: fileIds)

        let changed = infos.filter(\.needsExport)
        let unchanged = infos.filter { !$0.needsExport }

        if changed.isEmpty {
            return .noChanges(files: unchanged)
        } else if unchanged.isEmpty {
            return .exportNeeded(files: changed)
        } else {
            return .partialChanges(changed: changed, unchanged: unchanged)
        }
    }

    /// Fetches file versions in parallel and compares with cache.
    private func fetchFileVersions(fileIds: [String]) async throws -> [FileVersionInfo] {
        try await withThrowingTaskGroup(of: FileVersionInfo.self) { [self] group in
            for fileId in fileIds {
                group.addTask { [fileId] in
                    let metadata = try await self.fetchFileMetadata(fileId: fileId)
                    let cachedVersion = self.cache.cachedVersion(for: fileId)
                    let needsExport = self.cache.needsExport(fileId: fileId, currentVersion: metadata.version)

                    return FileVersionInfo(
                        fileId: fileId,
                        fileName: metadata.name,
                        currentVersion: metadata.version,
                        cachedVersion: cachedVersion,
                        needsExport: needsExport
                    )
                }
            }

            var results: [FileVersionInfo] = []
            for try await info in group {
                results.append(info)
            }
            return results
        }
    }

    /// Fetches file metadata from Figma API or pre-fetched storage.
    ///
    /// In batch mode with `--cache`, file versions are pre-fetched before parallel
    /// config processing. This method checks the pre-fetched storage first to avoid
    /// redundant API calls when multiple configs reference the same file.
    private func fetchFileMetadata(fileId: String) async throws -> FileMetadata {
        // Check pre-fetched versions first (batch optimization)
        if let preFetched = BatchContextStorage.context?.versions,
           let metadata = preFetched.metadata(for: fileId)
        {
            logger.debug("Using pre-fetched version for \(fileId)")
            return metadata
        }

        // Fall back to API request (standalone mode or missing pre-fetch)
        let endpoint = FileMetadataEndpoint(fileId: fileId)
        return try await client.request(endpoint)
    }

    // MARK: - Cache Management

    /// Makes the cache record of a complete export.
    func makeRecord(versions: [FileVersionInfo], nodeHashes: [String: [NodeId: String]] = [:]) -> ExportRecord {
        ExportRecord(consumer: consumer, versions: versions, nodeHashes: nodeHashes)
    }

    /// Saves the record of a complete export. In batch mode, `BatchSession` does this.
    func save(_ record: ExportRecord) throws {
        guard !batchMode else { return }
        try updateStore { $0.apply(record) }
        logger.info("Cache updated at \(cachePath.path)")
    }

    /// Forgets the last export, because a forced export is about to replace its output.
    /// If the forced export fails, the next run must not skip it.
    /// In batch mode, `BatchCore` does this for the cache file.
    ///
    /// - Parameter isFiltered: The export replaces only a part of the assets. The cache file keeps the record.
    func forgetLastExport(isFiltered: Bool = false) throws {
        guard !cache.files.isEmpty else { return }
        cache = ImageTrackingCache()
        guard !batchMode, !isFiltered else { return }
        try updateStore { $0.forget(consumer) }
    }

    /// Changes the cache file. Reads it again first, to keep the exports of the other consumers.
    private func updateStore(_ change: (inout ExportCacheStore) -> Void) throws {
        var store = ExportCacheStore.load(from: cachePath)
        change(&store)
        try store.save(to: cachePath)
    }

    /// Returns the current cache path.
    var currentCachePath: URL {
        cachePath
    }

    /// Creates a GranularCacheManager using this manager's cache.
    func createGranularCacheManager() -> GranularCacheManager {
        GranularCacheManager(client: client, cache: cache)
    }
}

// MARK: - Convenience Extensions

extension ImageTrackingManager {
    /// Checks if files need export based on light and optional dark file IDs.
    /// - Parameters:
    ///   - lightFileId: Light mode file ID.
    ///   - darkFileId: Optional dark mode file ID.
    ///   - force: If true, always returns exportNeeded.
    /// - Returns: Result indicating if export is needed.
    func checkForChanges(
        lightFileId: String,
        darkFileId: String? = nil,
        force: Bool = false
    ) async throws -> VersionCheckResult {
        var fileIds = [lightFileId]
        if let darkFileId, darkFileId != lightFileId {
            fileIds.append(darkFileId)
        }
        return try await checkForChanges(fileIds: fileIds, force: force)
    }
}
