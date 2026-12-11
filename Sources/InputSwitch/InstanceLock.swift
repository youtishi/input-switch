import Foundation
import Darwin
import InputSwitchCore

/// Advisory process lifetime lock. Never unlink: another process may still hold its inode.
final class InstanceLock {
    private var fd: Int32 = -1
    init(url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let file = open(url.path, O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC, S_IRUSR | S_IWUSR)
        guard file >= 0 else { throw NativeCapsMapping.Failure.verificationFailed }
        guard flock(file, LOCK_EX | LOCK_NB) == 0 else {
            close(file)
            throw NativeCapsMapping.Failure.conflict
        }
        fd = file
    }
    deinit { if fd >= 0 { flock(fd, LOCK_UN); close(fd) } }
}
