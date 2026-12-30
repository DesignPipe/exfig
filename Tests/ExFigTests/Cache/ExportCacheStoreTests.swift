@testable import ExFigCLI
import XCTest

final class ExportCacheStoreTests: XCTestCase {
    private var directory: URL!
    private var path: URL {
        directory.appendingPathComponent("cache.json")
    }

    private let icons = ExportConsumer(config: "a.pkl", asset: .icons)
    private let images = ExportConsumer(config: "a.pkl", asset: .images)
    private let otherIcons = ExportConsumer(config: "b.pkl", asset: .icons)

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - Consumers

    func testARecordBelongsToOneConsumer() {
        var store = ExportCacheStore()
        store.apply(record(icons, version: "v1"))

        XCTAssertEqual(store.cache(for: icons).cachedVersion(for: "file"), "v1")
        XCTAssertNil(store.cache(for: images).cachedVersion(for: "file"))
        XCTAssertNil(store.cache(for: otherIcons).cachedVersion(for: "file"))
    }

    /// Hashes from an older version can hide a change, so a record without hashes removes them.
    func testARecordReplacesVersionsAndHashes() {
        var store = ExportCacheStore()
        store.apply(record(icons, version: "v1", hashes: ["1:1": "old"]))
        store.apply(record(icons, version: "v2"))

        let info = store.cache(for: icons).files["file"]
        XCTAssertEqual(info?.version, "v2")
        XCTAssertNil(info?.nodeHashes)
    }

    func testForget() {
        var store = ExportCacheStore()
        [icons, images, otherIcons].forEach { store.apply(record($0, version: "v1")) }

        store.forget(icons)
        XCTAssertTrue(store.cache(for: icons).files.isEmpty)
        XCTAssertFalse(store.cache(for: images).files.isEmpty)

        store.forget(config: "a.pkl")
        XCTAssertTrue(store.cache(for: images).files.isEmpty)
        XCTAssertFalse(store.cache(for: otherIcons).files.isEmpty)
    }

    func testAConfigIsUpToDateOnlyWhenEachAssetTypeIs() {
        var store = ExportCacheStore()
        XCTAssertFalse(store.isUpToDate(fileId: "file", version: "v2", config: "a.pkl"))

        store.apply(record(icons, version: "v2"))
        XCTAssertTrue(store.isUpToDate(fileId: "file", version: "v2", config: "a.pkl"))
        XCTAssertFalse(store.isUpToDate(fileId: "file", version: "v2", config: "b.pkl"))

        store.apply(record(images, version: "v1"))
        XCTAssertFalse(store.isUpToDate(fileId: "file", version: "v2", config: "a.pkl"))
    }

    // MARK: - Persistence

    func testSaveAndLoad() throws {
        var store = ExportCacheStore()
        store.apply(record(icons, version: "v1", hashes: ["1:1": "hash"]))
        try store.save(to: path)

        XCTAssertEqual(ExportCacheStore.load(from: path), store)
    }

    func testAMissingOrInvalidFileGivesAnEmptyCache() throws {
        XCTAssertEqual(ExportCacheStore.load(from: path), ExportCacheStore())

        try Data("invalid json".utf8).write(to: path)
        XCTAssertEqual(ExportCacheStore.load(from: path), ExportCacheStore())
    }

    /// The old cache does not say who exported the file, so it cannot be used.
    func testAnOlderSchemaGivesAnEmptyCache() throws {
        for version in 1 ... 2 {
            let json = """
            {"schemaVersion": \(version), "files": {"file": {"version": "v1", "lastExport": "2025-01-01T00:00:00Z"}}}
            """
            try Data(json.utf8).write(to: path)
            XCTAssertEqual(ExportCacheStore.load(from: path), ExportCacheStore())
        }
    }

    func testResolvePath() {
        XCTAssertEqual(ExportCacheStore.resolvePath(customPath: nil).lastPathComponent, ".exfig-cache.json")
        XCTAssertEqual(ExportCacheStore.resolvePath(customPath: "/custom/cache.json").path, "/custom/cache.json")
    }

    // MARK: - Config Key

    /// `exfig icons` gets a relative path and `exfig batch` gets an absolute path.
    func testRelativeAndAbsolutePathsGiveOneKey() {
        let root = directory.path
        let cache = path
        func key(_ config: String) -> String {
            ExportConsumer.configKey(for: config, cachePath: cache, workingDirectory: root)
        }
        XCTAssertEqual(key("exfig.pkl"), "exfig.pkl")
        XCTAssertEqual(key("./exfig.pkl"), "exfig.pkl")
        XCTAssertEqual(key(root + "/exfig.pkl"), "exfig.pkl")
        XCTAssertEqual(key(root + "/configs/a.pkl"), "configs/a.pkl")
    }

    func testAConfigOutsideTheCacheDirectoryHasARelativeKey() {
        let root = directory.path + "/app"
        let cache = URL(fileURLWithPath: root + "/cache.json")
        func key(_ config: String) -> String {
            ExportConsumer.configKey(for: config, cachePath: cache, workingDirectory: root)
        }
        let config = directory.path + "/shared/a.pkl"
        XCTAssertEqual(key(config), "../shared/a.pkl")
    }

    private func record(
        _ consumer: ExportConsumer, version: String, hashes: [String: String]? = nil
    ) -> ExportRecord {
        ExportRecord(consumer: consumer, files: ["file": CachedFileInfo(version: version, nodeHashes: hashes)])
    }
}
