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

    func testFirstRunShowsTheWindowAndNoMenuBarItem() {
        let settings = AppSettings(defaults: defaults)
        XCTAssertTrue(settings.showDesktopWindow)
        XCTAssertFalse(settings.showMenuBarItem)
    }

    func testFirstRunPersistsNothingSoTheDefaultsStayOverridable() {
        _ = AppSettings(defaults: defaults)

        // Registered defaults must stay in the registration domain: writing
        // them on launch would make "the user never chose" indistinguishable
        // from "the user chose exactly this", freezing any future change of
        // the first-run defaults for existing installs. Checked against the
        // persistent domain, since object(forKey:) searches the registration
        // domain too and would report a registered default as present.
        let persisted = defaults.persistentDomain(forName: suiteName) ?? [:]
        XCTAssertNil(persisted["showMenuBarItem"])
        XCTAssertNil(persisted["showDesktopWindow"])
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
        // Closing the window is what brings the menu bar item back, leaving it
        // as the only surface — which then can't be hidden in turn.
        settings.showDesktopWindow = false
        XCTAssertTrue(settings.showMenuBarItem)

        settings.showMenuBarItem = false

        XCTAssertTrue(settings.showMenuBarItem,
                      "the app would otherwise have no surface at all")
    }

    func testKeepingBothSurfacesIsUntouched() {
        let settings = AppSettings(defaults: defaults)
        settings.showMenuBarItem = true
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
        settings.showMenuBarItem = true
        settings.windowAlwaysOnTop = true

        let reloaded = AppSettings(defaults: defaults)

        XCTAssertTrue(reloaded.showMenuBarItem)
        XCTAssertTrue(reloaded.windowAlwaysOnTop)
    }

    func testChoosingMenuBarOnlySurvivesRelaunch() {
        // The inverse of the first-run defaults, so this fails if a relaunch
        // ever falls back to them instead of loading what the user picked.
        let settings = AppSettings(defaults: defaults)
        settings.showMenuBarItem = true
        settings.showDesktopWindow = false

        let reloaded = AppSettings(defaults: defaults)

        XCTAssertTrue(reloaded.showMenuBarItem)
        XCTAssertFalse(reloaded.showDesktopWindow)
    }
}
