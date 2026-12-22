// Code generated from Pkl module `Common`. DO NOT EDIT.
import PklSwift

public enum Common {}

public protocol Common_VariablesSource: Common_NameProcessing {
    var sourceKind: Common.SourceKind? { get }

    var penpotSource: Common.PenpotSource? { get }

    var tokensFile: Common.TokensFile? { get }

    var tokensFileId: String? { get }

    var tokensCollectionName: String? { get }

    var lightModeName: String? { get }

    var darkModeName: String? { get }

    var lightHCModeName: String? { get }

    var darkHCModeName: String? { get }

    var primitivesModeName: String? { get }
}

public protocol Common_NameProcessing: PklRegisteredType, DynamicallyEquatable, Hashable, Sendable {
    var nameValidateRegexp: String? { get }

    var nameReplaceRegexp: String? { get }
}

public protocol Common_FrameSource: Common_NameProcessing {
    var sourceKind: Common.SourceKind? { get }

    var penpotSource: Common.PenpotSource? { get }

    var figmaFrameName: String? { get }

    var figmaPageName: String? { get }

    var figmaFileId: String? { get }

    var rtlProperty: String? { get }

    var rtlActiveValues: [String]? { get }

    var variablesDarkMode: Common.VariablesDarkMode? { get }
}

extension Common {
    /// Design source kind — identifies the tool or data source for asset loading.
    public enum SourceKind: String, CaseIterable, CodingKeyRepresentable, Decodable, Hashable, Sendable {
        case figma = "figma"
        case penpot = "penpot"
        case tokensFile = "tokens-file"
        case tokensStudio = "tokens-studio"
        case sketchFile = "sketch-file"
    }

    /// WebP encoding mode.
    public enum WebpEncoding: String, CaseIterable, CodingKeyRepresentable, Decodable, Hashable, Sendable {
        case lossy = "lossy"
        case lossless = "lossless"
    }

    /// Naming style for generated code identifiers.
    public enum NameStyle: String, CaseIterable, CodingKeyRepresentable, Decodable, Hashable, Sendable {
        case camelCase = "camelCase"
        case snake_case = "snake_case"
        case pascalCase = "PascalCase"
        case flatCase = "flatCase"
        case kebabCase = "kebab-case"
        case sCREAMING_SNAKE_CASE = "SCREAMING_SNAKE_CASE"
    }

    /// Vector format for icons.
    public enum VectorFormat: String, CaseIterable, CodingKeyRepresentable, Decodable, Hashable, Sendable {
        case pdf = "pdf"
        case svg = "svg"
    }

    /// Source format for fetching images from Figma API.
    /// - `png`: Download raster PNG from Figma (default, legacy behavior)
    /// - `svg`: Download SVG and rasterize locally with resvg (higher quality)
    public enum SourceFormat: String, CaseIterable, CodingKeyRepresentable, Decodable, Hashable, Sendable {
        case png = "png"
        case svg = "svg"
    }

    public typealias VariablesSource = Common_VariablesSource

    /// Figma Variables source configuration.
    /// Used for colors that come from Figma Variables API.
    /// The colors export requires `tokensFileId`, `tokensCollectionName` and `lightModeName`,
    /// or `penpotSource`, or `tokensFile`.
    public struct VariablesSourceImpl: VariablesSource {
        public static let registeredIdentifier: String = "Common#VariablesSource"

        /// Design source kind override. When null, auto-detected:
        /// - If `penpotSource` is set → "penpot"
        /// - If `tokensFile` is set → "tokens-file"
        /// - Otherwise → "figma"
        public var sourceKind: SourceKind?

        /// Penpot source configuration (bypasses Figma API when set).
        public var penpotSource: PenpotSource?

        /// Local .tokens.json file source (bypasses Figma API when set).
        public var tokensFile: TokensFile?

        /// Figma file ID containing the variables.
        public var tokensFileId: String?

        /// Name of the variable collection.
        public var tokensCollectionName: String?

        /// Mode name for light theme.
        public var lightModeName: String?

        /// Mode name for dark theme.
        public var darkModeName: String?

        /// Mode name for light high contrast theme.
        public var lightHCModeName: String?

        /// Mode name for dark high contrast theme.
        public var darkHCModeName: String?

        /// Mode name for primitives/aliases layer.
        public var primitivesModeName: String?

        /// Regex pattern for validating/capturing names.
        public var nameValidateRegexp: String?

        /// Replacement pattern using captured groups.
        public var nameReplaceRegexp: String?

        public init(
            sourceKind: SourceKind?,
            penpotSource: PenpotSource?,
            tokensFile: TokensFile?,
            tokensFileId: String?,
            tokensCollectionName: String?,
            lightModeName: String?,
            darkModeName: String?,
            lightHCModeName: String?,
            darkHCModeName: String?,
            primitivesModeName: String?,
            nameValidateRegexp: String?,
            nameReplaceRegexp: String?
        ) {
            self.sourceKind = sourceKind
            self.penpotSource = penpotSource
            self.tokensFile = tokensFile
            self.tokensFileId = tokensFileId
            self.tokensCollectionName = tokensCollectionName
            self.lightModeName = lightModeName
            self.darkModeName = darkModeName
            self.lightHCModeName = lightHCModeName
            self.darkHCModeName = darkHCModeName
            self.primitivesModeName = primitivesModeName
            self.nameValidateRegexp = nameValidateRegexp
            self.nameReplaceRegexp = nameReplaceRegexp
        }
    }

    /// Common types and configurations shared across all platforms.
    public struct Module: PklRegisteredType, Decodable, Hashable, Sendable {
        public static let registeredIdentifier: String = "Common"

        public init() {}
    }

    /// WebP encoding options.
    public struct WebpOptions: PklRegisteredType, Decodable, Hashable, Sendable {
        public static let registeredIdentifier: String = "Common#WebpOptions"

        /// Encoding mode.
        public var encoding: WebpEncoding

        /// Quality for lossy encoding (0-100).
        public var quality: Int?

        public init(encoding: WebpEncoding, quality: Int?) {
            self.encoding = encoding
            self.quality = quality
        }
    }

    /// Local W3C DTCG .tokens.json file source.
    /// When set on a colors entry, bypasses Figma API and reads tokens from a local file.
    public struct TokensFile: PklRegisteredType, Decodable, Hashable, Sendable {
        public static let registeredIdentifier: String = "Common#TokensFile"

        /// Path to the .tokens.json file.
        public var path: String

        /// Optional dot-path prefix to filter tokens (e.g., "Brand.Colors").
        public var groupFilter: String?

        public init(path: String, groupFilter: String?) {
            self.path = path
            self.groupFilter = groupFilter
        }
    }

    /// Penpot design source configuration.
    /// When set on a colors/icons/images entry, loads assets from Penpot API instead of Figma.
    public struct PenpotSource: PklRegisteredType, Decodable, Hashable, Sendable {
        public static let registeredIdentifier: String = "Common#PenpotSource"

        /// Penpot file UUID.
        public var fileId: String

        /// Penpot instance base URL (default: Penpot cloud).
        public var baseUrl: String

        /// Optional path prefix to filter assets (e.g., "Brand/Primary").
        public var pathFilter: String?

        public init(fileId: String, baseUrl: String, pathFilter: String?) {
            self.fileId = fileId
            self.baseUrl = baseUrl
            self.pathFilter = pathFilter
        }
    }

    /// Dark mode via Figma Variable bindings (per-entry).
    /// Resolves variable values in dark mode and replaces colors in exported SVGs.
    public struct VariablesDarkMode: PklRegisteredType, Decodable, Hashable, Sendable {
        public static let registeredIdentifier: String = "Common#VariablesDarkMode"

        /// Variable collection name (e.g., "DesignTokens").
        public var collectionName: String

        /// Light mode name in the collection (e.g., "Light").
        public var lightModeName: String

        /// Dark mode name in the collection (e.g., "Dark").
        public var darkModeName: String

        /// Primitives mode for resolving variable aliases (e.g., "Value").
        public var primitivesModeName: String?

        /// Figma file ID containing the full variable chain (including primitives).
        /// When variables reference an external library, specify the library file ID here.
        /// Defaults to the entry's figmaFileId if not set.
        public var variablesFileId: String?

        public init(
            collectionName: String,
            lightModeName: String,
            darkModeName: String,
            primitivesModeName: String?,
            variablesFileId: String?
        ) {
            self.collectionName = collectionName
            self.lightModeName = lightModeName
            self.darkModeName = darkModeName
            self.primitivesModeName = primitivesModeName
            self.variablesFileId = variablesFileId
        }
    }

    /// Dark mode via name suffix splitting (global, on common.icons/images/colors).
    /// Icons/images with the suffix are treated as dark variants.
    public struct SuffixDarkMode: PklRegisteredType, Decodable, Hashable, Sendable {
        public static let registeredIdentifier: String = "Common#SuffixDarkMode"

        /// Dark mode name suffix (e.g., "_dark").
        public var suffix: String

        public init(suffix: String) {
            self.suffix = suffix
        }
    }

    /// Cache configuration for tracking Figma file versions.
    public struct Cache: PklRegisteredType, Decodable, Hashable, Sendable {
        public static let registeredIdentifier: String = "Common#Cache"

        /// Enable version tracking cache.
        public var enabled: Bool?

        /// Custom path to cache file.
        public var path: String?

        public init(enabled: Bool?, path: String?) {
            self.enabled = enabled
            self.path = path
        }
    }

    public typealias NameProcessing = Common_NameProcessing

    /// Name validation and transformation configuration.
    public struct NameProcessingImpl: NameProcessing {
        public static let registeredIdentifier: String = "Common#NameProcessing"

        /// Regex pattern for validating/capturing names.
        public var nameValidateRegexp: String?

        /// Replacement pattern using captured groups.
        public var nameReplaceRegexp: String?

        public init(nameValidateRegexp: String?, nameReplaceRegexp: String?) {
            self.nameValidateRegexp = nameValidateRegexp
            self.nameReplaceRegexp = nameReplaceRegexp
        }
    }

    public typealias FrameSource = Common_FrameSource

    /// Figma Frame source configuration.
    /// Used for icons and images that come from Figma frames.
    public struct FrameSourceImpl: FrameSource {
        public static let registeredIdentifier: String = "Common#FrameSource"

        /// Design source kind override. When null, auto-detected:
        /// - If `penpotSource` is set → "penpot"
        /// - Otherwise → "figma"
        public var sourceKind: SourceKind?

        /// Penpot source configuration (bypasses Figma API when set).
        public var penpotSource: PenpotSource?

        /// Figma frame name to export from.
        public var figmaFrameName: String?

        /// Figma page name to filter components by.
        /// When set, only components from this specific page are exported.
        /// Useful when multiple pages have frames with the same name.
        public var figmaPageName: String?

        /// Override Figma file ID for this specific entry.
        /// When set, overrides the global `figma.lightFileId` for loading data.
        public var figmaFileId: String?

        /// Figma component property name for RTL variant detection.
        /// When set, components in a COMPONENT_SET with this variant property
        /// have their RTL=Off variant exported with RTL metadata (isRTL flag).
        /// RTL=On variants are automatically skipped — the base variant is
        /// mirrored at runtime by the platform (iOS languageDirection, Android autoMirrored).
        /// Set to null to disable variant-based RTL detection.
        public var rtlProperty: String?

        /// Values of the RTL variant property that indicate "active" RTL direction.
        /// Components with these values are skipped during export — the base variant
        /// is mirrored at runtime by the platform.
        /// Default: `new { "On" }`. Set to `new { "On"; "true" }` if your Figma file
        /// uses both naming conventions.
        public var rtlActiveValues: [String]?

        /// Dark mode generation via Figma Variable bindings.
        /// When set, dark SVG variants are generated by resolving variable bindings
        /// and replacing colors in the light SVG.
        public var variablesDarkMode: VariablesDarkMode?

        /// Regex pattern for validating/capturing names.
        public var nameValidateRegexp: String?

        /// Replacement pattern using captured groups.
        public var nameReplaceRegexp: String?

        public init(
            sourceKind: SourceKind?,
            penpotSource: PenpotSource?,
            figmaFrameName: String?,
            figmaPageName: String?,
            figmaFileId: String?,
            rtlProperty: String?,
            rtlActiveValues: [String]?,
            variablesDarkMode: VariablesDarkMode?,
            nameValidateRegexp: String?,
            nameReplaceRegexp: String?
        ) {
            self.sourceKind = sourceKind
            self.penpotSource = penpotSource
            self.figmaFrameName = figmaFrameName
            self.figmaPageName = figmaPageName
            self.figmaFileId = figmaFileId
            self.rtlProperty = rtlProperty
            self.rtlActiveValues = rtlActiveValues
            self.variablesDarkMode = variablesDarkMode
            self.nameValidateRegexp = nameValidateRegexp
            self.nameReplaceRegexp = nameReplaceRegexp
        }
    }

    /// Common colors settings shared across platforms.
    public struct Colors: NameProcessing {
        public static let registeredIdentifier: String = "Common#Colors"

        /// Dark mode via name suffix splitting.
        public var suffixDarkMode: SuffixDarkMode?

        /// Suffix for light high contrast colors.
        public var lightHCModeSuffix: String?

        /// Suffix for dark high contrast colors.
        public var darkHCModeSuffix: String?

        /// Regex pattern for validating/capturing names.
        public var nameValidateRegexp: String?

        /// Replacement pattern using captured groups.
        public var nameReplaceRegexp: String?

        public init(
            suffixDarkMode: SuffixDarkMode?,
            lightHCModeSuffix: String?,
            darkHCModeSuffix: String?,
            nameValidateRegexp: String?,
            nameReplaceRegexp: String?
        ) {
            self.suffixDarkMode = suffixDarkMode
            self.lightHCModeSuffix = lightHCModeSuffix
            self.darkHCModeSuffix = darkHCModeSuffix
            self.nameValidateRegexp = nameValidateRegexp
            self.nameReplaceRegexp = nameReplaceRegexp
        }
    }

    /// Common icons settings shared across platforms.
    public struct Icons: NameProcessing {
        public static let registeredIdentifier: String = "Common#Icons"

        /// Figma frame name containing icons.
        public var figmaFrameName: String?

        /// Figma page name to filter icons by.
        public var figmaPageName: String?

        /// Dark mode via name suffix splitting.
        public var suffixDarkMode: SuffixDarkMode?

        /// If true, exit with error when pathData exceeds 32,767 bytes (AAPT limit).
        public var strictPathValidation: Bool?

        /// Regex pattern for validating/capturing names.
        public var nameValidateRegexp: String?

        /// Replacement pattern using captured groups.
        public var nameReplaceRegexp: String?

        public init(
            figmaFrameName: String?,
            figmaPageName: String?,
            suffixDarkMode: SuffixDarkMode?,
            strictPathValidation: Bool?,
            nameValidateRegexp: String?,
            nameReplaceRegexp: String?
        ) {
            self.figmaFrameName = figmaFrameName
            self.figmaPageName = figmaPageName
            self.suffixDarkMode = suffixDarkMode
            self.strictPathValidation = strictPathValidation
            self.nameValidateRegexp = nameValidateRegexp
            self.nameReplaceRegexp = nameReplaceRegexp
        }
    }

    /// Common images settings shared across platforms.
    public struct Images: NameProcessing {
        public static let registeredIdentifier: String = "Common#Images"

        /// Figma frame name containing images.
        public var figmaFrameName: String?

        /// Figma page name to filter images by.
        public var figmaPageName: String?

        /// Dark mode via name suffix splitting.
        public var suffixDarkMode: SuffixDarkMode?

        /// Regex pattern for validating/capturing names.
        public var nameValidateRegexp: String?

        /// Replacement pattern using captured groups.
        public var nameReplaceRegexp: String?

        public init(
            figmaFrameName: String?,
            figmaPageName: String?,
            suffixDarkMode: SuffixDarkMode?,
            nameValidateRegexp: String?,
            nameReplaceRegexp: String?
        ) {
            self.figmaFrameName = figmaFrameName
            self.figmaPageName = figmaPageName
            self.suffixDarkMode = suffixDarkMode
            self.nameValidateRegexp = nameValidateRegexp
            self.nameReplaceRegexp = nameReplaceRegexp
        }
    }

    /// Common typography settings shared across platforms.
    public struct Typography: NameProcessing {
        public static let registeredIdentifier: String = "Common#Typography"

        /// Regex pattern for validating/capturing names.
        public var nameValidateRegexp: String?

        /// Replacement pattern using captured groups.
        public var nameReplaceRegexp: String?

        public init(nameValidateRegexp: String?, nameReplaceRegexp: String?) {
            self.nameValidateRegexp = nameValidateRegexp
            self.nameReplaceRegexp = nameReplaceRegexp
        }
    }

    /// Common Figma Variables colors source (required fields version).
    /// The `exfig download` commands and the MCP server use this source.
    /// The colors export does not use it: each colors entry has its own source.
    public struct VariablesColors: NameProcessing {
        public static let registeredIdentifier: String = "Common#VariablesColors"

        /// Figma file ID containing the variables (required).
        public var tokensFileId: String

        /// Name of the variable collection (required).
        public var tokensCollectionName: String

        /// Mode name for light theme (required).
        public var lightModeName: String

        /// Mode name for dark theme.
        public var darkModeName: String?

        /// Mode name for light high contrast theme.
        public var lightHCModeName: String?

        /// Mode name for dark high contrast theme.
        public var darkHCModeName: String?

        /// Mode name for primitives/aliases layer.
        public var primitivesModeName: String?

        /// Regex pattern for validating/capturing names.
        public var nameValidateRegexp: String?

        /// Replacement pattern using captured groups.
        public var nameReplaceRegexp: String?

        public init(
            tokensFileId: String,
            tokensCollectionName: String,
            lightModeName: String,
            darkModeName: String?,
            lightHCModeName: String?,
            darkHCModeName: String?,
            primitivesModeName: String?,
            nameValidateRegexp: String?,
            nameReplaceRegexp: String?
        ) {
            self.tokensFileId = tokensFileId
            self.tokensCollectionName = tokensCollectionName
            self.lightModeName = lightModeName
            self.darkModeName = darkModeName
            self.lightHCModeName = lightHCModeName
            self.darkHCModeName = darkHCModeName
            self.primitivesModeName = primitivesModeName
            self.nameValidateRegexp = nameValidateRegexp
            self.nameReplaceRegexp = nameReplaceRegexp
        }
    }

    /// Root common configuration.
    public struct CommonConfig: PklRegisteredType, Decodable, Hashable, Sendable {
        public static let registeredIdentifier: String = "Common#CommonConfig"

        /// Cache configuration.
        public var cache: Cache?

        /// Common colors settings.
        public var colors: Colors?

        /// Figma Variables source for the `exfig download` commands and the MCP server.
        /// The colors export does not use it: each colors entry has its own source.
        public var variablesColors: VariablesColors?

        /// Common icons settings.
        public var icons: Icons?

        /// Common images settings.
        public var images: Images?

        /// Common typography settings.
        public var typography: Typography?

        public init(
            cache: Cache?,
            colors: Colors?,
            variablesColors: VariablesColors?,
            icons: Icons?,
            images: Images?,
            typography: Typography?
        ) {
            self.cache = cache
            self.colors = colors
            self.variablesColors = variablesColors
            self.icons = icons
            self.images = images
            self.typography = typography
        }
    }

    /// Load the Pkl module at the given source and evaluate it into `Common.Module`.
    ///
    /// - Parameter source: The source of the Pkl module.
    public static func loadFrom(source: ModuleSource) async throws -> Common.Module {
        try await PklSwift.withEvaluator { evaluator in
            try await loadFrom(evaluator: evaluator, source: source)
        }
    }

    /// Load the Pkl module at the given source and evaluate it with the given evaluator into
    /// `Common.Module`.
    ///
    /// - Parameter evaluator: The evaluator to use for evaluation.
    /// - Parameter source: The module to evaluate.
    public static func loadFrom(
        evaluator: PklSwift.Evaluator,
        source: PklSwift.ModuleSource
    ) async throws -> Common.Module {
        try await evaluator.evaluateModule(source: source, as: Module.self)
    }
}
