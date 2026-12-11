import Foundation

public struct HIDMappingSnapshot: Equatable {
    public let registryID: String
    public let mappings: [HIDKeyMapping]
    public init(registryID: String, mappings: [HIDKeyMapping]) { self.registryID = registryID; self.mappings = mappings }
}

public enum HIDPropertyParser {
    public static func parse(_ output: String) throws -> HIDMappingSnapshot {
        let regex = try NSRegularExpression(pattern: "(?m)^([0-9a-fA-F]+)[ \\t]+UserKeyMapping[ \\t]+")
        let ns = output as NSString
        let rows = regex.matches(in: output, range: NSRange(location: 0, length: ns.length))
        guard rows.count == 1, let row = rows.first else { throw NativeCapsMapping.Failure.ambiguousDevice }
        let registryID = ns.substring(with: row.range(at: 1)).lowercased()
        let value = ns.substring(from: NSMaxRange(row.range)).trimmingCharacters(in: .whitespacesAndNewlines)
        if value == "(null)" { return HIDMappingSnapshot(registryID: registryID, mappings: []) }
        guard let array = try PropertyListSerialization.propertyList(from: Data(value.utf8), format: nil) as? [[String: Any]] else {
            throw NativeCapsMapping.Failure.malformedOutput
        }
        let mappings: [HIDKeyMapping] = try array.map { item in
            let src = "HIDKeyboardModifierMappingSrc", dst = "HIDKeyboardModifierMappingDst"
            guard Set(item.keys) == Set([src, dst]),
                  let source = UInt64(String(describing: item[src]!)),
                  let destination = UInt64(String(describing: item[dst]!)) else {
                throw NativeCapsMapping.Failure.malformedOutput
            }
            return HIDKeyMapping(source: source, destination: destination)
        }
        guard Set(mappings.map(\.source)).count == mappings.count else { throw NativeCapsMapping.Failure.conflict }
        return HIDMappingSnapshot(registryID: registryID, mappings: mappings)
    }
}
