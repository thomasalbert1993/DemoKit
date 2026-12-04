import Foundation
import DemoKit

/// Where and how a run writes its captures.
///
/// The host passes the settings through the test runner's environment
/// (`xcodebuild … TEST_RUNNER_SCREENSHOTS_DIR=…`):
///
/// | Variable | Meaning |
/// |---|---|
/// | `SCREENSHOTS_DIR` | The directory the `<locale>/` folders go in; attachments only when unset. |
/// | `SCREENSHOTS_APPEARANCE` | `light` or `dark`: only the shots of that appearance are taken. |
public struct ScreenshotOutput: Sendable {

    /// The directory the `<locale>/` folders go in, `nil` to keep the captures as test
    /// attachments only.
    public var directory: URL?

    /// Keeps only the shots of an appearance, every one when `nil`.
    public var appearanceFilter: DemoAppearance?

    /// The file name of a capture.
    public var fileName: @Sendable (_ locale: DemoLocale, _ device: ScreenshotDevice, _ index: Int, _ shotName: String) -> String

    /// Creates an output.
    ///
    /// - Parameter directory: The directory the `<locale>/` folders go in.
    /// - Parameter appearanceFilter: Keeps only the shots of an appearance.
    /// - Parameter fileName: The file name of a capture, `<device>-<NN>-<shot>.png` by default.
    public init(
        directory: URL? = nil,
        appearanceFilter: DemoAppearance? = nil,
        fileName: @escaping @Sendable (_ locale: DemoLocale, _ device: ScreenshotDevice, _ index: Int, _ shotName: String) -> String = { _, device, index, shotName in
            ScreenshotNaming.fileName(deviceSlug: device.slug, index: index, shotName: shotName)
        }
    ) {
        self.directory = directory
        self.appearanceFilter = appearanceFilter
        self.fileName = fileName
    }

    /// The output the host asked for through the environment.
    ///
    /// - Parameter processInfo: The process to read the environment from.
    public static func fromEnvironment(_ processInfo: ProcessInfo = .processInfo) -> ScreenshotOutput {
        let environment = processInfo.environment
        let directory = environment["SCREENSHOTS_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        let appearance = environment["SCREENSHOTS_APPEARANCE"].flatMap(DemoAppearance.init(rawValue:))
        return ScreenshotOutput(directory: directory, appearanceFilter: appearance)
    }
}
