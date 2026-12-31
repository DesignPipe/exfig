@testable import ExFigCLI
import FigmaAPI
import XCTest

final class FigmaCredentialEnvironmentTests: XCTestCase {
    func testPersonalToken() {
        XCTAssertEqual(
            FigmaCredential.fromEnvironment(["FIGMA_PERSONAL_TOKEN": "pat"]),
            .personalAccessToken("pat")
        )
    }

    func testOAuthTokenWinsOverPersonalToken() {
        XCTAssertEqual(
            FigmaCredential.fromEnvironment(["FIGMA_PERSONAL_TOKEN": "pat", "FIGMA_OAUTH_TOKEN": "oauth"]),
            .oauthToken("oauth")
        )
    }

    func testEmptyOAuthTokenCountsAsNotSet() {
        XCTAssertEqual(
            FigmaCredential.fromEnvironment(["FIGMA_PERSONAL_TOKEN": "pat", "FIGMA_OAUTH_TOKEN": ""]),
            .personalAccessToken("pat")
        )
    }

    func testNoToken() {
        XCTAssertNil(FigmaCredential.fromEnvironment([:]))
    }
}
