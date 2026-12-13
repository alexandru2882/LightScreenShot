import AppKit

/// Process entry point: an accessory app (no Dock icon, plan D3) driven by `AppDelegate`.
@main
enum AppMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate(environment: .live(options: .current))
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        // NSApplication holds its delegate weakly; keep it alive for the whole run loop.
        withExtendedLifetime(delegate) { app.run() }
    }
}
