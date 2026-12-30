@testable import ExFigCLI
@testable import FigmaAPI
import Logging
import XCTest

final class ImageTrackingManagerBatchModeTests: XCTestCase {
    private var directory: URL!
    private var client: MockClient!
    private var path: URL {
        directory.appendingPathComponent("cache.json")
    }

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        client = MockClient()
        client.setResponse(FileMetadata.make(name: "File", version: "v1"), for: FileMetadataEndpoint.self)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - Standalone

    /// `exfig icons --cache` and then `exfig images --cache`, with one Figma file.
    func testIconsDoNotHideImages() async throws {
        try await export(manager(.icons))

        try await assertNeedsExport(manager(.images), true)
        try await assertNeedsExport(manager(.icons), false)
    }

    func testTheSecondExportKeepsTheRecordOfTheFirst() async throws {
        let icons = manager(.icons)
        let images = manager(.images)
        try await export(icons)
        try await export(images)

        try await assertNeedsExport(manager(.icons), false)
        try await assertNeedsExport(manager(.images), false)
    }

    /// A forced export that fails must not leave "up to date" in the cache.
    func testAForcedExportForgetsTheLastExport() async throws {
        try await export(manager(.icons))
        try await export(manager(.images))

        try manager(.icons).forgetLastExport()

        try await assertNeedsExport(manager(.icons), true)
        try await assertNeedsExport(manager(.images), false)
    }

    func testAFilteredExportLeavesTheCacheUnchanged() async throws {
        let manager = manager(.icons)
        let versions = try await changes(manager)

        XCTAssertNil(try VersionTrackingHelper.recordExport(manager: manager, versions: versions, filter: "home"))

        try await assertNeedsExport(self.manager(.icons), true)
    }

    func testNodeHashesAreSaved() async throws {
        let manager = manager(.icons)
        let versions = try await changes(manager)
        _ = try VersionTrackingHelper.recordExport(
            manager: manager, versions: versions, nodeHashes: ["file": ["1:1": "hash"]]
        )

        let cache = ExportCacheStore.load(from: path).cache(for: consumer(.icons))
        XCTAssertEqual(cache.files["file"]?.nodeHashes, ["1:1": "hash"])
    }

    // MARK: - Batch

    func testABatchManagerReturnsTheRecordAndDoesNotWrite() async throws {
        let manager = manager(.icons, batchMode: true)
        let versions = try await changes(manager)

        let record = try VersionTrackingHelper.recordExport(manager: manager, versions: versions)

        XCTAssertEqual(record?.consumer, consumer(.icons))
        XCTAssertEqual(record?.files["file"]?.version, "v1")
        XCTAssertFalse(FileManager.default.fileExists(atPath: path.path))
    }

    func testABatchManagerReadsTheSharedCache() async throws {
        var store = ExportCacheStore()
        store.apply(ExportRecord(consumer: consumer(.icons), files: ["file": CachedFileInfo(version: "v1")]))
        let shared = directory.appendingPathComponent("shared.json")
        let context = BatchContext(granularCache: SharedGranularCache(cache: store, cachePath: shared))

        try await BatchSharedState.$current.withValue(BatchSharedState(context: context)) {
            let icons = manager(.icons, batchMode: true)
            XCTAssertEqual(icons.currentCachePath, shared)
            try await assertNeedsExport(icons, false)
            try await assertNeedsExport(manager(.images, batchMode: true), true)
        }
    }

    func testABatchManagerWithoutASharedCacheUsesItsOwnPath() {
        XCTAssertEqual(manager(.icons, batchMode: true).currentCachePath.path, path.path)
        XCTAssertTrue(manager(.icons, batchMode: true).batchMode)
        XCTAssertFalse(manager(.icons).batchMode)
    }

    // MARK: - Helpers

    private func consumer(_ asset: ExportConsumer.Asset) -> ExportConsumer {
        ExportConsumer(config: "exfig.pkl", asset: asset)
    }

    private func manager(_ asset: ExportConsumer.Asset, batchMode: Bool = false) -> ImageTrackingManager {
        ImageTrackingManager(
            client: client, consumer: consumer(asset), cachePath: path.path,
            logger: Logger(label: "test"), batchMode: batchMode
        )
    }

    private func changes(_ manager: ImageTrackingManager) async throws -> [FileVersionInfo] {
        guard case let .exportNeeded(files) = try await manager.checkForChanges(fileIds: ["file"]) else { return [] }
        return files
    }

    private func export(_ manager: ImageTrackingManager) async throws {
        _ = try await VersionTrackingHelper.recordExport(manager: manager, versions: changes(manager))
    }

    private func assertNeedsExport(
        _ manager: ImageTrackingManager, _ expected: Bool, line: UInt = #line
    ) async throws {
        let needsExport = try await !changes(manager).isEmpty
        XCTAssertEqual(needsExport, expected, line: line)
    }
}
