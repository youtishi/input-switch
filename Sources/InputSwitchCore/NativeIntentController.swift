import Foundation

public protocol NativeIntentStore {
    var desired: Bool { get }
    func save(_ value: Bool) throws
}

/// Saved intent is independent from this process's verified mapping and login-item registration.
public final class NativeIntentController {
    private let session: NativeCapsSession
    private let intent: NativeIntentStore
    public private(set) var blocked = false
    private let binding: KeyboardBinding
    public var isActive: Bool { session.isActive }
    public var desired: Bool { intent.desired }
    public var hasRecovery: Bool { session.hasRecovery }
    public init(session: NativeCapsSession, intent: NativeIntentStore, binding: KeyboardBinding) {
        self.session = session; self.intent = intent; self.binding = binding
    }
    public func enable() throws {
        blocked = false
        try intent.save(true)
        try start()
    }
    public func disable() throws {
        try stopAutomaticMapping()
        try session.restore()
    }
    public func recover(isRegistryPresent: (String) throws -> Bool) throws {
        try stopAutomaticMapping()
        try session.recover(isRegistryPresent: isRegistryPresent)
    }
    private func stopAutomaticMapping() throws {
        blocked = true
        try intent.save(false) // durable OFF before any rollback, even if rollback fails.
    }
    public func quit() throws { try session.restore() }
    public func start() throws {
        guard intent.desired && !session.isActive else { return }
        do { try session.enable(binding: binding) }
        catch NativeCapsMapping.Failure.deviceMissing { throw NativeCapsMapping.Failure.deviceMissing }
        catch { blocked = true; throw error }
    }
    public func deviceChanged(isRegistryPresent: (String) throws -> Bool) throws {
        guard intent.desired && !blocked else { return }
        do { try session.reconcile(binding: binding, isRegistryPresent: isRegistryPresent) }
        catch NativeCapsMapping.Failure.deviceMissing { throw NativeCapsMapping.Failure.deviceMissing }
        catch { blocked = true; throw error }
    }
}
