@testable import ExFigCLI
import ExFigConfig
import Foundation
import Testing

/// Tests for the `exfig:` scheme, which serves the schemas of the running ExFig to a config.
@Suite(.serialized, .timeLimit(.minutes(2)))
struct SchemaSchemeTests {
    /// Writes a config to a temporary directory, gives its URL to `body`, and removes the directory.
    private func withConfig<T>(_ contents: String, _ body: (URL) async throws -> T) async throws -> T {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SchemaSchemeTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let configURL = directory.appendingPathComponent("exfig.pkl")
        try contents.write(to: configURL, atomically: true, encoding: .utf8)
        return try await body(configURL)
    }

    @Test("Evaluates a config that reads its schemas from exfig: URIs")
    func evaluatesConfig() async throws {
        let config = """
        amends "exfig:/ExFig.pkl"

        import "exfig:/iOS.pkl"

        ios = new iOS.iOSConfig {
          xcodeprojPath = "Scheme.xcodeproj"
          target = "SchemeTarget"
          xcassetsPath = "Assets.xcassets"
          xcassetsInMainBundle = true
        }
        """

        let module = try await withConfig(config) { try await PKLEvaluator.evaluate(configPath: $0) }

        #expect(module.ios?.xcodeprojPath == "Scheme.xcodeproj")
        #expect(module.ios?.target == "SchemeTarget")
    }

    @Test("Evaluates a lint config that reads its schema from an exfig: URI")
    func evaluatesLintConfig() async throws {
        let module = try await withConfig(#"amends "exfig:/Lint.pkl""#) {
            try await PKLEvaluator.evaluateLintConfig(configPath: $0)
        }

        #expect(module.iconColorVariables == nil)
    }

    @Test("Names the URI and the ExFig version when a schema does not exist")
    func reportsUnknownSchema() async throws {
        let error = await #expect(throws: (any Error).self) {
            try await withConfig(#"amends "exfig:/Missing.pkl""#) { try await PKLEvaluator.evaluate(configPath: $0) }
        }

        let message = try #require(error).localizedDescription
        #expect(message.contains("ExFig \(ExFigCommand.version) has no schema at exfig:/Missing.pkl"))
    }

    @Test("Serves each schema that a starter config imports", arguments: ["ios", "android", "flutter", "web"])
    func servesStarterConfigSchemas(platform: String) async throws {
        let template = try #require([
            "ios": iosConfigFileContents,
            "android": androidConfigFileContents,
            "flutter": flutterConfigFileContents,
            "web": webConfigFileContents,
        ][platform])
        let config = ExFigCommand.GenerateConfigFile.substituteSchemaPaths(in: template)
        let uris = config.matches(of: #/(?m)^(?:amends|import) "(.+)"/#).map { String($0.1) }
        #expect(uris.count == 5)

        for uri in uris {
            let schema = try await BundledSchemas.moduleReader.read(url: #require(URL(string: uri)))
            #expect(!schema.isEmpty)
        }
    }

    @Test("exfig read serves the schemas to the pkl CLI")
    func readServesPklCLI() async throws {
        let exfig = try #require(Self.exfigBinary, "SwiftPM did not build the exfig binary")
        let project = """
        amends "pkl:Project"

        evaluatorSettings {
          externalModuleReaders {
            ["exfig"] {
              executable = "\(exfig.path)"
              arguments { "read" }
            }
          }
        }
        """

        let output = try await withConfig("""
        amends "exfig:/ExFig.pkl"
        import "exfig:/Figma.pkl"

        figma = new Figma.FigmaConfig { lightFileId = "served-by-exfig" }
        """) { configURL in
            let directory = configURL.deletingLastPathComponent()
            try project.write(
                to: directory.appendingPathComponent("PklProject"), atomically: true, encoding: .utf8
            )
            return try Self.runPkl([
                "eval", "--project-dir", directory.path, "-x", "figma.lightFileId", configURL.path,
            ])
        }

        #expect(output.trimmingCharacters(in: .whitespacesAndNewlines) == "served-by-exfig")
    }

    @Test("exfig read stops when pkl sends the close message or closes the input", arguments: [
        [0x92, 0x32, 0x80], [],
    ] as [[UInt8]])
    func readStops(message: [UInt8]) async throws {
        let exfig = try #require(Self.exfigBinary, "SwiftPM did not build the exfig binary")
        let process = Process()
        let input = Pipe()
        process.executableURL = exfig
        process.arguments = ["read"]
        process.standardInput = input
        process.standardError = Pipe()
        try process.run()
        defer { process.terminate() }

        // pkl keeps the input open after the close message, and stops the process after 3 seconds.
        if message.isEmpty {
            try input.fileHandleForWriting.close()
        } else {
            try input.fileHandleForWriting.write(contentsOf: message)
        }
        let deadline = ContinuousClock.now + .seconds(2)
        while process.isRunning, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }

        try #require(!process.isRunning)
        #expect(process.terminationStatus == 0)
        try? input.fileHandleForWriting.close()
    }

    /// The `exfig` binary from the build products directory.
    ///
    /// The resource bundle of the tests is in that directory on Linux, and in `ExFigTests.xctest` on macOS.
    private static let exfigBinary: URL? = sequence(first: Bundle.module.bundleURL) { url in
        url.path == "/" ? nil : url.deletingLastPathComponent()
    }
    .map { $0.appendingPathComponent("exfig") }
    .first { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }

    /// Runs the `pkl` CLI and returns its standard output and standard error as one string.
    private static func runPkl(_ arguments: [String]) throws -> String {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["pkl"] + arguments
        process.standardOutput = output
        process.standardError = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return try #require(String(data: data, encoding: .utf8))
    }
}
