@testable import ExFigCLI
@testable import FigmaAPI
import XCTest

// MARK: - BatchContext Storage Tests

final class BatchContextStorageTests: XCTestCase {
    var tempDirectory: URL!

    override func setUp() {
        super.setUp()
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDirectory)
        super.tearDown()
    }

    private static let consumer = ExportConsumer(config: "exfig.pkl", asset: .icons)

    private func makeStore() -> ExportCacheStore {
        var store = ExportCacheStore()
        store.apply(ExportRecord(
            consumer: Self.consumer,
            files: ["fileA": CachedFileInfo(version: "v1", nodeHashes: ["1:1": "hash1"])]
        ))
        return store
    }

    func testStorageIsNilByDefault() {
        XCTAssertNil(BatchContextStorage.context)
    }

    func testStorageCanBeSetViaTaskLocal() {
        let cache = makeStore()
        let cachePath = tempDirectory.appendingPathComponent("test-cache.json")
        let sharedCache = SharedGranularCache(cache: cache, cachePath: cachePath)
        let context = BatchContext(granularCache: sharedCache)

        var capturedHashes: [String: String]?

        BatchSharedState.$current.withValue(BatchSharedState(context: context)) {
            capturedHashes = BatchContextStorage.context?.granularCache?.cache
                .cache(for: Self.consumer).files["fileA"]?.nodeHashes
        }

        XCTAssertEqual(capturedHashes?["1:1"], "hash1")
    }

    func testStorageIsIsolatedBetweenTasks() {
        let cache = makeStore()
        let cachePath = tempDirectory.appendingPathComponent("test-cache.json")
        let sharedCache = SharedGranularCache(cache: cache, cachePath: cachePath)
        let context = BatchContext(granularCache: sharedCache)

        var insideValue: BatchContext?
        var outsideValue: BatchContext?

        BatchSharedState.$current.withValue(BatchSharedState(context: context)) {
            insideValue = BatchContextStorage.context
        }

        outsideValue = BatchContextStorage.context

        XCTAssertNotNil(insideValue)
        XCTAssertNil(outsideValue)
    }

    func testStorageIsAccessibleFromNestedTasks() async {
        let cache = makeStore()
        let cachePath = tempDirectory.appendingPathComponent("test-cache.json")
        let sharedCache = SharedGranularCache(cache: cache, cachePath: cachePath)
        let context = BatchContext(granularCache: sharedCache)

        var capturedFromNestedTask: [String: String]?

        await BatchSharedState.$current.withValue(BatchSharedState(context: context)) {
            await withTaskGroup(of: [String: String]?.self) { group in
                group.addTask {
                    BatchContextStorage.context?.granularCache?.cache
                        .cache(for: Self.consumer).files["fileA"]?.nodeHashes
                }

                for await result in group {
                    capturedFromNestedTask = result
                }
            }
        }

        XCTAssertEqual(capturedFromNestedTask?["1:1"], "hash1")
    }

    func testIsBatchModeReturnsTrueWithAnyContext() {
        let context = BatchContext(versions: PreFetchedFileVersions(versions: [:]))

        BatchSharedState.$current.withValue(BatchSharedState(context: context)) {
            XCTAssertTrue(BatchContextStorage.context?.isBatchMode ?? false)
        }
    }

    func testIsBatchModeReturnsFalseWithEmptyContext() {
        let context = BatchContext()

        BatchSharedState.$current.withValue(BatchSharedState(context: context)) {
            XCTAssertFalse(BatchContextStorage.context?.isBatchMode ?? true)
        }
    }

    func testBatchContextWithAllFieldsPopulated() {
        // Create test data for all four fields
        let versions = PreFetchedFileVersions(versions: [:])
        let components = PreFetchedComponents(components: [:])
        let nodes = PreFetchedNodes(nodes: [:])

        let cache = makeStore()
        let cachePath = tempDirectory.appendingPathComponent("test-cache.json")
        let granularCache = SharedGranularCache(cache: cache, cachePath: cachePath)

        // Create context with all fields
        let context = BatchContext(
            versions: versions,
            components: components,
            granularCache: granularCache,
            nodes: nodes
        )

        BatchSharedState.$current.withValue(BatchSharedState(context: context)) {
            let ctx = BatchContextStorage.context

            // Verify all fields are accessible
            XCTAssertNotNil(ctx?.versions)
            XCTAssertNotNil(ctx?.components)
            XCTAssertNotNil(ctx?.granularCache)
            XCTAssertNotNil(ctx?.nodes)

            // Verify isBatchMode is true
            XCTAssertTrue(ctx?.isBatchMode ?? false)

            // Verify hasGranularCache is true
            XCTAssertTrue(ctx?.hasGranularCache ?? false)
        }
    }
}
