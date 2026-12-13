import SwiftUI

/// About window content (plan §2.4, §4.1): name, copyright, version and build, licences.
/// Plain text only, no links (NR-9). Pure view shell, covered by UI tests.
struct AboutView: View {
    private static let ICON_SIZE: CGFloat = 64
    private static let LICENCE_HEIGHT: CGFloat = 160
    private static let SPACING: CGFloat = 8
    private static let PADDING: CGFloat = 20
    private static let WIDTH: CGFloat = 380

    let info: AboutInfo

    var body: some View {
        VStack(spacing: Self.SPACING) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: Self.ICON_SIZE, height: Self.ICON_SIZE)
                .accessibilityHidden(true)
            Text(info.name).font(.title2.bold()).accessibilityIdentifier(ShellAccessibilityID.aboutName)
            Text(info.versionLine).foregroundStyle(.secondary).accessibilityIdentifier(ShellAccessibilityID.aboutVersion)
            Text(info.copyright).font(.caption).accessibilityIdentifier(ShellAccessibilityID.aboutCopyright)
            Text(AboutInfo.PRIVACY_LINE).font(.callout).accessibilityIdentifier(ShellAccessibilityID.aboutPrivacy)
            Divider()
            licences
        }
        .padding(Self.PADDING)
        .frame(width: Self.WIDTH)
    }

    private var licences: some View {
        VStack(alignment: .leading, spacing: Self.SPACING) {
            Text("Acknowledgements").font(.headline)
            ScrollView {
                VStack(alignment: .leading, spacing: Self.SPACING) {
                    ForEach(Acknowledgements.all) { notice in
                        Text("\(notice.component) — \(notice.license)").font(.subheadline.bold())
                        Text(notice.text).font(.caption).textSelection(.enabled)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: Self.LICENCE_HEIGHT)
            .accessibilityIdentifier(ShellAccessibilityID.aboutLicences)
        }
    }
}
