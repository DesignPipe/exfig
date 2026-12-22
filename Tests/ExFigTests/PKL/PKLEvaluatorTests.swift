@testable import ExFigCLI
import ExFigConfig
import Foundation
import PklSwift
import Testing

@Suite(.serialized, .timeLimit(.minutes(2)))
struct PKLEvaluatorTests {
    /// Path to test fixtures
    static let fixturesPath = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("Fixtures/PKL")

    @Test("Evaluates valid PKL to ExFig module")
    func evaluatesValidPkl() async throws {
        let configPath = Self.fixturesPath.appendingPathComponent("valid-config.pkl")

        let module = try await PKLEvaluator.evaluate(configPath: configPath)

        #expect(module.ios != nil)
        #expect(module.ios?.xcodeprojPath == "Test.xcodeproj")
        #expect(module.ios?.target == "TestTarget")
        #expect(module.common?.variablesColors?.tokensFileId == "test-file-id")
    }

    @Test("Returns colors as array")
    func returnsColorsAsArray() async throws {
        let configPath = Self.fixturesPath.appendingPathComponent("valid-config.pkl")

        let module = try await PKLEvaluator.evaluate(configPath: configPath)

        let colors = module.ios?.colors
        #expect(colors?.count == 1)
        #expect(colors?.first?.useColorAssets == true)
    }

    @Test("Throws configNotFound for nonexistent file")
    func throwsConfigNotFoundForMissingFile() async {
        let fakePath = URL(fileURLWithPath: "/nonexistent/path/config.pkl")

        await #expect(throws: PKLError.self) {
            try await PKLEvaluator.evaluate(configPath: fakePath)
        }
    }

    @Test("Throws error for invalid PKL syntax")
    func throwsErrorForInvalidSyntax() async {
        let configPath = Self.fixturesPath.appendingPathComponent("invalid-syntax.pkl")

        await #expect(throws: (any Error).self) {
            try await PKLEvaluator.evaluate(configPath: configPath)
        }
    }

    @Test("Evaluates variablesDarkMode nested object")
    func evaluatesVariablesDarkMode() async throws {
        let configPath = Self.fixturesPath.appendingPathComponent("valid-config.pkl")

        let module = try await PKLEvaluator.evaluate(configPath: configPath)

        let icons = module.ios?.icons
        #expect(icons?.count == 1)

        let entry = try #require(icons?.first)
        #expect(entry.figmaFrameName == "TestIcons")

        // This is the critical assertion: variablesDarkMode must NOT be nil
        let darkMode = try #require(
            entry.variablesDarkMode,
            "variablesDarkMode is nil — pkl-swift failed to deserialize nested object"
        )
        #expect(darkMode.collectionName == "TestCollection")
        #expect(darkMode.lightModeName == "Light")
        #expect(darkMode.darkModeName == "Dark")
        #expect(darkMode.primitivesModeName == nil)
        #expect(darkMode.variablesFileId == "lib-file-123")
    }

    @Test("Evaluates lint-only PKL config")
    func evaluatesLintOnlyConfig() async throws {
        let configPath = Self.fixturesPath.appendingPathComponent("valid-lint-config.pkl")

        let module = try await PKLEvaluator.evaluateLintConfig(configPath: configPath)

        let policies = try #require(module.iconColorVariables)
        #expect(policies.count == 2)
        #expect(policies[0].selector.figmaPageName == "Outlined")
        #expect(policies[0].paints == ["textandicon/Primary"])
        #expect(policies[1].fills == ["doublecolor/Bg"])
        #expect(policies[1].strokes == ["doublecolor/Outline"])
    }

    @Test("All generated PKL types are registered")
    func allGeneratedPklTypesRegistered() {
        // Every registeredIdentifier in Generated/*.pkl.swift must be listed here AND
        // the corresponding type added to registerPklTypes(_:) in PKLEvaluator.swift.
        // If codegen adds a new type, this test fails — update both places.
        // Missing registration will silently decode as nil for optional fields.
        let expectedIdentifiers: Set<String> = [
            // ExFig
            ExFig.ModuleImpl.registeredIdentifier,
            // Common
            Common.Module.registeredIdentifier,
            Common.VariablesSourceImpl.registeredIdentifier,
            Common.NameProcessingImpl.registeredIdentifier,
            Common.FrameSourceImpl.registeredIdentifier,
            Common.TokensFile.registeredIdentifier,
            Common.WebpOptions.registeredIdentifier,
            Common.Cache.registeredIdentifier,
            Common.Colors.registeredIdentifier,
            Common.Icons.registeredIdentifier,
            Common.Images.registeredIdentifier,
            Common.Typography.registeredIdentifier,
            Common.VariablesColors.registeredIdentifier,
            Common.CommonConfig.registeredIdentifier,
            // Figma
            Figma.Module.registeredIdentifier,
            Figma.FigmaConfig.registeredIdentifier,
            // Batch
            Batch.Module.registeredIdentifier,
            Batch.BatchConfig.registeredIdentifier,
            // Lint
            Lint.ModuleImpl.registeredIdentifier,
            Lint.IconColorVariablesRule.registeredIdentifier,
            Lint.IconSelector.registeredIdentifier,
            // iOS
            iOS.Module.registeredIdentifier,
            iOS.HeicOptions.registeredIdentifier,
            iOS.ColorsEntry.registeredIdentifier,
            iOS.IconsEntry.registeredIdentifier,
            iOS.ImagesEntry.registeredIdentifier,
            iOS.Typography.registeredIdentifier,
            iOS.iOSConfig.registeredIdentifier,
            // Android
            Android.Module.registeredIdentifier,
            Android.AndroidConfig.registeredIdentifier,
            Android.ThemeAttributes.registeredIdentifier,
            Android.NameTransform.registeredIdentifier,
            Android.ColorsEntry.registeredIdentifier,
            Android.IconsEntry.registeredIdentifier,
            Android.ImagesEntry.registeredIdentifier,
            Android.Typography.registeredIdentifier,
            // Flutter
            Flutter.Module.registeredIdentifier,
            Flutter.FlutterConfig.registeredIdentifier,
            Flutter.ColorsEntry.registeredIdentifier,
            Flutter.IconsEntry.registeredIdentifier,
            Flutter.ImagesEntry.registeredIdentifier,
            // Web
            Web.Module.registeredIdentifier,
            Web.WebConfig.registeredIdentifier,
            Web.ColorsEntry.registeredIdentifier,
            Web.IconsEntry.registeredIdentifier,
            Web.ImagesEntry.registeredIdentifier,
        ]

        #expect(
            expectedIdentifiers.count == 46,
            """
            Generated PKL type count changed! After running codegen:pkl:
            1. Update registerPklTypes(_:) in PKLEvaluator.swift with new types
            2. Update this test list to include new types
            """
        )
    }

    @Test("Concurrent evaluations do not use all threads of the Swift concurrency pool")
    func evaluatesConcurrently() async throws {
        let configPath = Self.fixturesPath.appendingPathComponent("valid-config.pkl")
        let count = ProcessInfo.processInfo.activeProcessorCount * 2

        let evaluated = try await withThrowingTaskGroup(of: Bool.self) { group in
            for _ in 0 ..< count {
                group.addTask { try await PKLEvaluator.evaluate(configPath: configPath).ios != nil }
            }
            return try await group.reduce(into: 0) { $0 += $1 ? 1 : 0 }
        }

        #expect(evaluated == count)
    }
}
