#if os(macOS)
import Foundation
import DemoKit

/// A booted simulator ready for a run.
public struct Simulator: Sendable {

    /// The simulator's identifier.
    public let udid: String

    /// The simulator's name.
    public let name: String

    /// Finds an available simulator by name, in the given runtime (the newest when `nil`).
    ///
    /// - Parameter name: The simulator's name ("iPhone 17 Pro Max").
    /// - Parameter runtime: The runtime ("iOS 27.2"), the newest holding the name when `nil`.
    public static func find(name: String, runtime: String?) throws -> Simulator {
        let json = try Shell.simctl(["list", "devices", "available", "-j"])
        let list = try JSONDecoder().decode(DeviceList.self, from: Data(json.utf8))

        // Runtime identifiers read "com.apple.CoreSimulator.SimRuntime.iOS-27-2".
        let wanted = runtime.map { "SimRuntime." + $0.replacingOccurrences(of: " ", with: "-").replacingOccurrences(of: ".", with: "-") }
        let candidates = list.devices
            .filter { wanted == nil || $0.key.hasSuffix(wanted!) }
            .sorted { $0.key > $1.key }
            .flatMap(\.value)
            .filter { $0.name == name && $0.isAvailable }
        guard let device = candidates.first else {
            throw OrchestrationError.simulatorNotFound(name: name, runtime: runtime)
        }
        return Simulator(udid: device.udid, name: device.name)
    }

    /// Boots the simulator and waits until it is usable.
    public func boot() throws {
        // Already booted is fine.
        _ = try? Shell.simctl(["boot", udid])
        try Shell.simctl(["bootstatus", udid, "-b"])
    }

    /// Sets the interface appearance.
    public func set(appearance: DemoAppearance) throws {
        try Shell.simctl(["ui", udid, "appearance", appearance.rawValue])
    }

    /// Applies a status bar override.
    public func set(statusBar: StatusBarOverride) throws {
        try Shell.simctl(["status_bar", udid] + statusBar.simctlArguments)
    }

    /// Removes any status bar override.
    public func clearStatusBar() {
        _ = try? Shell.simctl(["status_bar", udid] + StatusBarOverride.simctlClearArguments)
    }

    private struct DeviceList: Decodable {
        let devices: [String: [Device]]
    }

    private struct Device: Decodable {
        public let udid: String
        public let name: String
        let isAvailable: Bool
    }
}

/// What stops a run.
public enum OrchestrationError: Error, CustomStringConvertible {
    /// No available simulator carries the name on the runtime.
    case simulatorNotFound(name: String, runtime: String?)
    /// No .xctestrun came out of the build.
    case testRunNotFound(scheme: String)
    /// An option the command line doesn't know.
    case unknownOption(String)

    public var description: String {
        switch self {
            case .simulatorNotFound(let name, let runtime):
                "No available simulator named \"\(name)\"\(runtime.map { " on \($0)" } ?? ""). See `xcrun simctl list devices available`."
            case .testRunNotFound(let scheme):
                "No .xctestrun produced for the scheme \"\(scheme)\": see the xcodebuild output above."
            case .unknownOption(let option):
                "Unknown option \(option). See --help."
        }
    }
}
#endif
