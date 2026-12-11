import Foundation
import InputSwitchCore

final class HidutilMappingBackend: HIDMappingBackend {
    typealias Runner = ([String]) throws -> String
    private let run: Runner
    init(run: @escaping Runner = HidutilMappingBackend.execute) { self.run = run }
    func read(binding: KeyboardBinding) throws -> HIDMappingSnapshot {
        let global = try run(["property", "--get", "UserKeyMapping"]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard global == "(null)" || global.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\t", with: "") == "()" else {
            throw NativeCapsMapping.Failure.conflict
        }
        return try HIDPropertyParser.parse(run(["property", "--matching", binding.matchingJSON, "--get", "UserKeyMapping"]))
    }
    func write(binding: KeyboardBinding, mappings: [HIDKeyMapping]) throws {
        let entries = mappings.map { ["HIDKeyboardModifierMappingSrc": $0.source, "HIDKeyboardModifierMappingDst": $0.destination] }
        let data = try JSONSerialization.data(withJSONObject: ["UserKeyMapping": entries], options: .sortedKeys)
        guard let json = String(data: data, encoding: .utf8) else { throw NativeCapsMapping.Failure.malformedOutput }
        _ = try run(["property", "--matching", binding.matchingJSON, "--set", json])
    }
    static func execute(_ arguments: [String]) throws -> String {
        let process = Process(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/hidutil")
        process.arguments = arguments
        process.standardOutput = output; process.standardError = output
        try process.run()
        let timeout = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 5, execute: timeout)
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit(); timeout.cancel()
        guard process.terminationStatus == 0, let text = String(data: data, encoding: .utf8) else {
            throw NativeCapsMapping.Failure.verificationFailed
        }
        return text
    }
}
