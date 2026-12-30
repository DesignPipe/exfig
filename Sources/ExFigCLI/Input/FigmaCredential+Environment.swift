import FigmaAPI
import Foundation

extension FigmaCredential {
    /// Reads the Figma credential from the environment.
    ///
    /// `FIGMA_OAUTH_TOKEN` wins over `FIGMA_PERSONAL_TOKEN`. An empty OAuth token counts as not set,
    /// because CI systems pass a missing secret as an empty string.
    static func fromEnvironment(
        _ environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> FigmaCredential? {
        if let token = environment["FIGMA_OAUTH_TOKEN"], !token.isEmpty {
            return .oauthToken(token)
        }
        return environment["FIGMA_PERSONAL_TOKEN"].map { .personalAccessToken($0) }
    }
}
