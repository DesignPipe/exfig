@testable import ExFigCLI
import ExFigConfig
import Foundation
import Testing

/// Tests that the PKL examples in the documentation are configs that ExFig can export.
@Suite(.serialized, .timeLimit(.minutes(2)))
struct DocumentationExampleTests {
    @Test("Each complete example evaluates, and each colors entry has a source", arguments: documents)
    func evaluatesCompleteExamples(document: String) async throws {
        var base: String?

        for block in try Self.pklBlocks(in: document) where block.amendedModules.count == 1 {
            let isChild = block.amendedModules == ["base.pkl"]
            do {
                let module = try await evaluate(block.source, base: isChild ? base : nil)
                for entry in Self.colorsEntries(of: module) {
                    _ = try entry.validatedColorsSourceInput()
                }
            } catch {
                Issue.record("\(document):\(block.line): \(error)")
            }
            if !isChild { base = block.source }
        }
    }

    @Test("No example assigns an entry without a Listing", arguments: documents)
    func usesListing(document: String) throws {
        for block in try Self.pklBlocks(in: document) {
            let singleEntry = block.source.firstMatch(
                of: /(?m)^\s*(?:colors|icons|images) = new (?:iOS|Android|Flutter|Web)\.\w+Entry/
            )
            #expect(singleEntry == nil, "\(document):\(block.line)")
        }
    }

    @Test("Each colors entry in the schema examples has a source", arguments: [
        "base", "exfig-ios", "exfig-multi", "exfig-overrides", "project-ios",
    ])
    func evaluatesSchemaExample(name: String) async throws {
        let module = try await PKLEvaluator.evaluate(
            configPath: Self.root.appendingPathComponent("Sources/ExFigCLI/Resources/Schemas/examples/\(name).pkl")
        )

        for entry in Self.colorsEntries(of: module) {
            _ = try entry.validatedColorsSourceInput()
        }
    }

    // MARK: - Helpers

    private struct Block {
        let line: Int
        let source: String

        var amendedModules: [String] {
            source.matches(of: /(?m)^amends "([^"]+)"/).map { String($0.1) }
        }
    }

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    /// The user documentation that contains PKL examples, relative to the repository root.
    private static let documents: [String] = {
        let docc = "Sources/ExFigCLI/ExFig.docc"
        let articles = FileManager.default.enumerator(atPath: root.appendingPathComponent(docc).path)?
            .compactMap { $0 as? String }
            .filter { $0.hasSuffix(".md") }
            .map { "\(docc)/\($0)" } ?? []
        return [
            "CONFIG.md", "MIGRATION.md", "MIGRATION_FROM_FIGMA_EXPORT.md",
            "Sources/ExFigCLI/Resources/Guides/DesignRequirements.md",
        ] + articles.sorted()
    }()

    private static func pklBlocks(in document: String) throws -> [Block] {
        let text = try String(contentsOf: root.appendingPathComponent(document), encoding: .utf8)
        var blocks: [Block] = [], lines: [String] = [], start: Int?
        for (index, line) in text.components(separatedBy: "\n").enumerated() {
            if let first = start, line == "```" {
                blocks.append(Block(line: first, source: lines.joined(separator: "\n")))
                (start, lines) = (nil, [])
            } else if start != nil {
                lines.append(line)
            } else if line.hasPrefix("```pkl") {
                start = index + 1
            }
        }
        return blocks
    }

    private static func colorsEntries(of module: ExFig.ModuleImpl) -> [any Common.VariablesSource] {
        var entries: [any Common.VariablesSource] = []
        entries += module.ios?.colors ?? []
        entries += module.android?.colors ?? []
        entries += module.flutter?.colors ?? []
        entries += module.web?.colors ?? []
        return entries
    }

    /// Evaluates an example with the schemas of this build.
    private func evaluate(_ source: String, base: String?) async throws -> ExFig.ModuleImpl {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DocumentationExampleTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        for (name, contents) in [("exfig.pkl", source), ("base.pkl", base ?? "")] {
            try contents
                .replacing(/"(?:package:\/\/[^"#]*#\/|\.exfig\/schemas\/)(\w+\.pkl)"/) { "\"exfig:/\($0.1)\"" }
                .write(to: directory.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }
        return try await PKLEvaluator.evaluate(configPath: directory.appendingPathComponent("exfig.pkl"))
    }
}
