import XCTest
@testable import TranslationApp

final class TranslationServiceErrorParsingTests: XCTestCase {
    func testOpenAIErrorSummaryUsesStructuredMessage() throws {
        let json = """
        {
          "error": {
            "message": "The model `gpt-x` does not exist",
            "type": "invalid_request_error",
            "code": "model_not_found"
          }
        }
        """
        let data = try XCTUnwrap(json.data(using: .utf8))

        let summary = TranslationService.providerErrorSummary(from: data, provider: .openAI)

        XCTAssertEqual(
            summary,
            "The model `gpt-x` does not exist type=invalid_request_error code=model_not_found"
        )
    }

    func testAnthropicErrorSummaryUsesStructuredMessage() throws {
        let json = """
        {
          "error": {
            "type": "invalid_request_error",
            "message": "model is not available for this account"
          }
        }
        """
        let data = try XCTUnwrap(json.data(using: .utf8))

        let summary = TranslationService.providerErrorSummary(from: data, provider: .anthropic)

        XCTAssertEqual(summary, "model is not available for this account type=invalid_request_error")
    }

    func testProviderErrorSummaryFallsBackToRawBody() throws {
        let data = try XCTUnwrap("plain text error".data(using: .utf8))

        let summary = TranslationService.providerErrorSummary(from: data, provider: .openAI)

        XCTAssertEqual(summary, "plain text error")
    }
}
