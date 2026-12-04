import Foundation
import DemoKit
#if canImport(UIKit)
import UIKit
#endif

/// The device a screenshot run is on, as the runner sees it from inside the simulator.
public struct ScreenshotDevice: Hashable, Sendable {

    /// The simulator's name ("iPad Pro 13-inch (M5)"), from `SIMULATOR_DEVICE_NAME`.
    public var name: String

    /// The model identifier ("iPad16,5"), from `SIMULATOR_MODEL_IDENTIFIER`, empty when unknown.
    public var modelIdentifier: String

    /// The device family.
    public var family: DeviceFamilies

    /// Creates a device.
    ///
    /// - Parameter name: The simulator's name.
    /// - Parameter modelIdentifier: The model identifier.
    /// - Parameter family: The device family.
    public init(name: String, modelIdentifier: String = "", family: DeviceFamilies) {
        self.name = name
        self.modelIdentifier = modelIdentifier
        self.family = family
    }

    /// The device the process runs on.
    ///
    /// - Parameter processInfo: The process to read the simulator's environment from.
    @MainActor
    public static func current(processInfo: ProcessInfo = .processInfo) -> ScreenshotDevice {
        let environment = processInfo.environment
        let name = environment["SIMULATOR_DEVICE_NAME"] ?? defaultName
        let modelIdentifier = environment["SIMULATOR_MODEL_IDENTIFIER"] ?? ""
        return ScreenshotDevice(name: name, modelIdentifier: modelIdentifier, family: currentFamily)
    }

    /// The name as a file name part ("ipad-pro-13-inch-m5").
    public var slug: String {
        ScreenshotNaming.slug(name)
    }

    @MainActor
    private static var defaultName: String {
        #if canImport(UIKit) && !os(watchOS)
        UIDevice.current.name
        #else
        processName
        #endif
    }

    private static var processName: String {
        ProcessInfo.processInfo.hostName
    }

    @MainActor
    private static var currentFamily: DeviceFamilies {
        #if canImport(UIKit) && !os(watchOS)
        switch UIDevice.current.userInterfaceIdiom {
            case .pad: .pad
            case .mac: .mac
            default: .phone
        }
        #elseif os(macOS)
        .mac
        #else
        .phone
        #endif
    }
}
