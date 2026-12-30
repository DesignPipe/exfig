// swiftlint:disable type_name

@testable import ExFig_iOS
import ExFigConfig
import ExFigCore
import Foundation
import XCTest

/// A failed download must not remove the assets of the previous export.
final class iOSOutputPreservationTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: root)
    }

    func testIconsStayWhenTheDownloadFails() async throws {
        let old = try makeOldAsset(folder: "Icons")

        do {
            _ = try await iOSIconsExporter().exportIcons(
                entries: [makeIconsEntry()], platformConfig: makeConfig(), context: OfflineIconsContext()
            )
            XCTFail("The export must fail")
        } catch is OfflineError {}

        XCTAssertTrue(FileManager.default.fileExists(atPath: old.path))
    }

    func testPNGImagesStayWhenTheDownloadFails() async throws {
        for outputFormat in [iOS.ImageOutputFormat.png, .heic] {
            let old = try makeOldAsset(folder: "Images")

            do {
                _ = try await iOSImagesExporter().exportImages(
                    entries: [makeImagesEntry(outputFormat: outputFormat)],
                    platformConfig: makeConfig(), context: ImagesContext(download: { throw OfflineError() })
                )
                XCTFail("The export must fail")
            } catch is OfflineError {}

            XCTAssertTrue(FileManager.default.fileExists(atPath: old.path), "\(outputFormat)")
        }
    }

    /// The real converter writes the HEIC files into the assets directory.
    func testCleanupKeepsTheConvertedHeicFiles() async throws {
        let old = try makeOldAsset(folder: "Images")
        let converted = root.appendingPathComponent("Assets.xcassets/Images/new.imageset/new.heic")

        _ = try await iOSImagesExporter().exportImages(
            entries: [makeImagesEntry(outputFormat: .heic)], platformConfig: makeConfig(),
            context: ImagesContext(download: {
                [FileContents(
                    destination: Destination(
                        directory: converted.deletingLastPathComponent(), file: URL(fileURLWithPath: "new.png")
                    ),
                    data: Data()
                )]
            }, convertedFile: converted)
        )

        XCTAssertTrue(FileManager.default.fileExists(atPath: converted.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: old.path))
    }

    // MARK: - Helpers

    private func makeOldAsset(folder: String) throws -> URL {
        let directory = root.appendingPathComponent("Assets.xcassets/\(folder)/old.imageset")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("old.svg")
        try Data("old".utf8).write(to: file)
        return file
    }

    private func makeConfig() -> iOSPlatformConfig {
        iOSPlatformConfig(
            xcodeprojPath: "App.xcodeproj", target: "App",
            xcassetsPath: root.appendingPathComponent("Assets.xcassets")
        )
    }

    private func makeIconsEntry() -> iOSIconsEntry {
        iOSIconsEntry(
            format: .svg, assetsFolder: "Icons", preservesVectorRepresentation: nil, nameStyle: .camelCase,
            imageSwift: nil, swiftUIImageSwift: nil, codeConnectSwift: nil, xcassetsPath: nil, templatesPath: nil,
            renderMode: nil, renderModeDefaultSuffix: nil, renderModeOriginalSuffix: nil,
            renderModeTemplateSuffix: nil, sourceKind: nil, penpotSource: nil, figmaFrameName: nil,
            figmaPageName: nil, figmaFileId: nil, rtlProperty: nil, rtlActiveValues: nil, variablesDarkMode: nil,
            nameValidateRegexp: nil, nameReplaceRegexp: nil
        )
    }

    private func makeImagesEntry(outputFormat: iOS.ImageOutputFormat) -> iOSImagesEntry {
        iOSImagesEntry(
            assetsFolder: "Images", nameStyle: .camelCase, scales: nil, imageSwift: nil, swiftUIImageSwift: nil,
            codeConnectSwift: nil, sourceFormat: nil, outputFormat: outputFormat, heicOptions: nil, webpOptions: nil,
            xcassetsPath: nil, templatesPath: nil, renderMode: nil, renderModeDefaultSuffix: nil,
            renderModeOriginalSuffix: nil, renderModeTemplateSuffix: nil, sourceKind: nil, penpotSource: nil,
            figmaFrameName: nil, figmaPageName: nil, figmaFileId: nil, rtlProperty: nil, rtlActiveValues: nil,
            variablesDarkMode: nil, nameValidateRegexp: nil, nameReplaceRegexp: nil
        )
    }
}

// MARK: - Contexts

private struct OfflineError: Error {}

private struct OfflineIconsContext: IconsExportContext {
    let outputCleaner = OutputDirectoryCleaner()
    let isBatchMode = false
    let filter: String? = nil

    func writeFiles(_: [FileContents]) throws {}
    func info(_: String) {}
    func warning(_: String) {}
    func success(_: String) {}

    func withSpinner<T: Sendable>(
        _: String, operation: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        try await operation()
    }

    func loadIcons(from _: IconsSourceInput) async throws -> IconsLoadOutput {
        IconsLoadOutput(light: [], dark: [])
    }

    // swiftlint:disable:next function_parameter_count
    func processIcons(
        _: IconsLoadOutput, platform _: Platform, nameValidateRegexp _: String?, nameReplaceRegexp _: String?,
        nameStyle _: NameStyle
    ) throws -> IconsProcessResult {
        IconsProcessResult(iconPairs: [], warning: nil)
    }

    func downloadFiles(_: [FileContents], progressTitle _: String) async throws -> [FileContents] {
        throw OfflineError()
    }

    func withProgress<T: Sendable>(
        _: String, total _: Int, operation: @escaping @Sendable (ExFigCore.ProgressReporter) async throws -> T
    ) async throws -> T {
        try await operation(MockProgressReporter())
    }
}

private struct ImagesContext: ImagesExportContext {
    let download: @Sendable () throws -> [FileContents]
    var convertedFile: URL?
    let outputCleaner = OutputDirectoryCleaner()
    let isBatchMode = false
    let filter: String? = nil

    func writeFiles(_: [FileContents]) throws {}
    func info(_: String) {}
    func warning(_: String) {}
    func success(_: String) {}

    func withSpinner<T: Sendable>(
        _: String, operation: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        try await operation()
    }

    func loadImages(from _: ImagesSourceInput) async throws -> ImagesLoadOutput {
        ImagesLoadOutput(light: [], dark: [])
    }

    // swiftlint:disable:next function_parameter_count
    func processImages(
        _: ImagesLoadOutput, platform _: Platform, nameValidateRegexp _: String?, nameReplaceRegexp _: String?,
        nameStyle _: NameStyle
    ) throws -> ImagesProcessResult {
        ImagesProcessResult(imagePairs: [], warning: nil)
    }

    func downloadFiles(_: [FileContents], progressTitle _: String) async throws -> [FileContents] {
        try download()
    }

    func convertFormat(
        _ files: [FileContents], to _: ImageOutputFormat, heicOptions _: HeicConverterOptions?,
        webpOptions _: WebpConverterOptions?, progressTitle _: String
    ) async throws -> [FileContents] {
        if let convertedFile {
            let directory = convertedFile.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try Data("heic".utf8).write(to: convertedFile)
        }
        return files.map { $0.changingExtension(newExtension: "heic") }
    }

    // swiftlint:disable:next function_parameter_count
    func rasterizeSVGs(
        _: [FileContents], scales _: [Double], to _: ImageOutputFormat, heicOptions _: HeicConverterOptions?,
        webpOptions _: WebpConverterOptions?, progressTitle _: String
    ) async throws -> [FileContents] {
        []
    }

    func withProgress<T: Sendable>(
        _: String, total _: Int, operation: @escaping @Sendable (ExFigCore.ProgressReporter) async throws -> T
    ) async throws -> T {
        try await operation(MockImagesProgressReporter())
    }
}

// swiftlint:enable type_name
