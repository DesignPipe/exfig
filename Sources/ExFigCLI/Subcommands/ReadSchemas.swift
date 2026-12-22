import ArgumentParser
import ExFigConfig

extension ExFigCommand {
    struct ReadSchemas: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "read",
            abstract: "Serves PKL schemas to the pkl CLI as an external module reader",
            discussion: """
            The pkl CLI starts this command to read `exfig:` modules. Do not start it by hand.
            ExFig reads `exfig:` modules without this command.

            Register the command in a PklProject file next to exfig.pkl:

              amends "pkl:Project"

              evaluatorSettings {
                externalModuleReaders {
                  ["exfig"] {
                    executable = "exfig"
                    arguments { "read" }
                  }
                }
              }

            Or pass it to one pkl command:

              pkl eval --external-module-reader 'exfig=exfig read' exfig.pkl
            """
        )

        func run() async throws {
            try await BundledSchemas.moduleReader.serve()
        }
    }
}
