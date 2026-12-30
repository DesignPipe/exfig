@testable import ExFigCLI
import XCTest

/// Visits each state of `BatchWorld` with the real `BatchCore.update`.
final class BatchCoreWalkTests: XCTestCase {
    func testNoStateBreaksTheRulesWithTheCache() {
        check(BatchWalk(usesCache: true))
    }

    func testNoStateBreaksTheRulesWithoutTheCache() {
        check(BatchWalk(usesCache: false))
    }

    private func check(_ walk: BatchWalk, file: StaticString = #filePath, line: UInt = #line) {
        let report = walk.walker().walk(from: BatchWorld())

        XCTAssertNil(report.rule, "after \(report.trace)", file: file, line: line)
        XCTAssertEqual(report.missedGoals, [], file: file, line: line)
        XCTAssertTrue(report.isComplete, "stopped at \(report.nodes) states", file: file, line: line)
        print("BatchCore walk: \(report.nodes) states, depth \(report.depth)")
    }
}
