import Foundation

public final class FileMappingJournal: MappingJournal {
    public let url: URL
    public init(url: URL) { self.url = url }
    public func load() throws -> MappingRecoveryRecord? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try JSONDecoder().decode(MappingRecoveryRecord.self, from: Data(contentsOf: url))
    }
    public func create(_ record: MappingRecoveryRecord) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(record).write(to: url, options: .withoutOverwriting)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
    public func remove(_ expected: MappingRecoveryRecord) throws {
        guard try load() == expected else { throw NativeCapsMapping.Failure.changedExternally }
        try FileManager.default.removeItem(at: url)
    }
}
