@testable import ExFigCLI
import XCTest

final class ImageTrackingCacheTests: XCTestCase {
    private let cache = ImageTrackingCache(files: [
        "file": CachedFileInfo(version: "v1", nodeHashes: ["1:1": "hash1", "1:2": "hash2"]),
        "noHashes": CachedFileInfo(version: "v1"),
    ])

    // MARK: - Version

    func testNeedsExportComparesTheVersion() {
        XCTAssertTrue(cache.needsExport(fileId: "unknown", currentVersion: "v1"))
        XCTAssertTrue(cache.needsExport(fileId: "file", currentVersion: "v2"))
        XCTAssertFalse(cache.needsExport(fileId: "file", currentVersion: "v1"))
    }

    func testCachedVersion() {
        XCTAssertNil(cache.cachedVersion(for: "unknown"))
        XCTAssertEqual(cache.cachedVersion(for: "file"), "v1")
    }

    // MARK: - Node Hashes

    func testAllNodesChangedWithoutCachedHashes() {
        let changed = cache.changedNodeIds(fileId: "noHashes", currentHashes: ["1:1": "hash1", "1:2": "hash2"])

        XCTAssertEqual(Set(changed), ["1:1", "1:2"])
    }

    func testNoNodeChangedWhenAllHashesMatch() {
        let changed = cache.changedNodeIds(fileId: "file", currentHashes: ["1:1": "hash1", "1:2": "hash2"])

        XCTAssertEqual(changed, [])
    }

    func testChangedAndNewNodes() {
        let changed = cache.changedNodeIds(
            fileId: "file", currentHashes: ["1:1": "hash1", "1:2": "other", "1:3": "hash3"]
        )

        XCTAssertEqual(Set(changed), ["1:2", "1:3"])
    }

    func testDeletedNodesAreNotChanged() {
        XCTAssertEqual(cache.changedNodeIds(fileId: "file", currentHashes: ["1:1": "hash1"]), [])
    }
}
