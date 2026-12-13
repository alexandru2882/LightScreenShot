import SwiftUI

/// The onboarding window (plan §4.1, §3.10): 1) why Screen Recording is needed, 2) Grant
/// Access / Open System Settings, 3) Quit & Reopen, 4) start at login, 5) the current hotkey.
/// Pure view shell over `OnboardingModel`, covered by UI tests.
struct OnboardingView: View {
    private static let WIDTH: CGFloat = 480
    private static let SPACING: CGFloat = 14
    private static let PADDING: CGFloat = 24

    @Bindable var model: OnboardingModel

    var body: some View {
        VStack(alignment: .leading, spacing: Self.SPACING) {
            Text("Welcome to \(AppIdentity.name)").font(.title2.bold())
            permissionStep
            Divider()
            loginItemStep
            Divider()
            hotkeyStep
            HStack {
                Spacer()
                Button("Done") { model.perform(.done) }
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier(ShellAccessibilityID.onboardingDone)
            }
        }
        .padding(Self.PADDING)
        .frame(width: Self.WIDTH)
    }

    private var permissionStep: some View {
        VStack(alignment: .leading, spacing: Self.SPACING / 2) {
            Label("Screen Recording", systemImage: "rectangle.dashed.badge.record").font(.headline)
            Text(permissionText).fixedSize(horizontal: false, vertical: true)
            HStack {
                ForEach(model.actions.filter { $0 != .done }, id: \.self) { action in
                    actionButton(action)
                }
            }
            Text("macOS 15 and later may ask you again from time to time to confirm screen recording.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(ShellAccessibilityID.onboardingPermissionStep)
    }

    private var permissionText: String {
        switch model.permissionStep {
        case .notRequested:
            "\(AppIdentity.name) needs Screen Recording access to capture the screen. Images stay on this Mac."
        case .awaitingGrant:
            "Turn on \(AppIdentity.name) in System Settings › Privacy & Security › Screen & System Audio Recording, then quit and reopen."
        case .granted:
            "Screen Recording access is allowed."
        }
    }

    private func actionButton(_ action: OnboardingAction) -> some View {
        let (title, id) = switch action {
        case .grantAccess: ("Grant Access…", ShellAccessibilityID.onboardingGrantAccess)
        case .openSystemSettings: ("Open System Settings", ShellAccessibilityID.onboardingOpenSettings)
        case .quitAndReopen: ("Quit & Reopen", ShellAccessibilityID.onboardingQuitAndReopen)
        case .done: ("Done", ShellAccessibilityID.onboardingDone)
        }
        return Button(title) { model.perform(action) }.accessibilityIdentifier(id)
    }

    private var loginItemStep: some View {
        VStack(alignment: .leading, spacing: Self.SPACING / 2) {
            Toggle("Start \(AppIdentity.name) at login", isOn: $model.startAtLogin)
                .accessibilityIdentifier(ShellAccessibilityID.onboardingStartAtLogin)
            if model.showsInstallHint {
                Label("This copy is not in an Applications folder. Install the app first so the login item points to it.",
                      systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(.orange)
                    .accessibilityIdentifier(ShellAccessibilityID.onboardingInstallHint)
            }
            if let message = model.loginItem.message {
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(ShellAccessibilityID.onboardingLoginItemStep)
    }

    private var hotkeyStep: some View {
        LabeledContent("Capture shortcut") {
            Text(model.hotkeyDescription).font(.body.monospaced())
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(ShellAccessibilityID.onboardingHotkeyStep)
    }
}
