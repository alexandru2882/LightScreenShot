import Core
import Foundation
import Testing
@testable import ScreenshotApp

@Suite("AppError")
struct AppErrorTests {
    private struct Underlying: Error, CustomStringConvertible {
        var description: String { "disk full" }
    }

    private nonisolated static let allCases: [AppError] = [
        .permissionDenied, .noDisplays, .displayNotFound, .captureFailed(underlying: Underlying()),
        .captureTimedOut, .emptySelection, .encodeFailed,
        .writeFailed(url: URL(fileURLWithPath: "x.png"), underlying: Underlying()),
        .printFailed, .launchAtLoginFailed(underlying: Underlying()),
    ]

    @Test("every case has a short user message and a log description", arguments: allCases)
    func everyCaseHasMessages(error: AppError) {
        #expect(!error.userMessage.isEmpty)
        #expect(error.userMessage.count <= AppError.MAX_USER_MESSAGE_LENGTH)
        #expect(!error.logDescription.isEmpty)
    }

    @Test func writeFailedPutsFileNameAndReasonInTheDetailOnly() {
        let error = AppError.writeFailed(url: URL(fileURLWithPath: "Shot.png"), underlying: Underlying())
        #expect(!error.userMessage.contains("Shot.png"))
        #expect(error.alertDetail?.contains("Shot.png") == true)
        #expect(error.alertDetail?.contains("disk full") == true)
    }

    @Test func logDescriptionCarriesTheUnderlyingError() {
        let error = AppError.captureFailed(underlying: Underlying())
        #expect(error.logDescription.contains("disk full"))
    }

    @Test func permissionDeniedRoutesToOnboardingNotAnAlert() {
        #expect(AppError.permissionDenied.isPermissionProblem)
        #expect(!AppError.encodeFailed.isPermissionProblem)
    }

    @Test(arguments: [
        (CaptureError.permissionDenied, "permissionDenied"),
        (.noDisplays, "noDisplays"),
        (.displayNotFound(7), "displayNotFound"),
        (.timedOut, "captureTimedOut"),
        (.captureFailed("boom"), "captureFailed"),
    ])
    func mapsCaptureErrors(source: CaptureError, expected: String) {
        #expect(AppError(source).caseName == expected)
    }

    @Test func mapsFlattenAndEncodeErrors() {
        #expect(AppError(FlattenError.emptySelection).caseName == "emptySelection")
        #expect(AppError(FlattenError.contextCreationFailed).caseName == "encodeFailed")
        #expect(AppError(EncodeError.finalizeFailed).caseName == "encodeFailed")
    }

    @Test func wrapsArbitraryErrorsWithAFallback() {
        #expect(AppError.wrapping(CaptureError.timedOut, fallback: { .captureFailed(underlying: $0) }).caseName == "captureTimedOut")
        #expect(AppError.wrapping(AppError.printFailed, fallback: { .captureFailed(underlying: $0) }).caseName == "printFailed")
        #expect(AppError.wrapping(Underlying(), fallback: { .captureFailed(underlying: $0) }).caseName == "captureFailed")
    }
}
