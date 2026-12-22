#if canImport(MCP)
    import Foundation
    import Logging
    import MCP

    /// Main MCP server lifecycle manager.
    /// Sets up the server, registers all handlers, and runs with StdioTransport.
    struct ExFigMCPServer {
        private let logger = Logger(label: "com.designpipe.exfig.mcp")

        func run() async throws {
            let server = Server(
                name: "exfig",
                version: ExFigCommand.version,
                capabilities: .init(
                    prompts: .init(listChanged: false),
                    resources: .init(subscribe: false, listChanged: false),
                    tools: .init(listChanged: false)
                )
            )

            let state = MCPServerState()

            // Register all handlers
            await registerToolHandlers(server: server, state: state)
            await registerResourceHandlers(server: server)
            await registerPromptHandlers(server: server)

            // Start with stdio transport
            let transport = StdioTransport(logger: logger)
            try await server.start(transport: transport)

            // Block until the process is terminated (SIGINT/SIGTERM).
            // AsyncStream continuation is never yielded or finished, so this suspends indefinitely.
            let _: Void = await withCheckedContinuation { _ in }
        }

        // MARK: - Tool Handlers

        private func registerToolHandlers(server: Server, state: MCPServerState) async {
            await server.setHandler(for: ListTools.self) { _, _ in
                .init(tools: MCPToolDefinitions.allTools)
            }

            await server.setHandler(for: CallTool.self) { params, _ in
                await MCPToolHandlers.handle(params: params, state: state)
            }
        }

        // MARK: - Resource Handlers

        private func registerResourceHandlers(server: Server) async {
            await server.setHandler(for: ListResources.self) { _, _ in
                .init(resources: MCPResources.allResources, nextCursor: nil)
            }

            await server.setHandler(for: ReadResource.self) { params, _ in
                try MCPResources.read(uri: params.uri)
            }
        }

        // MARK: - Prompt Handlers

        private func registerPromptHandlers(server: Server) async {
            await server.setHandler(for: ListPrompts.self) { _, _ in
                .init(prompts: MCPPrompts.allPrompts, nextCursor: nil)
            }

            await server.setHandler(for: GetPrompt.self) { params, _ in
                try MCPPrompts.get(name: params.name, arguments: params.arguments)
            }
        }
    }
#endif
