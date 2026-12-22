import Foundation
import MessagePack
import PklSwift
import Synchronization

/// Serves the ExFig schemas to PKL under the `exfig:` scheme.
///
/// A config can use `amends "exfig:/ExFig.pkl"` instead of a versioned `package://` URI.
/// The schemas then come from the ExFig that evaluates the config, so the config contains no version.
///
/// The URIs are hierarchical (`exfig:/iOS.pkl`) because the schemas import each other with relative paths.
/// PKL cannot resolve a relative path against an opaque URI such as `exfig:iOS.pkl`.
public struct SchemaModuleReader: ModuleReader {
    public let scheme = "exfig"
    public let isGlobbable = false
    public let hasHierarchicalUris = true
    public let isLocal = true

    private let version: String
    private let source: @Sendable (String) throws -> String?

    /// - Parameters:
    ///   - version: ExFig version for error messages.
    ///   - source: Returns the text of the schema with the given file name, or `nil` if there is no such schema.
    public init(version: String, source: @escaping @Sendable (String) throws -> String?) {
        self.version = version
        self.source = source
    }

    public func read(url: URL) async throws -> String {
        guard let schema = try source(String(url.path.dropFirst())) else {
            throw PklError("ExFig \(version) has no schema at \(url.absoluteString)")
        }
        return schema
    }

    public func listElements(uri _: URL) async throws -> [PathElement] {
        []
    }

    /// Answers the requests of the `pkl` CLI on standard input until the CLI closes the connection.
    ///
    /// The CLI starts this process as an external module reader. Standard output carries the protocol,
    /// so the process must not print anything else there.
    public func serve() async throws {
        let requests = ExternalReaderRequests(input: .standardInput)
        do {
            try await ExternalReaderClient(options: .init(requestReader: requests, moduleReaders: [self])).run()
        } catch where requests.isFinished {
            // The client reports the end of the input as an error.
        }
    }
}

/// Reads the requests of the `pkl` CLI and ends the input after the close message.
///
/// pkl-swift 0.8 waits for the next request after the close message, and `pkl` keeps the input open.
/// Without this type, each `pkl` command waits 3 seconds and then stops the reader process.
/// Remove this type when ExFig uses a pkl-swift version that stops at the close message.
private final class ExternalReaderRequests: Reader, Sendable {
    /// The start of the close message: an array of two elements and the message code.
    ///
    /// The decoder reads each MessagePack header as one byte. These two headers are adjacent only in the
    /// close message, because in all other messages the header `0x92` comes before a different code.
    private static let closeMessage: [UInt8] = [0x92, 0x32]

    private struct State {
        var lastBytes: [UInt8] = []
        var isClosing = false
        var isFinished = false
    }

    private let input: FileHandle
    private let state = Mutex(State())

    init(input: FileHandle) {
        self.input = input
    }

    /// Whether `pkl` sent the close message or closed the input.
    var isFinished: Bool {
        state.withLock { $0.isFinished }
    }

    func read(into buffer: UnsafeMutableRawBufferPointer) throws -> Int {
        if isFinished { return 0 }
        let count = try input.read(into: buffer)
        state.withLock { state in
            if count == 0 || state.isClosing {
                // The byte after the start of the close message is its empty body.
                state.isFinished = true
            }
            state.lastBytes = count == 1 ? state.lastBytes.suffix(1) + [buffer[0]] : []
            state.isClosing = state.lastBytes == Self.closeMessage
        }
        return count
    }

    func close() {
        input.closeFile()
    }
}
