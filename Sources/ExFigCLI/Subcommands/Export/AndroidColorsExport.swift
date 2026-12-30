import AndroidExport
import ExFig_Android
import ExFigCore
import Foundation

// MARK: - Android Colors Export

extension ExFigCommand.ExportColors {
    // MARK: - Android Entry Export

    func exportAndroidColorsEntry(
        colorPairs: [AssetPair<Color>],
        entry: AndroidColorsEntry,
        android: Android.AndroidConfig,
        ui: TerminalUI
    ) async throws {
        let mainResURL = URL(fileURLWithPath: android.mainRes)
        let output = AndroidOutput(
            xmlOutputDirectory: mainResURL,
            xmlResourcePackage: android.resourcePackage,
            srcDirectory: android.mainSrc.map { URL(fileURLWithPath: $0) },
            packageName: entry.composePackageName,
            colorKotlinURL: entry.colorKotlinURL,
            templatesPath: android.templatesPath.map { URL(fileURLWithPath: $0) },
            xmlDisabled: entry.xmlDisabled ?? false
        )
        let exporter = AndroidColorExporter(
            output: output,
            xmlOutputFileName: entry.xmlOutputFileName
        )
        let files = try exporter.export(colorPairs: colorPairs)

        // Clean up old XML files (unless XML generation is disabled)
        if !(entry.xmlDisabled ?? false) {
            let fileName = entry.xmlOutputFileName ?? "colors.xml"

            let lightColorsFileURL = mainResURL.appendingPathComponent(
                "values/" + fileName
            )
            let darkColorsFileURL = mainResURL.appendingPathComponent(
                "values-night/" + fileName
            )

            try? FileManager.default.removeItem(atPath: lightColorsFileURL.path)
            try? FileManager.default.removeItem(atPath: darkColorsFileURL.path)
        }

        try ExFigCommand.fileWriter.write(files: files)

        // Theme attributes export
        if let themeConfig = entry.themeAttributes, themeConfig.isEnabled {
            try await exportThemeAttributes(
                colorPairs: colorPairs,
                config: themeConfig,
                android: android,
                ui: ui
            )
        }
    }

    // MARK: - Theme Attributes Export

    func exportThemeAttributes(
        colorPairs: [AssetPair<Color>],
        config: ExFig_Android.ThemeAttributes,
        android: Android.AndroidConfig,
        ui: TerminalUI
    ) async throws {
        let nameTransform = config.nameTransform

        // Create exporter with name transformation config
        let exporter = AndroidThemeAttributesExporter(
            stripPrefixes: nameTransform?.resolvedStripPrefixes ?? [],
            style: nameTransform?.resolvedStyle ?? .pascalCase,
            prefix: nameTransform?.resolvedPrefix ?? "color"
        )

        // Export theme attributes content
        let result = exporter.export(colorPairs: colorPairs)

        // Warn about collisions
        if result.hasCollisions {
            let collisionInfos = result.collisions.map {
                ThemeAttributeCollisionInfo(
                    attr: $0.attributeName,
                    kept: $0.keptXmlName,
                    discarded: $0.discardedXmlName
                )
            }
            ui.warning(.themeAttributesNameCollision(count: result.collisions.count, collisions: collisionInfos))
        }

        // Skip if no attributes generated
        guard !result.attributeMap.isEmpty else { return }

        // Resolve file paths relative to mainRes, normalizing .. components
        let basePath = URL(fileURLWithPath: android.mainRes).path
        let attrsPath = (basePath as NSString).appendingPathComponent(config.resolvedAttrsFile)
        let stylesPath = (basePath as NSString).appendingPathComponent(config.resolvedStylesFile)
        let stylesNightPath = (basePath as NSString).appendingPathComponent(config.resolvedStylesNightFile)

        let attrsURL = URL(fileURLWithPath: (attrsPath as NSString).standardizingPath)
        let stylesURL = URL(fileURLWithPath: (stylesPath as NSString).standardizingPath)
        let stylesNightURL = URL(fileURLWithPath: (stylesNightPath as NSString).standardizingPath)

        // Check if we're in batch mode
        if let collector = SharedThemeAttributesStorage.collector {
            // Batch mode: collect for later merge
            let collection = ThemeAttributesCollection(
                configPath: options.input ?? "",
                themeName: config.themeName,
                markerStart: config.resolvedMarkerStart,
                markerEnd: config.resolvedMarkerEnd,
                attrsContent: result.attrsContent,
                stylesContent: result.stylesContent,
                attrsFile: attrsURL,
                stylesFile: stylesURL,
                stylesNightFile: FileManager.default.fileExists(atPath: stylesNightURL.path) ? stylesNightURL : nil,
                autoCreateMarkers: config.shouldAutoCreateMarkers
            )
            await collector.add(collection)
        } else {
            // Standalone mode: write immediately
            try writeThemeAttributesImmediately(
                config: config,
                result: result,
                attrsURL: attrsURL,
                stylesURL: stylesURL,
                stylesNightURL: stylesNightURL
            )
        }
    }

    func writeThemeAttributesImmediately(
        config: ExFig_Android.ThemeAttributes,
        result: ThemeAttributesExportResult,
        attrsURL: URL,
        stylesURL: URL,
        stylesNightURL: URL
    ) throws {
        // Create marker updater
        let updater = MarkerFileUpdater(
            markerStart: config.resolvedMarkerStart,
            markerEnd: config.resolvedMarkerEnd,
            themeName: config.themeName
        )

        // Update attrs.xml
        try updateThemeAttributesFile(
            url: attrsURL,
            content: result.attrsContent,
            updater: updater,
            autoCreate: config.shouldAutoCreateMarkers,
            template: attrsXMLTemplate(updater: updater)
        )

        // Update styles.xml (light)
        try updateThemeAttributesFile(
            url: stylesURL,
            content: result.stylesContent,
            updater: updater,
            autoCreate: config.shouldAutoCreateMarkers,
            template: nil // No auto-create for styles.xml - requires manual theme setup
        )

        // Update styles-night.xml (dark) if file exists
        if FileManager.default.fileExists(atPath: stylesNightURL.path) {
            try updateThemeAttributesFile(
                url: stylesNightURL,
                content: result.stylesContent,
                updater: updater,
                autoCreate: false,
                template: nil
            )
        }
    }

    func updateThemeAttributesFile(
        url: URL,
        content: String,
        updater: MarkerFileUpdater,
        autoCreate: Bool,
        template: String?
    ) throws {
        // Ensure parent directory exists
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )

        let updatedContent = try updater.update(
            content: content,
            in: url,
            autoCreate: autoCreate,
            templateContent: template
        )

        try Data(updatedContent.utf8).write(to: url, options: .atomic)
    }

    func attrsXMLTemplate(updater: MarkerFileUpdater) -> String {
        """
        <?xml version="1.0" encoding="utf-8"?>
        <resources>
            \(updater.fullStartMarker)
            \(updater.fullEndMarker)
        </resources>
        """
    }
}
