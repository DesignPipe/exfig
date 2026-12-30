import ExFigCore
import FlutterExport
import Foundation

/// Exports icons from Figma frames to Flutter SVG assets and Dart code.
///
/// Uses the internal FlutterExport module for Dart code generation.
public struct FlutterIconsExporter: IconsExporter {
    public typealias Entry = FlutterIconsEntry
    public typealias PlatformConfig = FlutterPlatformConfig

    public init() {}

    public func exportIcons(
        entries: [FlutterIconsEntry],
        platformConfig: FlutterPlatformConfig,
        context: some IconsExportContext
    ) async throws -> IconsExportResult {
        let counts = try await parallelMapEntries(entries) { entry in
            try await exportSingleEntry(
                entry: entry,
                platformConfig: platformConfig,
                context: context
            )
        }
        let totalCount = counts.reduce(0, +)

        if !context.isBatchMode {
            context.success("Done! Exported \(totalCount) icons to Flutter project.")
        }

        return .simple(count: totalCount)
    }

    // MARK: - Private

    private func exportSingleEntry(
        entry: FlutterIconsEntry,
        platformConfig: FlutterPlatformConfig,
        context: some IconsExportContext
    ) async throws -> Int {
        let (iconPairs, assetsDirectory) = try await loadAndProcess(entry: entry, context: context)

        // Create FlutterOutput for Dart code generation (entry-level overrides take priority)
        let resolvedTemplatesPath = entry.resolvedTemplatesPath(fallback: platformConfig.templatesPath)
        let output = FlutterOutput(
            outputDirectory: platformConfig.output,
            iconsAssetsDirectory: assetsDirectory,
            templatesPath: resolvedTemplatesPath,
            iconsClassName: entry.className
        )

        let exporter = FlutterExport.FlutterIconsExporter(
            output: output,
            outputFileName: entry.dartFile,
            nameStyle: entry.effectiveNameStyle
        )

        let (dartFile, assetFiles) = try exporter.export(
            icons: iconPairs,
            allIconNames: nil,
            assetsPath: entry.output
        )

        // Download SVG files
        let remoteFiles = assetFiles.filter { $0.sourceURL != nil }
        let localFiles = try await context.downloadFiles(remoteFiles, progressTitle: "Downloading SVGs")

        // Write all files
        let allFiles = localFiles + [dartFile]

        // Clear output directory if not filtering
        if context.filter == nil {
            context.outputCleaner.clean(assetsDirectory)
        }

        try await context.withSpinner("Writing files to Flutter project...") {
            try context.writeFiles(allFiles)
        }

        return iconPairs.count
    }

    private func loadAndProcess(
        entry: FlutterIconsEntry,
        context: some IconsExportContext
    ) async throws -> ([AssetPair<ImagePack>], URL) {
        let icons = try await context.withSpinner("Fetching icons from Figma (\(entry.output))...") {
            try await context.loadIcons(from: entry.iconsSourceInput())
        }

        let processResult = try await context.withSpinner("Processing icons for Flutter...") {
            try context.processIcons(
                icons,
                platform: .flutter,
                nameValidateRegexp: entry.nameValidateRegexp,
                nameReplaceRegexp: entry.nameReplaceRegexp,
                nameStyle: entry.effectiveNameStyle
            )
        }

        if let warning = processResult.warning {
            context.warning(warning)
        }

        let assetsDirectory = URL(fileURLWithPath: entry.output)
        return (processResult.iconPairs, assetsDirectory)
    }
}
