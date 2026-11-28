import Foundation

/// Maps the keyboard's mic (dictation) key to F19 so pressing it reaches FluidVoice
/// instead of macOS offering its own dictation. hidutil mappings live in the HID event
/// system and are lost on restart, so FluidVoice re-applies this one at every launch.
///
/// The entry is deliberately left in place when FluidVoice quits: removing it would bring
/// back the macOS dictation prompt, and a crash could never clean up anyway. Turning the
/// setting off is the only path that removes it.
enum MicKeyRemap {
    /// Consumer page 0x0C, usage 0xCF: the Voice Command (mic) key.
    static let sourceUsage: UInt64 = 0xC0000_00CF
    /// Keyboard page 0x07, usage 0x6E: F19.
    static let destinationUsage: UInt64 = 0x7_0000_006E

    static let sourceKey = "HIDKeyboardModifierMappingSrc"
    static let destinationKey = "HIDKeyboardModifierMappingDst"

    struct Mapping: Equatable {
        var source: UInt64
        var destination: UInt64
    }

    static let entry = Mapping(source: sourceUsage, destination: destinationUsage)

    /// `hidutil property --set` replaces the whole list, so callers must merge: keep every
    /// other entry, and replace any existing mapping of the mic key (one source maps once).
    static func applying(to existing: [Mapping]) -> [Mapping] {
        existing.filter { $0.source != self.sourceUsage } + [self.entry]
    }

    /// Removes only this exact pair; a mic-key mapping someone else set to another key stays.
    static func removing(from existing: [Mapping]) -> [Mapping] {
        existing.filter { $0 != self.entry }
    }

    /// Parses `hidutil property --get UserKeyMapping` output: an old-style plist array,
    /// or `(null)` when no mapping is set.
    static func parse(hidutilOutput output: String) throws -> [Mapping] {
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == "(null)" { return [] }
        guard let data = trimmed.data(using: .utf8),
              let array = try PropertyListSerialization.propertyList(from: data, format: nil) as? [[String: Any]]
        else {
            throw MicKeyRemapError.unreadableMappings(trimmed)
        }
        return try array.map { dictionary in
            guard let source = Self.unsigned(dictionary[self.sourceKey]),
                  let destination = Self.unsigned(dictionary[self.destinationKey])
            else {
                throw MicKeyRemapError.unreadableMappings(trimmed)
            }
            return Mapping(source: source, destination: destination)
        }
    }

    /// JSON for `hidutil property --set`. Decimal numbers, since strict JSON has no hex.
    static func setArgument(for mappings: [Mapping]) -> String {
        let items = mappings.map { "{\"\(self.sourceKey)\":\($0.source),\"\(self.destinationKey)\":\($0.destination)}" }
        return "{\"UserKeyMapping\":[\(items.joined(separator: ","))]}"
    }

    private static func unsigned(_ value: Any?) -> UInt64? {
        // Old-style plists carry numbers as strings; NSNumber covers other decoders.
        if let number = value as? NSNumber { return number.uint64Value }
        if let string = value as? String { return UInt64(string) }
        return nil
    }
}

enum MicKeyRemapError: LocalizedError, Equatable {
    case unreadableMappings(String)
    case hidutilFailed(status: Int32, output: String)
    case notApplied

    var errorDescription: String? {
        switch self {
        case .unreadableMappings:
            return "Couldn't read the current key remaps from hidutil."
        case let .hidutilFailed(status, output):
            let detail = output.trimmingCharacters(in: .whitespacesAndNewlines)
            return "hidutil failed (exit \(status))\(detail.isEmpty ? "" : ": \(detail)")."
        case .notApplied:
            return "hidutil accepted the remap, but it isn't active."
        }
    }
}

/// The seam between the merge rules and the HID system, so tests never touch real remaps.
protocol KeyMappingStore {
    func read() throws -> [MicKeyRemap.Mapping]
    func write(_ mappings: [MicKeyRemap.Mapping]) throws
}

struct HIDUtilKeyMappingStore: KeyMappingStore {
    private static let hidutil = URL(fileURLWithPath: "/usr/bin/hidutil")

    func read() throws -> [MicKeyRemap.Mapping] {
        try MicKeyRemap.parse(hidutilOutput: self.run(["property", "--get", "UserKeyMapping"]))
    }

    func write(_ mappings: [MicKeyRemap.Mapping]) throws {
        _ = try self.run(["property", "--set", MicKeyRemap.setArgument(for: mappings)])
    }

    private func run(_ arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = Self.hidutil
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let output = String(decoding: data, as: UTF8.self)
        guard process.terminationStatus == 0 else {
            throw MicKeyRemapError.hidutilFailed(status: process.terminationStatus, output: output)
        }
        return output
    }
}

final class MicKeyRemapService: @unchecked Sendable {
    static let shared = MicKeyRemapService(store: HIDUtilKeyMappingStore())

    private let store: KeyMappingStore
    // Read-merge-write must not interleave when the setting is toggled quickly.
    private let queue = DispatchQueue(label: "com.fluidvoice.mic-key-remap")

    init(store: KeyMappingStore) {
        self.store = store
    }

    /// Applies or removes the entry, then reads back to confirm the result.
    func sync(enabled: Bool) throws {
        try self.queue.sync {
            let existing = try self.store.read()
            let desired = enabled ? MicKeyRemap.applying(to: existing) : MicKeyRemap.removing(from: existing)
            guard desired != existing else { return }
            try self.store.write(desired)
            let confirmed = try self.store.read()
            if enabled, !confirmed.contains(MicKeyRemap.entry) {
                throw MicKeyRemapError.notApplied
            }
        }
    }

    func syncInBackground(enabled: Bool, completion: @escaping @MainActor (Error?) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            let failure: Error?
            do {
                try self.sync(enabled: enabled)
                failure = nil
            } catch {
                failure = error
            }
            Task { @MainActor in completion(failure) }
        }
    }
}
