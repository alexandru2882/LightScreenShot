import AppKit
import Core
import Foundation
import Testing
import UniformTypeIdentifiers
@testable import ScreenshotApp

/// The real save panel's configuration and its PNG/JPEG accessory (plan §4.9.6, I3).
@Suite("SavePanelConfiguration")
struct SavePanelConfigurationTests {
    @Test(arguments: [
        ("Screenshot at Nov 14 22-13-20.png", StoredImageFormat.jpeg, "Screenshot at Nov 14 22-13-20.jpg"),
        ("Screenshot at Nov 14 22-13-20.jpg", .png, "Screenshot at Nov 14 22-13-20.png"),
        ("shot", .png, "shot.png"),
        ("my.file.name.jpg", .jpeg, "my.file.name.jpg"),
        ("", .png, ""),
    ])
    func renamesTheExtension(name: String, kind: StoredImageFormat, expected: String) {
        #expect(SavePanelConfiguration.name(name, withExtensionFor: kind) == expected)
    }

    @Test func configuresNameTypesAndFolderCreation() {
        let panel = NSSavePanel()

        SavePanelConfiguration.apply(to: panel, suggestedName: "Screenshot at X.png", kind: .png)

        #expect(panel.nameFieldStringValue == "Screenshot at X.png")
        #expect(panel.allowedContentTypes == [UTType.png])
        #expect(panel.canCreateDirectories)
        #expect(panel.identifier == SavePanelConfiguration.PANEL_IDENTIFIER)
    }

    @Test func accessorySwitchesFormatForThisSave() throws {
        let panel = NSSavePanel()
        SavePanelConfiguration.apply(to: panel, suggestedName: "Screenshot at X.png", kind: .png)
        let accessory = SaveFormatAccessory(panel: panel, kind: .png)

        accessory.select(.jpeg)

        #expect(accessory.kind == .jpeg)
        #expect(panel.allowedContentTypes == [UTType.jpeg])
        #expect(panel.nameFieldStringValue == "Screenshot at X.jpg")
        #expect(accessory.popUp.indexOfSelectedItem == StoredImageFormat.allCases.firstIndex(of: .jpeg))
    }

    @Test func choosingInThePopUpUpdatesThePanel() throws {
        let panel = NSSavePanel()
        SavePanelConfiguration.apply(to: panel, suggestedName: "Screenshot at X.jpg", kind: .jpeg)
        let accessory = SaveFormatAccessory(panel: panel, kind: .jpeg)
        let pngIndex = try #require(StoredImageFormat.allCases.firstIndex(of: .png))

        accessory.popUp.selectItem(at: pngIndex)
        accessory.popUp.sendAction(accessory.popUp.action, to: accessory.popUp.target)

        #expect(accessory.kind == .png)
        #expect(panel.nameFieldStringValue == "Screenshot at X.png")
        #expect(accessory.view.frame.width > 0)
    }
}
