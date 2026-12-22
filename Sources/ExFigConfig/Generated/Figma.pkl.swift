// Code generated from Pkl module `Figma`. DO NOT EDIT.
import PklSwift

public enum Figma {}

extension Figma {
    /// Figma API configuration.
    public struct Module: PklRegisteredType, Decodable, Hashable, Sendable {
        public static let registeredIdentifier: String = "Figma"

        public init() {}
    }

    /// Figma file configuration.
    /// Required for icons, images, and typography, and for color styles in `exfig download`.
    /// Optional when the config exports only colors.
    public struct FigmaConfig: PklRegisteredType, Decodable, Hashable, Sendable {
        public static let registeredIdentifier: String = "Figma#FigmaConfig"

        /// Figma file ID for light mode icons, images, typography, and color styles.
        public var lightFileId: String?

        /// Figma file ID for dark mode.
        public var darkFileId: String?

        /// Figma file ID for light high contrast mode.
        public var lightHighContrastFileId: String?

        /// Figma file ID for dark high contrast mode.
        public var darkHighContrastFileId: String?

        /// Request timeout in seconds.
        public var timeout: Float64?

        /// Maximum API requests per minute. CLI --rate-limit overrides.
        /// Tier 1 endpoints (GET file, GET images): 10–20/min on Dev/Full seats.
        /// Tier 2 endpoints (Variables, Image fills): 25–100/min.
        /// Tier 3 endpoints (Components, file metadata): 50–150/min.
        /// Limit is per-token + per-plan, not per-IP. See https://developers.figma.com/docs/rest-api/rate-limits/
        public var rateLimit: Int?

        /// Maximum retry attempts for failed API requests. CLI --max-retries overrides.
        public var maxRetries: Int?

        /// Maximum concurrent CDN downloads (icons/images only).
        /// Ignored by colors/typography. CLI --concurrent-downloads overrides.
        /// NOTE: client-side cap on CDN connections (URLSession.httpMaximumConnectionsPerHost),
        /// not a Figma REST API limit. Use `rateLimit` for API throttling.
        public var concurrentDownloads: Int?

        public init(
            lightFileId: String?,
            darkFileId: String?,
            lightHighContrastFileId: String?,
            darkHighContrastFileId: String?,
            timeout: Float64?,
            rateLimit: Int?,
            maxRetries: Int?,
            concurrentDownloads: Int?
        ) {
            self.lightFileId = lightFileId
            self.darkFileId = darkFileId
            self.lightHighContrastFileId = lightHighContrastFileId
            self.darkHighContrastFileId = darkHighContrastFileId
            self.timeout = timeout
            self.rateLimit = rateLimit
            self.maxRetries = maxRetries
            self.concurrentDownloads = concurrentDownloads
        }
    }

    /// Load the Pkl module at the given source and evaluate it into `Figma.Module`.
    ///
    /// - Parameter source: The source of the Pkl module.
    public static func loadFrom(source: ModuleSource) async throws -> Figma.Module {
        try await PklSwift.withEvaluator { evaluator in
            try await loadFrom(evaluator: evaluator, source: source)
        }
    }

    /// Load the Pkl module at the given source and evaluate it with the given evaluator into
    /// `Figma.Module`.
    ///
    /// - Parameter evaluator: The evaluator to use for evaluation.
    /// - Parameter source: The module to evaluate.
    public static func loadFrom(
        evaluator: PklSwift.Evaluator,
        source: PklSwift.ModuleSource
    ) async throws -> Figma.Module {
        try await evaluator.evaluateModule(source: source, as: Module.self)
    }
}
