import ServiceManagement

/// Thin wrapper around SMAppService for a "launch at login" toggle.
enum LoginItemManager {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// Returns the failure instead of swallowing it: registration can be
    /// refused (for example when the user has denied the app in Login Items),
    /// and a checkbox that stays checked after a failed write is lying about
    /// what the system will actually do.
    @discardableResult
    static func setEnabled(_ enabled: Bool) -> Result<Void, Error> {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            return .success(())
        } catch {
            return .failure(error)
        }
    }
}
