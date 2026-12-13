/// Session phases of `CaptureCoordinator` (plan §3.8): idle → capturing → editing → exporting → idle.
/// The editor state lives beside the phase (`CaptureCoordinator.state`), present only while editing.
enum CapturePhase: Equatable, Sendable {
    case idle
    case capturing
    case editing
    case exporting
}
