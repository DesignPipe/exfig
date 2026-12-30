import Foundation

/// The cache that all configs of a batch read.
///
/// Workers only read this snapshot. They return an `ExportRecord` in `ExportStats`,
/// and `BatchSession` is the only one that writes the cache file.
/// Thus parallel workers cannot overwrite the results of each other.
struct SharedGranularCache {
    let cache: ExportCacheStore
    let cachePath: URL
}
