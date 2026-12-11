import ServiceManagement

enum LoginState: Equatable { case off, enabled, approvalRequired, unavailable }
final class LoginControl {
    private let status: () -> LoginState
    private let register: () throws -> Void
    private let unregister: () throws -> Void
    var state: LoginState { status() }
    init(status: @escaping () -> LoginState, register: @escaping () throws -> Void, unregister: @escaping () throws -> Void) {
        self.status = status; self.register = register; self.unregister = unregister
    }
    func setEnabled(_ enabled: Bool) throws {
        if enabled { try register() } else { try unregister() }
    }
    static func system() -> LoginControl {
        LoginControl(status: {
            switch SMAppService.mainApp.status {
            case .enabled: return .enabled
            case .requiresApproval: return .approvalRequired
            case .notRegistered: return .off
            case .notFound: return .unavailable
            @unknown default: return .unavailable
            }
        }, register: { try SMAppService.mainApp.register() }, unregister: { try SMAppService.mainApp.unregister() })
    }
}
