import Core
import ServiceManagement

/// Launch at login over `SMAppService.mainApp` (plan A11, M7). Status is read live, never stored.
/// Thin adapter, excluded from the coverage gate (plan §6.4).
nonisolated struct LaunchAtLoginService: LaunchAtLoginControlling {
    var status: LaunchAtLoginStatus { Self.map(SMAppService.mainApp.status) }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    static func map(_ status: SMAppService.Status) -> LaunchAtLoginStatus {
        switch status {
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        case .notFound: .notFound
        case .notRegistered: .notRegistered
        @unknown default: .notRegistered
        }
    }
}

/// Where the running copy lives: a login item registered from DerivedData or a mounted DMG
/// would point at a stale path (plan §4.1).
nonisolated enum InstallLocation {
    private static let APPLICATIONS = "Applications"
    private static let USERS = "Users"
    /// A home Applications folder: root, "Users", the user name, "Applications".
    private static let HOME_APPLICATIONS_INDEX = 3

    /// True for `/Applications/...` and `~/Applications/...` (including subfolders).
    static func isInApplicationsFolder(_ bundleURL: URL) -> Bool {
        let components = bundleURL.standardizedFileURL.deletingLastPathComponent().pathComponents
        guard components.first == "/" else { return false }
        if components.count > 1 && components[1] == APPLICATIONS { return true }
        return components.count > HOME_APPLICATIONS_INDEX
            && components[1] == USERS
            && components[HOME_APPLICATIONS_INDEX] == APPLICATIONS
    }
}
