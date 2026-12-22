@testable import ExFigCLI
import ExFigConfig
import ExFigCore
import Foundation
import Testing

/// Tests that PKL accepts each config that `exfig init` can write.
@Suite(.serialized, .timeLimit(.minutes(2)))
struct StarterConfigTests {
    private static let platforms: [Platform] = [.ios, .android, .flutter, .web]

    @Test("The starter config evaluates and has a source for each asset type", arguments: platforms)
    func evaluatesTemplate(platform: Platform) async throws {
        let entries = try await evaluate(Self.template(for: platform), platform: platform)

        #expect(entries == Entries(colors: 1, icons: 1, images: 1, variables: [
            "shPilWnVdJfo10YF12345", "Base collection", "Light", "Dark",
        ]))
    }

    @Test("The wizard config for Figma has the variables that the user enters", arguments: platforms, [nil, "Night"])
    func evaluatesFigma(platform: Platform, darkModeName: String?) async throws {
        let variables = InitVariablesConfig(
            tokensFileId: "TOKENS", collectionName: "Base", lightModeName: "Day", darkModeName: darkModeName
        )
        let config = InitWizard.applyResult(
            Self.result(platform, variables: variables), to: Self.template(for: platform)
        )

        #expect(try await evaluate(config, platform: platform) == Entries(
            colors: 1, icons: 1, images: 1, variables: ["TOKENS", "Base", "Day", darkModeName]
        ))
    }

    @Test("The wizard config for one asset type has only the entry of that type", arguments: platforms)
    func evaluatesOneAssetType(platform: Platform) async throws {
        let config = InitWizard.applyResult(
            Self.result(platform, assetTypes: [.icons]), to: Self.template(for: platform)
        )

        #expect(try await evaluate(config, platform: platform) == Entries(icons: 1))
    }

    @Test("The wizard config for Penpot has the source and the library paths", arguments: platforms)
    func evaluatesPenpot(platform: Platform) async throws {
        let config = InitWizard.applyPenpotResult(
            Self.result(platform, source: .penpot), to: Self.template(for: platform)
        )

        #expect(try await evaluate(config, platform: platform) == Entries(
            colors: 1, icons: 1, images: 1,
            penpotFileIds: ["LIGHT", "LIGHT", "LIGHT"],
            iconsPath: "Library/Icons", imagesPath: "Library/Images"
        ))
    }

    // MARK: - Helpers

    /// The parts of an evaluated config that the tests compare.
    private struct Entries: Equatable {
        var colors = 0
        var icons = 0
        var images = 0
        /// The file, the collection, the light mode and the dark mode that the colors export reads.
        var variables: [String?] = []
        var penpotFileIds: [String] = []
        var iconsPath: String?
        var imagesPath: String?
    }

    /// Reads the entries of one platform. It throws the error of the colors export if a color entry has no source.
    private func entries(
        colors: [any Common.VariablesSource]?,
        icons: [any Common.FrameSource]?,
        images: [any Common.FrameSource]?
    ) throws -> Entries {
        let colors = colors ?? [], icons = icons ?? [], images = images ?? []
        let figmaColors = try colors
            .compactMap { try $0.validatedColorsSourceInput().sourceConfig as? FigmaColorsConfig }
        return Entries(
            colors: colors.count,
            icons: icons.count,
            images: images.count,
            variables: figmaColors.flatMap {
                [$0.tokensFileId, $0.tokensCollectionName, $0.lightModeName, $0.darkModeName]
            },
            penpotFileIds: colors.compactMap(\.penpotSource?.fileId)
                + (icons + images).compactMap(\.penpotSource?.fileId),
            iconsPath: icons.first?.figmaFrameName,
            imagesPath: images.first?.figmaFrameName
        )
    }

    /// Writes the config as `exfig init` does, evaluates it, and returns the entries of the platform.
    private func evaluate(_ template: String, platform: Platform) async throws -> Entries {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("StarterConfigTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let configURL = directory.appendingPathComponent("exfig.pkl")
        try ExFigCommand.GenerateConfigFile.substituteSchemaPaths(in: template)
            .write(to: configURL, atomically: true, encoding: .utf8)
        let module = try await PKLEvaluator.evaluate(configPath: configURL)

        return switch platform {
        case .ios:
            try entries(colors: module.ios?.colors, icons: module.ios?.icons, images: module.ios?.images)
        case .android:
            try entries(colors: module.android?.colors, icons: module.android?.icons, images: module.android?.images)
        case .flutter:
            try entries(colors: module.flutter?.colors, icons: module.flutter?.icons, images: module.flutter?.images)
        case .web:
            try entries(colors: module.web?.colors, icons: module.web?.icons, images: module.web?.images)
        }
    }

    private static func template(for platform: Platform) -> String {
        switch platform {
        case .ios: iosConfigFileContents
        case .android: androidConfigFileContents
        case .flutter: flutterConfigFileContents
        case .web: webConfigFileContents
        }
    }

    private static func result(
        _ platform: Platform,
        source: WizardDesignSource = .figma,
        assetTypes: [InitAssetType] = [.colors, .icons, .images, .typography],
        variables: InitVariablesConfig? = nil
    ) -> InitWizardResult {
        InitWizardResult(
            designSource: source,
            platform: platform,
            selectedAssetTypes: assetTypes,
            lightFileId: "LIGHT",
            darkFileId: nil,
            iconsFrameName: source == .penpot ? "Library/Icons" : nil,
            iconsPageName: nil,
            imagesFrameName: source == .penpot ? "Library/Images" : nil,
            imagesPageName: nil,
            variablesConfig: variables,
            penpotBaseURL: nil
        )
    }
}
