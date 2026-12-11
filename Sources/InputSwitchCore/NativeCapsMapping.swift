import Foundation

public struct HIDKeyMapping: Codable, Equatable {
    public let source: UInt64
    public let destination: UInt64
    public init(source: UInt64, destination: UInt64) { self.source = source; self.destination = destination }
}

public enum NativeCapsMapping {
    public enum Failure: Error { case deviceMissing, conflict, ambiguousDevice, malformedOutput, pendingRecovery, verificationFailed, changedExternally }
    public static let owned = HIDKeyMapping(source: 30064771129, destination: 30064771181)
    public static func adding(to mappings: [HIDKeyMapping]) throws -> [HIDKeyMapping] {
        guard !mappings.contains(where: { $0.source == owned.source || $0.source == owned.destination || $0.destination == owned.destination }),
              Set(mappings.map(\.source)).count == mappings.count else { throw Failure.conflict }
        return mappings + [owned]
    }
}

extension NativeCapsMapping.Failure: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .deviceMissing: return "等待已绑定键盘连接。"
        case .conflict: return "已有全局映射或 Caps/F18 映射冲突，拒绝覆盖。"
        case .ambiguousDevice: return "绑定键盘未找到或匹配不唯一，未修改。"
        case .malformedOutput: return "无法可靠解析系统映射，拒绝修改。"
        case .pendingRecovery: return "存在未完成的恢复记录，必须先显式恢复。"
        case .verificationFailed: return "系统命令失败或写后校验不一致，未确认启用；请检查恢复记录。"
        case .changedExternally: return "设备身份或映射已被外部更改，停止操作并保留恢复记录。"
        }
    }
}
