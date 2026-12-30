import Foundation

/// Represents a config file to be processed.
struct ConfigFile {
    /// URL to the config file.
    let url: URL
    /// Display name for the config.
    let name: String

    init(url: URL, name: String? = nil) {
        self.url = url
        self.name = name ?? url.lastPathComponent
    }
}

/// Statistics from an export operation.
struct ExportStats {
    let colors: Int
    let icons: Int
    let images: Int
    let typography: Int

    /// Granular cache statistics (batch mode only).
    let granularCacheStats: GranularCacheStats?

    /// Cache records of the finished exports, one for each asset type (batch mode only).
    let records: [ExportRecord]

    init(
        colors: Int = 0,
        icons: Int = 0,
        images: Int = 0,
        typography: Int = 0,
        granularCacheStats: GranularCacheStats? = nil,
        records: [ExportRecord] = []
    ) {
        self.colors = colors
        self.icons = icons
        self.images = images
        self.typography = typography
        self.granularCacheStats = granularCacheStats
        self.records = records
    }

    static let zero = ExportStats()

    static func + (lhs: ExportStats, rhs: ExportStats) -> ExportStats {
        ExportStats(
            colors: lhs.colors + rhs.colors,
            icons: lhs.icons + rhs.icons,
            images: lhs.images + rhs.images,
            typography: lhs.typography + rhs.typography,
            granularCacheStats: GranularCacheStats.merge(lhs.granularCacheStats, rhs.granularCacheStats),
            records: lhs.records + rhs.records
        )
    }

    static func += (lhs: inout ExportStats, rhs: ExportStats) {
        lhs = lhs + rhs
    }
}

/// Statistics about granular cache effectiveness.
struct GranularCacheStats {
    /// Number of nodes skipped (unchanged).
    let skipped: Int
    /// Number of nodes exported (changed or new).
    let exported: Int

    /// Total nodes processed.
    var total: Int {
        skipped + exported
    }

    /// Merges two stats, returning nil if both are nil.
    static func merge(_ lhs: GranularCacheStats?, _ rhs: GranularCacheStats?) -> GranularCacheStats? {
        switch (lhs, rhs) {
        case let (l?, r?):
            GranularCacheStats(skipped: l.skipped + r.skipped, exported: l.exported + r.exported)
        case let (l?, nil):
            l
        case let (nil, r?):
            r
        case (nil, nil):
            nil
        }
    }
}

/// Result of processing a single config.
enum ConfigResult {
    case success(config: ConfigFile, stats: ExportStats)
    case failure(config: ConfigFile, error: any Error)

    var config: ConfigFile {
        switch self {
        case let .success(config, _), let .failure(config, _):
            config
        }
    }

    var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }

    var stats: ExportStats? {
        if case let .success(_, stats) = self {
            return stats
        }
        return nil
    }

    var error: (any Error)? {
        if case let .failure(_, error) = self {
            return error
        }
        return nil
    }
}

/// Result of batch processing multiple configs.
struct BatchResult {
    /// Results for each config processed.
    let results: [ConfigResult]
    /// Total duration of batch execution.
    let duration: TimeInterval
    /// When the batch started.
    let startTime: Date
    /// When the batch completed.
    let endTime: Date

    /// Turns the results of the given configs into failures.
    /// - Parameter errors: Config path → error.
    func failing(_ errors: [String: any Error]) -> BatchResult {
        let results = results.map { result in
            guard result.isSuccess, let error = errors[result.config.url.path] else { return result }
            return ConfigResult.failure(config: result.config, error: error)
        }
        return BatchResult(results: results, duration: duration, startTime: startTime, endTime: endTime)
    }

    /// Number of successful configs.
    var successCount: Int {
        results.filter(\.isSuccess).count
    }

    /// Number of failed configs.
    var failureCount: Int {
        results.count - successCount
    }

    /// Aggregated stats from all successful configs.
    var totalStats: ExportStats {
        results.compactMap(\.stats).reduce(.zero, +)
    }

    /// Failed configs with their errors.
    var failures: [(config: ConfigFile, error: any Error)] {
        results.compactMap { result in
            if case let .failure(config, error) = result {
                return (config, error)
            }
            return nil
        }
    }

    /// Successful configs with their stats.
    var successes: [(config: ConfigFile, stats: ExportStats)] {
        results.compactMap { result in
            if case let .success(config, stats) = result {
                return (config, stats)
            }
            return nil
        }
    }
}
