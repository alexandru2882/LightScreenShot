import CoreGraphics
import Foundation

/// Ordered annotations of one capture session, bottom to top (plan §4.7).
public struct AnnotationDocument: Equatable, Sendable {
    public let items: [Annotation]

    public static let empty = AnnotationDocument(items: [])

    public init(items: [Annotation]) {
        self.items = items
    }

    /// A new document with `annotation` on top.
    public func appending(_ annotation: Annotation) -> AnnotationDocument {
        AnnotationDocument(items: items + [annotation])
    }

    /// A new document where the item with `id` is replaced in place; unchanged when `id` is absent.
    public func replacing(_ id: UUID, with annotation: Annotation) -> AnnotationDocument {
        AnnotationDocument(items: items.map { $0.id == id ? annotation : $0 })
    }

    /// Only the annotations drawn on `displayID` (export uses the selection's display, plan §3.8).
    public func filtered(displayID: CGDirectDisplayID) -> AnnotationDocument {
        AnnotationDocument(items: items.filter { $0.displayID == displayID })
    }
}
