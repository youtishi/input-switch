import Foundation

public final class SettingsStore: NativeIntentStore {
    private struct State: Codable { var desired = false; var binding: KeyboardBinding? }
    private let url: URL
    private var state: State
    public var desired: Bool { state.desired }
    public var binding: KeyboardBinding? { state.binding }
    public init(url: URL) throws {
        self.url = url
        state = FileManager.default.fileExists(atPath: url.path) ? try JSONDecoder().decode(State.self, from: Data(contentsOf: url)) : State()
    }
    public func save(_ value: Bool) throws {
        var next = state; next.desired = value
        try persist(next)
    }
    public func select(_ binding: KeyboardBinding) throws {
        guard !desired else { throw NativeCapsMapping.Failure.conflict }
        var next = state; next.binding = binding
        try persist(next)
    }
    private func persist(_ next: State) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(next).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        state = next
    }
}
