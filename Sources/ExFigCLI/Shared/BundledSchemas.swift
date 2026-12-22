import ExFigConfig
import Foundation

/// The PKL schemas in the resource bundle of this ExFig.
enum BundledSchemas {
    /// Serves the bundled schemas as `exfig:/<file name>`.
    static let moduleReader = SchemaModuleReader(version: ExFigCommand.version) { fileName in
        guard fileName.hasSuffix(".pkl"), SchemaExtractor.schemaFiles.contains(fileName) else { return nil }
        return try String(contentsOf: directory().appendingPathComponent(fileName), encoding: .utf8)
    }

    /// The directory that contains the schemas.
    static func directory() throws -> URL {
        guard let url = Bundle.module.url(forResource: "Schemas", withExtension: nil) else {
            throw ExFigError.custom(errorString: "PKL schemas not found in application bundle")
        }
        return url
    }
}

extension PKLEvaluator {
    /// Evaluates a config. The bundled schemas are available as `exfig:/` URIs.
    static func evaluate(configPath: URL) async throws -> ExFig.ModuleImpl {
        try await evaluate(configPath: configPath, schemas: BundledSchemas.moduleReader)
    }

    /// Evaluates a lint-only config. The bundled schemas are available as `exfig:/` URIs.
    static func evaluateLintConfig(configPath: URL) async throws -> Lint.ModuleImpl {
        try await evaluateLintConfig(configPath: configPath, schemas: BundledSchemas.moduleReader)
    }
}
