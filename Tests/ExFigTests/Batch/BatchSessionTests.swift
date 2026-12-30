@testable import ExFigCLI
import XCTest

/// `BatchSession` with real files.
final class BatchSessionTests: XCTestCase {
    private var directory: URL!
    private var cachePath: URL {
        directory.appendingPathComponent("cache.json")
    }

    private let info = CachedFileInfo(version: "v1", lastExport: Date(timeIntervalSince1970: 0))

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
    }

    /// Two configs read one Figma file. The export of B fails, so the next run must not skip B.
    func testAFailedConfigIsNotUpToDate() async throws {
        let session = makeSession()
        await session.send(started())
        await session.send(.exported(config: "a", records: [record("a")], needsSharedFiles: false))
        await session.send(.failed(config: "b"))
        await session.send(.sharedFilesWritten(failed: [], incomplete: []))
        await session.send(.finished)

        let cache = ExportCacheStore.load(from: cachePath)
        XCTAssertTrue(cache.isUpToDate(fileId: "file", version: "v1", config: "a"))
        XCTAssertFalse(cache.isUpToDate(fileId: "file", version: "v1", config: "b"))
        let checkpoint = try XCTUnwrap(BatchCheckpoint.load(from: directory))
        XCTAssertEqual(checkpoint.completedConfigs, ["a"])
        XCTAssertEqual(checkpoint.failedConfigs, ["b"])
    }

    /// The process stops after the first config: its result is already on the disk.
    func testEachResultIsSavedImmediately() async throws {
        let session = makeSession()
        await session.send(started())
        await session.send(.exported(config: "a", records: [record("a")], needsSharedFiles: false))

        XCTAssertTrue(ExportCacheStore.load(from: cachePath).isUpToDate(fileId: "file", version: "v1", config: "a"))
        XCTAssertEqual(try BatchCheckpoint.load(from: directory)?.completedConfigs, ["a"])
    }

    func testAConfigWithSharedFilesWaitsForThem() async throws {
        let session = makeSession()
        await session.send(started())
        await session.send(.exported(config: "a", records: [record("a")], needsSharedFiles: true))
        await session.send(.exported(config: "b", records: [record("b")], needsSharedFiles: false))
        XCTAssertEqual(try BatchCheckpoint.load(from: directory)?.completedConfigs, ["b"])

        await session.send(.sharedFilesWritten(failed: [], incomplete: []))
        await session.send(.finished)

        XCTAssertTrue(ExportCacheStore.load(from: cachePath).isUpToDate(fileId: "file", version: "v1", config: "a"))
        XCTAssertNil(try BatchCheckpoint.load(from: directory))
    }

    func testAForcedStartForgetsTheConfigs() async {
        var cache = ExportCacheStore()
        ["a", "b", "other"].forEach { cache.apply(record($0)) }

        await makeSession().send(.started(configs: ["a", "b"], completed: [], cache: cache, forgotten: ["a", "b"]))

        let saved = ExportCacheStore.load(from: cachePath)
        XCTAssertEqual(Set(saved.exports.keys), ["other"])
    }

    func testABatchWithoutTheCacheWritesNoCacheFile() async {
        let session = makeSession()
        await session.send(.started(configs: ["a"], completed: [], cache: nil, forgotten: []))
        await session.send(.exported(config: "a", records: [], needsSharedFiles: false))

        XCTAssertFalse(FileManager.default.fileExists(atPath: cachePath.path))
    }

    // MARK: - Pre-fetch

    /// B failed at this version and A did not: the components of the file are necessary again.
    func testComponentsAreNecessaryWhenOneConfigIsNotUpToDate() {
        var cache = ExportCacheStore()
        cache.apply(record("a.pkl"))
        let urls = ["a.pkl", "b.pkl"].map { URL(fileURLWithPath: $0) }

        XCTAssertEqual(filesNeedingComponents([urls[0]: ["file"]], cache: cache), [])
        XCTAssertEqual(filesNeedingComponents([urls[0]: ["file"], urls[1]: ["file"]], cache: cache), ["file"])
    }

    // MARK: - Helpers

    private func filesNeedingComponents(_ configs: [URL: Set<String>], cache: ExportCacheStore) -> Set<String> {
        let shared = SharedGranularCache(cache: cache, cachePath: ExportCacheStore.resolvePath(customPath: nil))
        return FileVersionPreFetcher.determineFilesNeedingComponents(
            versions: PreFetchedFileVersions(versions: ["file": .make(name: "File", version: "v1")]),
            configFileIds: configs, cache: shared, verbose: false,
            ui: TerminalUI(outputMode: .quiet)
        )
    }

    private func makeSession() -> BatchSession {
        BatchSession(
            checkpoint: BatchCheckpoint(requestedPaths: ["a", "b"]), directory: directory,
            cachePath: cachePath, ui: TerminalUI(outputMode: .quiet)
        )
    }

    private func started() -> BatchCore.Event {
        .started(configs: ["a", "b"], completed: [], cache: ExportCacheStore(), forgotten: [])
    }

    private func record(_ config: String) -> ExportRecord {
        ExportRecord(consumer: ExportConsumer(config: config, asset: .icons), files: ["file": info])
    }
}
