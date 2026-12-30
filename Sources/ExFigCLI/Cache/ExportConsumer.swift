import Foundation

/// The owner of one exported output: one config and one asset type.
///
/// Many consumers can read the same Figma file.
/// The cache stores the exported version for each consumer,
/// because the export of one consumer says nothing about the output of the others.
struct ExportConsumer: Hashable {
    enum Asset: String, CaseIterable {
        case colors
        case icons
        case images
        case typography

        /// Name for messages, for example "Icons".
        var title: String {
            rawValue.capitalized
        }
    }

    /// Key of the config, see `configKey(for:cachePath:workingDirectory:)`.
    let config: String
    let asset: Asset

    init(config: String, asset: Asset) {
        self.config = config
        self.asset = asset
    }

    init(configPath: String?, asset: Asset, cachePath: URL) {
        config = Self.configKey(for: configPath ?? ExFigOptions.defaultConfigFilename, cachePath: cachePath)
        self.asset = asset
    }

    /// Path of the config relative to the directory of the cache file.
    ///
    /// - `exfig icons` gets a relative path and `exfig batch` gets an absolute path. One key lets them share the cache.
    /// - Projects that share one cache file have different keys, although each one has an `exfig.pkl`.
    /// - The key stays valid when CI restores the project in a different directory.
    static func configKey(
        for path: String,
        cachePath: URL,
        workingDirectory: String = FileManager.default.currentDirectoryPath
    ) -> String {
        let file = URL(
            fileURLWithPath: path, relativeTo: URL(fileURLWithPath: workingDirectory, isDirectory: true)
        ).absoluteURL
        let base = directoryComponents(of: cachePath)
        let parent = directoryComponents(of: file)

        let common = zip(base, parent).prefix { $0 == $1 }.count
        guard common > 0 else { return file.path }
        let steps = Array(repeating: "..", count: base.count - common) + parent.dropFirst(common)
        return (steps + [file.lastPathComponent]).joined(separator: "/")
    }

    private static func directoryComponents(of file: URL) -> [String] {
        file.absoluteURL.deletingLastPathComponent().standardizedFileURL.resolvingSymlinksInPath().pathComponents
    }
}

/// The result of one complete export: the versions and the node hashes that the output now has.
struct ExportRecord: Hashable {
    let consumer: ExportConsumer
    let files: [String: CachedFileInfo]

    init(consumer: ExportConsumer, files: [String: CachedFileInfo]) {
        self.consumer = consumer
        self.files = files
    }

    /// - Parameters:
    ///   - versions: All Figma files that the consumer uses.
    ///   - nodeHashes: Node hashes for each file. A file without hashes gets no hashes in the cache.
    ///   - date: Time of the export.
    init(
        consumer: ExportConsumer,
        versions: [FileVersionInfo],
        nodeHashes: [String: [String: String]] = [:],
        date: Date = Date()
    ) {
        let files = versions.map { info in
            let hashes = nodeHashes[info.fileId].flatMap { $0.isEmpty ? nil : $0 }
            return (info.fileId, CachedFileInfo(
                version: info.currentVersion, lastExport: date, fileName: info.fileName, nodeHashes: hashes
            ))
        }
        self.init(consumer: consumer, files: Dictionary(files) { _, new in new })
    }
}
