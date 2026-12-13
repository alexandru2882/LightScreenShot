import Core
import KeyboardShortcuts
import SwiftUI

/// The Preferences form (plan §4.1, C9–C14, C18). Pure view shell over `PreferencesModel`,
/// covered by UI tests. One of the two files allowed to import KeyboardShortcuts (D1).
struct PreferencesView: View {
    private static let WIDTH: CGFloat = 440
    /// A grouped `Form` scrolls and reports no ideal height, so the window needs one.
    private static let HEIGHT: CGFloat = 470
    private static let QUALITY_STEP = 0.05

    @Bindable var model: PreferencesModel

    var body: some View {
        Form {
            Section("Capture") { shortcutRow }
            Section("Output") { outputRows }
            Section("General") { generalRows }
        }
        .formStyle(.grouped)
        .frame(width: Self.WIDTH, height: Self.HEIGHT)
        // Library alerts are replaced by inline messages from the model (C7).
        .keyboardShortcutsConflictPolicy(.allowAll)
    }

    @ViewBuilder private var shortcutRow: some View {
        KeyboardShortcuts.Recorder("Capture shortcut", name: .captureScreenshot) { _ in
            model.shortcutRecorded()
        }
        .accessibilityIdentifier(ShellAccessibilityID.shortcutRecorder)
        if let message = model.shortcutMessage {
            Label(message, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.orange)
                .font(.callout)
                .accessibilityIdentifier(ShellAccessibilityID.shortcutMessage)
        }
    }

    @ViewBuilder private var outputRows: some View {
        Picker("Image format", selection: $model.imageFormat) {
            Text("PNG").tag(StoredImageFormat.png)
            Text("JPEG").tag(StoredImageFormat.jpeg)
        }
        .accessibilityIdentifier(ShellAccessibilityID.imageFormat)
        LabeledContent("JPEG quality") {
            Slider(value: $model.jpegQuality, in: PreferenceDefaults.JPEG_QUALITY_RANGE, step: Self.QUALITY_STEP)
                .disabled(!model.isJPEGQualityEnabled)
                .accessibilityIdentifier(ShellAccessibilityID.jpegQuality)
        }
        Toggle("Save at 1x (downscale Retina)", isOn: $model.saveAt1x)
            .accessibilityIdentifier(ShellAccessibilityID.saveAt1x)
        Toggle("Show Share button", isOn: $model.showShareButton)
            .accessibilityIdentifier(ShellAccessibilityID.showShareButton)
    }

    @ViewBuilder private var generalRows: some View {
        Toggle("Launch at login", isOn: Binding(
            get: { model.loginItem.isEnabled },
            set: { model.loginItem.setEnabled($0) }))
            .accessibilityIdentifier(ShellAccessibilityID.launchAtLogin)
        if let message = model.loginItem.message {
            Text(message).font(.callout).foregroundStyle(.secondary)
                .accessibilityIdentifier(ShellAccessibilityID.loginItemMessage)
        }
        LabeledContent("Screen Recording") {
            HStack {
                Text(model.isScreenRecordingGranted ? "Allowed" : "Not allowed")
                    .accessibilityIdentifier(ShellAccessibilityID.screenRecordingStatus)
                Button("Open System Settings") { model.openScreenRecordingSettings() }
                    .accessibilityIdentifier(ShellAccessibilityID.openScreenRecordingSettings)
            }
        }
    }
}
