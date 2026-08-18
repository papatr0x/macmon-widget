import XCTest
import Foundation

final class AppSettingsTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "AppSettingsTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testDefaultsToMenuBarOnly() {
        let settings = AppSettings(defaults: defaults)
        XCTAssertTrue(settings.showMenuBarItem)
        XCTAssertFalse(settings.showDesktopWindow)
    }

    func testHidingTheWindowRestoresTheMenuBarItem() {
        // The in-window "Hide window" button calls orderOut, which never sends
        // windowWillClose — so the reachability guard has to live on the
        // setting itself, not only in the window delegate.
        let settings = AppSettings(defaults: defaults)
        settings.showDesktopWindow = true
        settings.showMenuBarItem = false
        XCTAssertFalse(settings.showMenuBarItem, "hiding the icon is allowed while the window is up")

        settings.showDesktopWindow = false

        XCTAssertTrue(settings.showMenuBarItem,
                      "with no window left, the menu bar item must come back")
    }

    func testHidingTheMenuBarItemWithNoWindowIsRefused() {
        let settings = AppSettings(defaults: defaults)
        settings.showMenuBarItem = false
        XCTAssertTrue(settings.showMenuBarItem,
                      "the app would otherwise have no surface at all")
    }

    func testKeepingBothSurfacesIsUntouched() {
        let settings = AppSettings(defaults: defaults)
        settings.showDesktopWindow = true
        XCTAssertTrue(settings.showMenuBarItem)
        XCTAssertTrue(settings.showDesktopWindow)
    }

    func testStartingWithBothHiddenRecovers() {
        defaults.set(false, forKey: "showMenuBarItem")
        defaults.set(false, forKey: "showDesktopWindow")

        let settings = AppSettings(defaults: defaults)

        XCTAssertTrue(settings.showMenuBarItem || settings.showDesktopWindow)
    }

    func testSettingsPersist() {
        let settings = AppSettings(defaults: defaults)
        settings.showDesktopWindow = true
        settings.windowAlwaysOnTop = true

        let reloaded = AppSettings(defaults: defaults)

        XCTAssertTrue(reloaded.showDesktopWindow)
        XCTAssertTrue(reloaded.windowAlwaysOnTop)
    }
}
