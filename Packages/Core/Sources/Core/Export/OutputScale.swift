/// Pixel density of exported images (plan §4.9.2, §9 #5).
/// `.native` keeps the capture's pixels; `.oneX` ("Save at 1x") scales to point size.
public enum OutputScale: Equatable, Sendable {
    case native
    case oneX
}
