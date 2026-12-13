import Core
import Observation

/// "Launch at login" for Preferences and onboarding (plan A11, M7, §4.1).
/// Mirrors the live `SMAppService` status; nothing is stored in preferences.
@Observable
final class LoginItemModel {
    static let REQUIRES_APPROVAL_MESSAGE =
        "Allow \(AppIdentity.name) in System Settings › General › Login Items to finish turning this on."
    static let NOT_FOUND_MESSAGE =
        "Launch at login is unavailable for this copy. Install the app in Applications first."

    private(set) var status: LaunchAtLoginStatus
    /// Inline message after a failure or while approval is pending; nil otherwise.
    private(set) var message: String?

    @ObservationIgnored private let service: any LaunchAtLoginControlling
    @ObservationIgnored private let settings: any SystemSettingsOpening

    init(service: any LaunchAtLoginControlling, settings: any SystemSettingsOpening) {
        self.service = service
        self.settings = settings
        self.status = service.status
        self.message = Self.message(for: status)
    }

    /// The toggle's value: on only when the service reports it enabled.
    var isEnabled: Bool { status == .enabled }

    /// Re-reads the live status (changes made in System Settings show up).
    func refresh() {
        status = service.status
        message = Self.message(for: status)
    }

    func setEnabled(_ enabled: Bool) {
        do {
            try service.setEnabled(enabled)
            refresh()
        } catch {
            let appError = AppError.launchAtLoginFailed(underlying: error)
            Log.lifecycle.error("\(appError.logDescription, privacy: .public)")
            status = service.status
            message = appError.userMessage
            return
        }
        if enabled && status == .requiresApproval {
            settings.openLoginItemsSettings()
        }
    }

    private static func message(for status: LaunchAtLoginStatus) -> String? {
        switch status {
        case .requiresApproval: REQUIRES_APPROVAL_MESSAGE
        case .notFound: NOT_FOUND_MESSAGE
        case .enabled, .notRegistered: nil
        }
    }
}
