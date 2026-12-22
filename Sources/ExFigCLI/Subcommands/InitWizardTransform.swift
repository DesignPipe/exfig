// swiftlint:disable file_length

// MARK: - Template Transformation (Pure, Testable)

extension InitWizard {
    /// Apply wizard result to a platform template, removing unselected sections and substituting values.
    static func applyResult(_ result: InitWizardResult, to template: String) -> String {
        var output = template

        // Substitute file IDs
        output = output.replacingOccurrences(of: "shPilWnVdJfo10YF12345", with: result.lightFileId)

        if let darkId = result.darkFileId {
            output = output.replacingOccurrences(of: "KfF6DnJTWHGZzC912345", with: darkId)
        } else {
            output = removeDarkFileIdLine(from: output)
        }

        // Substitute frame names
        if let iconsFrame = result.iconsFrameName {
            output = substituteFrameName(in: output, section: "icons", name: iconsFrame)
        }
        if let imagesFrame = result.imagesFrameName {
            output = substituteFrameName(in: output, section: "images", name: imagesFrame)
        }

        // Substitute page names
        if let iconsPage = result.iconsPageName {
            output = uncommentPageName(in: output, section: "icons", name: iconsPage)
        }
        if let imagesPage = result.imagesPageName {
            output = uncommentPageName(in: output, section: "images", name: imagesPage)
        }

        // Set the variables source of the colors entry
        if let vars = result.variablesConfig {
            output = applyVariables(vars, to: output)
        }

        // Remove unselected asset sections
        let allTypes: [InitAssetType] = [.colors, .icons, .images, .typography]
        for assetType in allTypes where !result.selectedAssetTypes.contains(assetType) {
            output = removeAssetSections(from: output, assetType: assetType)
        }

        // Collapse 3+ consecutive blank lines to 2
        output = collapseBlankLines(output)

        return output
    }

    // MARK: - Line-Level Operations

    /// Remove the `darkFileId = "..."` line (and its comment) from the template.
    static func removeDarkFileIdLine(from template: String) -> String {
        var lines = template.components(separatedBy: "\n")
        lines.removeAll { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            return trimmed.hasPrefix("darkFileId = ")
                || trimmed == "// [optional] Identifier of the file containing dark color palette and dark images."
                || trimmed == "// [optional] Identifier of the file containing dark color palette."
        }
        return lines.joined(separator: "\n")
    }

    /// Substitute the default frame name in the `figmaFrameName = "..."` line within a section.
    static func substituteFrameName(in template: String, section: String, name: String) -> String {
        let defaultName = section == "icons" ? "Icons" : "Illustrations"
        let lines = template.components(separatedBy: "\n")
        var result: [String] = []
        var inSection = false

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.contains("\(section) = new Common.") {
                inSection = true
            }

            if inSection, trimmed.hasPrefix("figmaFrameName = \"\(defaultName)\"") {
                result.append(line.replacingOccurrences(of: "\"\(defaultName)\"", with: "\"\(name)\""))
                inSection = false
            } else {
                result.append(line)
            }

            if inSection, trimmed == "}" {
                inSection = false
            }
        }

        return result.joined(separator: "\n")
    }

    /// Uncomment `figmaPageName` within a common section and set the value.
    static func uncommentPageName(in template: String, section: String, name: String) -> String {
        let lines = template.components(separatedBy: "\n")
        var result: [String] = []
        var inSection = false

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.contains("\(section) = new Common.") {
                inSection = true
            }

            if inSection, trimmed.hasPrefix("// figmaPageName = ") {
                let indent = String(line.prefix(while: { $0 == " " }))
                result.append("\(indent)figmaPageName = \"\(name)\"")
                inSection = false
            } else {
                result.append(line)
            }

            if inSection, trimmed == "}" {
                inSection = false
            }
        }

        return result.joined(separator: "\n")
    }

    // MARK: - Section Removal

    /// Remove all sections (common + platform) for the given asset type.
    static func removeAssetSections(from template: String, assetType: InitAssetType) -> String {
        var output = template

        for marker in commonSectionMarkers(for: assetType) {
            output = removeSection(from: output, matching: marker)
        }
        for marker in platformSectionMarkers(for: assetType) {
            output = removeSection(from: output, matching: marker)
        }

        return output
    }

    /// Remove a PKL section starting with a line matching the marker, counting braces to find the end.
    /// Also strips preceding comment lines and blank lines.
    static func removeSection(from template: String, matching marker: String) -> String {
        let lines = template.components(separatedBy: "\n")
        var result: [String] = []
        var braceDepth = 0
        var removing = false

        for line in lines {
            if removing {
                braceDepth += braceBalance(in: line)
                if braceDepth <= 0 { removing = false }
                continue
            }

            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.contains(marker) else {
                result.append(line)
                continue
            }

            // Start removing: strip preceding comments/blanks
            removing = true
            braceDepth = braceBalance(in: line)
            stripTrailingCommentsAndBlanks(&result)
            if braceDepth <= 0 { removing = false }
        }

        // Safety: if still removing at EOF, the section was never closed — return template unchanged
        if removing {
            assertionFailure("removeSection: unclosed section for marker '\(marker)' — template may be malformed")
            return template
        }

        return result.joined(separator: "\n")
    }

    // MARK: - Color Variables

    /// Fields of the colors entry that name the Figma variables.
    private static let variablesFields = [
        "tokensFileId", "tokensCollectionName", "lightModeName", "darkModeName",
        "lightHCModeName", "darkHCModeName", "primitivesModeName",
    ]

    /// Set the Figma variables that the colors entry reads. Without a dark mode, remove `darkModeName`.
    static func applyVariables(_ config: InitVariablesConfig, to template: String) -> String {
        var output = setField("tokensFileId", to: config.tokensFileId, in: template)
        output = setField("tokensCollectionName", to: config.collectionName, in: output)
        output = setField("lightModeName", to: config.lightModeName, in: output)
        return if let darkModeName = config.darkModeName {
            setField("darkModeName", to: darkModeName, in: output)
        } else {
            removeField("darkModeName", from: output)
        }
    }

    /// Replace the string value of each `name = "..."` line.
    private static func setField(_ name: String, to value: String, in template: String) -> String {
        template.components(separatedBy: "\n").map { line in
            let indent = line.prefix(while: { $0 == " " })
            return line.dropFirst(indent.count).hasPrefix("\(name) = ") ? "\(indent)\(name) = \"\(value)\"" : line
        }.joined(separator: "\n")
    }

    /// Remove each `name = ...` line, also if it is a comment, and the comment line before it.
    private static func removeField(_ name: String, from template: String) -> String {
        var result: [String] = []
        for line in template.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("\(name) = ") || trimmed.hasPrefix("// \(name) = ") else {
                result.append(line)
                continue
            }
            if result.last?.trimmingCharacters(in: .whitespaces).hasPrefix("//") == true {
                result.removeLast()
            }
        }
        return result.joined(separator: "\n")
    }

    // MARK: - Section Markers

    private static func commonSectionMarkers(for assetType: InitAssetType) -> [String] {
        switch assetType {
        case .colors:
            []
        case .icons:
            ["icons = new Common.Icons {"]
        case .images:
            ["images = new Common.Images {"]
        case .typography:
            ["typography = new Common.Typography {"]
        }
    }

    private static func platformSectionMarkers(for assetType: InitAssetType) -> [String] {
        switch assetType {
        case .colors:
            ["colors = new Listing {"]
        case .icons:
            ["icons = new Listing {"]
        case .images:
            ["images = new Listing {"]
        case .typography:
            [
                "typography = new iOS.Typography {",
                "typography = new Android.Typography {",
            ]
        }
    }

    // MARK: - Utilities

    private static func braceBalance(in line: String) -> Int {
        var balance = 0
        for char in line {
            if char == "{" { balance += 1 }
            if char == "}" { balance -= 1 }
        }
        return balance
    }

    private static func stripTrailingCommentsAndBlanks(_ lines: inout [String]) {
        while let last = lines.last {
            let trimmed = last.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("//") || trimmed.isEmpty {
                lines.removeLast()
            } else {
                break
            }
        }
    }

    // MARK: - Penpot Template Transformation

    /// Apply Penpot wizard result to a platform template.
    /// Removes Figma-specific sections and inserts `penpotSource` blocks.
    static func applyPenpotResult(_ result: InitWizardResult, to template: String) -> String {
        var output = template

        // Remove figma section entirely
        output = removeSection(from: output, matching: "figma = new Figma.FigmaConfig {")
        // Remove Figma import
        output = output.replacingOccurrences(
            of: "import \".exfig/schemas/Figma.pkl\"\n",
            with: ""
        )

        // Remove dark file ID lines
        output = removeDarkFileIdLine(from: output)

        // Remove the Figma variables (Penpot colors use penpotSource)
        for field in variablesFields {
            output = removeField(field, from: output)
        }

        // Remove common icons/images sections (Penpot uses path filters, not frame names)
        output = removeSection(from: output, matching: "icons = new Common.Icons {")
        output = removeSection(from: output, matching: "images = new Common.Images {")
        output = removeSection(from: output, matching: "typography = new Common.Typography {")

        // Insert penpotSource and the library path into each platform entry
        output = insertPenpotSource(into: output, result: result)

        // Remove unselected asset sections
        let allTypes: [InitAssetType] = [.colors, .icons, .images, .typography]
        for assetType in allTypes where !result.selectedAssetTypes.contains(assetType) {
            output = removeAssetSections(from: output, assetType: assetType)
        }

        output = collapseBlankLines(output)
        return output
    }

    /// Insert a `penpotSource` block after the opening brace of each platform entry.
    ///
    /// Icons and images also get `figmaFrameName`, because the Penpot source uses it as the library path.
    private static func insertPenpotSource(into template: String, result: InitWizardResult) -> String {
        let entryPattern = #"^new (iOS|Android|Flutter|Web)\.\w+Entry \{$"#
        var output: [String] = []

        for line in template.components(separatedBy: "\n") {
            output.append(line)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.range(of: entryPattern, options: .regularExpression) != nil else { continue }

            var block = ["penpotSource = new Common.PenpotSource {", "  fileId = \"\(result.lightFileId)\""]
            if let baseURL = result.penpotBaseURL {
                block.append("  baseUrl = \"\(baseURL)\"")
            }
            block.append("}")

            let libraryPath: String? = if trimmed.contains(".IconsEntry {") {
                result.iconsFrameName
            } else if trimmed.contains(".ImagesEntry {") {
                result.imagesFrameName
            } else {
                nil
            }
            if let libraryPath {
                block.append("// Path prefix of the components in the Penpot library")
                block.append("figmaFrameName = \"\(libraryPath)\"")
            }

            let indent = String(line.prefix(while: { $0 == " " })) + "  "
            output += block.map { indent + $0 }
        }

        return output.joined(separator: "\n")
    }

    static func collapseBlankLines(_ text: String) -> String {
        let lines = text.components(separatedBy: "\n")
        var result: [String] = []
        var consecutiveBlanks = 0

        for line in lines {
            if line.trimmingCharacters(in: .whitespaces).isEmpty {
                consecutiveBlanks += 1
                if consecutiveBlanks <= 2 {
                    result.append(line)
                }
            } else {
                consecutiveBlanks = 0
                result.append(line)
            }
        }

        return result.joined(separator: "\n")
    }
}

// swiftlint:enable file_length
