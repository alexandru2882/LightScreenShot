import AppKit
import ServiceManagement

/// Opens the System Settings panes the app needs (plan §3.10, §4.1).
protocol SystemSettingsOpening: AnyObject {
    /// Privacy & Security › Screen & System Audio Recording.
    func openScreenRecordingSettings()
    /// General › Login Items.
    func openLoginItemsSettings()
}

final class SystemSettingsOpener: SystemSettingsOpening {
    /// Deep link to the Screen Recording privacy pane (not a network URL; allowed by check-offline).
    static let SCREEN_RECORDING_PANE = "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"

    func openScreenRecordingSettings() {
        guard let url = URL(string: Self.SCREEN_RECORDING_PANE) else {
            Log.lifecycle.error("invalid Screen Recording settings link")
            return
        }
        if !NSWorkspace.shared.open(url) {
            Log.lifecycle.error("could not open Screen Recording settings")
        }
    }

    func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
