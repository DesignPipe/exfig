import ExFigCore
import Foundation
import XCTest

final class OutputDirectoryCleanerTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: root)
    }

    func testRemovesTheOldOutput() throws {
        try write("icons/old.svg")
        OutputDirectoryCleaner().clean(url("icons"))
        XCTAssertFalse(exists("icons"))
    }

    func testSecondEntryKeepsTheFilesOfTheFirstEntry() throws {
        let cleaner = OutputDirectoryCleaner()
        try write("icons/old.svg")
        cleaner.clean(url("icons"))
        try write("icons/first.svg")

        cleaner.clean(url("icons"))
        cleaner.clean(url("icons/nested"))

        XCTAssertTrue(exists("icons/first.svg"))
        XCTAssertFalse(exists("icons/old.svg"))
    }

    func testParentKeepsTheCleanedChild() throws {
        let cleaner = OutputDirectoryCleaner()
        try write("icons/a/b/old.svg")
        try write("icons/a/old.svg")
        try write("icons/old.svg")
        cleaner.clean(url("icons/a/b"))
        try write("icons/a/b/new.svg")

        cleaner.clean(url("icons"))

        XCTAssertTrue(exists("icons/a/b/new.svg"))
        XCTAssertFalse(exists("icons/a/b/old.svg"))
        XCTAssertFalse(exists("icons/a/old.svg"))
        XCTAssertFalse(exists("icons/old.svg"))
    }

    func testSimilarNameIsADifferentDirectory() throws {
        let cleaner = OutputDirectoryCleaner()
        try write("icons-dark/old.svg")
        cleaner.clean(url("icons"))
        cleaner.clean(url("icons-dark"))
        XCTAssertFalse(exists("icons-dark/old.svg"))
    }

    private func url(_ path: String) -> URL {
        root.appendingPathComponent(path)
    }

    private func exists(_ path: String) -> Bool {
        FileManager.default.fileExists(atPath: url(path).path)
    }

    private func write(_ path: String) throws {
        let file = url(path)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try Data().write(to: file)
    }
}
