import ArgumentParser
import ExFigCore
import FigmaAPI
import Foundation

// MARK: - Download All

extension ExFigCommand.Download {
    /// Downloads all design tokens from Figma as JSON files.
    struct DownloadAll: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "all",
            abstract: "Downloads all design tokens from Figma as JSON"
        )

        @OptionGroup
        var globalOptions: GlobalOptions

        @OptionGroup
        var options: ExFigOptions

        @OptionGroup
        var jsonOptions: JSONExportOptions

        @OptionGroup
        var assetOptions: AssetExportOptions

        @OptionGroup
        var faultToleranceOptions: HeavyFaultToleranceOptions

        @Option(name: .long, help: "Figma frame name for icons (default: from config or 'Icons')")
        var iconsFrameName: String?

        @Option(name: .long, help: "Figma frame name for images (default: from config or 'Illustrations')")
        var imagesFrameName: String?

        func run() async throws {
            ExFigCommand.initializeTerminalUI(verbose: globalOptions.verbose, quiet: globalOptions.quiet)
            let ui = ExFigCommand.terminalUI!

            ui.info("Downloading all design tokens from Figma...")

            let outputDir = jsonOptions.output ?? "."
            let outputURL = URL(fileURLWithPath: outputDir)

            try FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)

            // Build a single rate-limited client shared across all four sub-flows so
            // --rate-limit / --max-retries / --concurrent-downloads behave consistently
            // (matches `download colors`, `download icons`, `download images` siblings).
            let client = try makeClient(ui: ui)

            ui.info("Exporting colors...")
            try await exportColors(client: client, outputDir: outputURL, ui: ui)

            ui.info("Exporting typography...")
            try await exportTypography(client: client, outputDir: outputURL, ui: ui)

            ui.info("Exporting icons...")
            try await exportIcons(client: client, outputDir: outputURL, ui: ui)

            ui.info("Exporting images...")
            try await exportImages(client: client, outputDir: outputURL, ui: ui)

            ui.success("Exported all design tokens to \(outputDir)")
        }

        // MARK: - Client Factory

        private func makeClient(ui: TerminalUI) throws -> Client {
            let figmaParams = options.params.figma
            let baseClient = try FigmaClient(
                credential: options.requireFigmaCredential(),
                timeout: faultToleranceOptions.timeout.map(TimeInterval.init) ?? figmaParams?.timeout
            )
            let rateLimiter = faultToleranceOptions.createRateLimiter(configValue: figmaParams?.rateLimit)
            return faultToleranceOptions.createRateLimitedClient(
                wrapping: baseClient,
                rateLimiter: rateLimiter,
                configMaxRetries: figmaParams?.maxRetries,
                onRetry: { attempt, error in
                    ui.warning("Retry \(attempt) after error: \(error.localizedDescription)")
                }
            )
        }

        // MARK: - Export Methods

        // swiftlint:disable:next function_body_length
        private func exportColors(client: Client, outputDir: URL, ui: TerminalUI) async throws {
            let figmaParams = options.params.figma
            let commonParams = options.params.common

            let colorsResult = try await ui.withSpinner("Fetching colors...") {
                if let variableParams = commonParams?.variablesColors {
                    let loader = ColorsVariablesLoader(
                        client: client,
                        variableParams: variableParams,
                        filter: nil
                    )
                    return try await loader.load()
                } else {
                    guard let figmaParams else {
                        throw ExFigError.custom(
                            errorString: "figma section is required for legacy Styles API colors export. " +
                                "Use common.variablesColors for Variables API instead."
                        )
                    }
                    let loader = ColorsLoader(
                        client: client,
                        figmaParams: figmaParams,
                        colorParams: commonParams?.colors,
                        filter: nil
                    )
                    let output = try await loader.load()
                    return ColorsVariablesLoader.LoadResult(
                        output: output, warnings: [], aliases: [:], descriptions: [:], metadata: [:]
                    )
                }
            }

            for warning in colorsResult.warnings {
                ui.warning(warning)
            }

            let colors = colorsResult.output
            let outputURL = outputDir.appendingPathComponent("colors.json")

            switch jsonOptions.format {
            case .w3c:
                try ColorExportHelper.exportW3C(
                    colors: colors,
                    descriptions: colorsResult.descriptions,
                    metadata: colorsResult.metadata,
                    aliases: colorsResult.aliases,
                    outputURL: outputURL,
                    compact: jsonOptions.compact,
                    w3cVersion: jsonOptions.w3cVersion
                )

            case .raw:
                guard let fileId = figmaParams?.lightFileId else {
                    throw ExFigError.custom(
                        errorString: "figma.lightFileId is required for raw colors export."
                    )
                }
                try ColorExportHelper.exportRaw(
                    colors: colors,
                    fileId: fileId,
                    outputURL: outputURL,
                    compact: jsonOptions.compact
                )
            }
        }

        private func exportTypography(client: Client, outputDir: URL, ui: TerminalUI) async throws {
            guard let figmaParams = options.params.figma else {
                throw ExFigError.custom(errorString: "figma section is required for typography export.")
            }

            let textStyles = try await ui.withSpinner("Fetching text styles...") {
                let loader = TextStylesLoader(client: client, params: figmaParams)
                return try await loader.load()
            }

            let outputURL = outputDir.appendingPathComponent("typography.json")

            switch jsonOptions.format {
            case .w3c:
                try TypographyExportHelper.exportW3C(
                    textStyles: textStyles,
                    outputURL: outputURL,
                    compact: jsonOptions.compact,
                    w3cVersion: jsonOptions.w3cVersion
                )

            case .raw:
                guard let fileId = figmaParams.lightFileId else {
                    throw ExFigError.custom(
                        errorString: "figma.lightFileId is required for raw typography export."
                    )
                }
                try TypographyExportHelper.exportRaw(
                    textStyles: textStyles,
                    fileId: fileId,
                    outputURL: outputURL,
                    compact: jsonOptions.compact
                )
            }
        }

        // swiftlint:disable:next function_body_length
        private func exportIcons(client: Client, outputDir: URL, ui: TerminalUI) async throws {
            guard let figmaParams = options.params.figma else {
                throw ExFigError.custom(errorString: "figma section is required for icons export.")
            }
            let effectiveFrameName = iconsFrameName
                ?? options.params.common?.icons?.figmaFrameName
                ?? "Icons"
            let effectivePageName = options.params.common?.icons?.figmaPageName
            guard let fileId = figmaParams.lightFileId else {
                throw ExFigError.custom(errorString: "figma.lightFileId is required for icons download.")
            }
            let formatString = assetOptions.assetFormat.rawValue
            let scaleValue = Double(assetOptions.scale)

            let components = try await ui.withSpinner("Fetching icon components...") {
                try await AssetExportHelper.fetchComponents(
                    client: client,
                    fileId: fileId,
                    frameName: effectiveFrameName,
                    pageName: effectivePageName,
                    filter: nil
                )
            }

            guard !components.isEmpty else {
                ui.warning(.noAssetsFound(
                    assetType: "icons",
                    frameName: effectiveFrameName,
                    pageName: effectivePageName
                ))
                return
            }

            let nodeIds = Array(components.keys)

            let exportUrls = try await ui.withSpinner("Getting icon export URLs...") {
                try await AssetExportHelper.getExportUrls(
                    client: client,
                    fileId: fileId,
                    nodeIds: nodeIds,
                    format: formatString,
                    scale: scaleValue
                )
            }

            let outputURL = outputDir.appendingPathComponent("icons.json")

            switch jsonOptions.format {
            case .w3c:
                try AssetExportHelper.exportW3C(
                    components: components,
                    exportUrls: exportUrls,
                    fileId: fileId,
                    outputURL: outputURL,
                    compact: jsonOptions.compact,
                    w3cVersion: jsonOptions.w3cVersion
                )

            case .raw:
                try AssetExportHelper.exportRaw(
                    components: components,
                    exportUrls: exportUrls,
                    fileId: fileId,
                    outputURL: outputURL,
                    compact: jsonOptions.compact
                )
            }
        }

        // swiftlint:disable:next function_body_length
        private func exportImages(client: Client, outputDir: URL, ui: TerminalUI) async throws {
            guard let figmaParams = options.params.figma else {
                throw ExFigError.custom(errorString: "figma section is required for images export.")
            }
            let effectiveFrameName = imagesFrameName
                ?? options.params.common?.images?.figmaFrameName
                ?? "Illustrations"
            let effectivePageName = options.params.common?.images?.figmaPageName
            guard let fileId = figmaParams.lightFileId else {
                throw ExFigError.custom(errorString: "figma.lightFileId is required for images download.")
            }
            let formatString = assetOptions.assetFormat.rawValue
            let scaleValue = Double(assetOptions.scale)

            let components = try await ui.withSpinner("Fetching image components...") {
                try await AssetExportHelper.fetchComponents(
                    client: client,
                    fileId: fileId,
                    frameName: effectiveFrameName,
                    pageName: effectivePageName,
                    filter: nil
                )
            }

            guard !components.isEmpty else {
                ui.warning(.noAssetsFound(
                    assetType: "images",
                    frameName: effectiveFrameName,
                    pageName: effectivePageName
                ))
                return
            }

            let nodeIds = Array(components.keys)

            let exportUrls = try await ui.withSpinner("Getting image export URLs...") {
                try await AssetExportHelper.getExportUrls(
                    client: client,
                    fileId: fileId,
                    nodeIds: nodeIds,
                    format: formatString,
                    scale: scaleValue
                )
            }

            let outputURL = outputDir.appendingPathComponent("images.json")

            switch jsonOptions.format {
            case .w3c:
                try AssetExportHelper.exportW3C(
                    components: components,
                    exportUrls: exportUrls,
                    fileId: fileId,
                    outputURL: outputURL,
                    compact: jsonOptions.compact,
                    w3cVersion: jsonOptions.w3cVersion
                )

            case .raw:
                try AssetExportHelper.exportRaw(
                    components: components,
                    exportUrls: exportUrls,
                    fileId: fileId,
                    outputURL: outputURL,
                    compact: jsonOptions.compact
                )
            }
        }
    }
}
