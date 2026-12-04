import Foundation

/// The simulator's status bar as a screenshot shows it, applied from the host with
/// `xcrun simctl status_bar <udid> override …` before the run.
///
/// The host applies it, so it holds for a whole run on a device, not per shot.
///
/// ```swift
/// var statusBar = StatusBarOverride.appStore   // 9:41, full battery, full signal
/// statusBar.time = "21:30"
/// statusBar.batteryLevel = 80
/// // xcrun simctl status_bar <udid> override --time 21:30 …
/// ```
public struct StatusBarOverride: Hashable, Codable, Sendable {

    /// The battery indicator's state.
    public enum BatteryState: String, Hashable, Codable, Sendable {
        case charged
        case charging
        case discharging
    }

    /// The data network indicator.
    public enum DataNetwork: String, Hashable, Codable, Sendable {
        case hidden = "hide"
        case wifi
        case threeG = "3g"
        case fourG = "4g"
        case lte
        case lteA = "lte-a"
        case ltePlus = "lte+"
        case fiveG = "5g"
        case fiveGPlus = "5g+"
        case fiveGUWB = "5g-uwb"
        case fiveGUC = "5g-uc"
    }

    /// The time, as displayed ("9:41", "21:30").
    public var time: String

    /// The battery level, 0 to 100.
    public var batteryLevel: Int

    /// The battery indicator's state.
    public var batteryState: BatteryState

    /// The Wi-Fi bars, 0 to 3.
    public var wifiBars: Int

    /// The cellular bars, 0 to 4.
    public var cellularBars: Int

    /// The data network indicator.
    public var dataNetwork: DataNetwork

    /// The carrier name; empty hides it, `nil` leaves the simulator's.
    public var operatorName: String?

    /// Creates an override.
    ///
    /// - Parameter time: The time, as displayed.
    /// - Parameter batteryLevel: The battery level, 0 to 100.
    /// - Parameter batteryState: The battery indicator's state.
    /// - Parameter wifiBars: The Wi-Fi bars, 0 to 3.
    /// - Parameter cellularBars: The cellular bars, 0 to 4.
    /// - Parameter dataNetwork: The data network indicator.
    /// - Parameter operatorName: The carrier name; empty hides it, `nil` leaves the simulator's.
    public init(
        time: String = "9:41",
        batteryLevel: Int = 100,
        batteryState: BatteryState = .charged,
        wifiBars: Int = 3,
        cellularBars: Int = 4,
        dataNetwork: DataNetwork = .wifi,
        operatorName: String? = ""
    ) {
        self.time = time
        self.batteryLevel = batteryLevel
        self.batteryState = batteryState
        self.wifiBars = wifiBars
        self.cellularBars = cellularBars
        self.dataNetwork = dataNetwork
        self.operatorName = operatorName
    }

    /// Apple's marketing status bar: 9:41, full battery, full signal, no carrier.
    public static let appStore = StatusBarOverride()

    /// The arguments after `xcrun simctl status_bar <udid>` that apply the override.
    public var simctlArguments: [String] {
        var arguments = [
            "override",
            "--time", time,
            "--dataNetwork", dataNetwork.rawValue,
            "--wifiMode", "active",
            "--wifiBars", String(min(max(wifiBars, 0), 3)),
            "--cellularMode", "active",
            "--cellularBars", String(min(max(cellularBars, 0), 4)),
            "--batteryState", batteryState.rawValue,
            "--batteryLevel", String(min(max(batteryLevel, 0), 100)),
        ]
        if let operatorName {
            arguments += ["--operatorName", operatorName]
        }
        return arguments
    }

    /// The arguments after `xcrun simctl status_bar <udid>` that remove any override.
    public static var simctlClearArguments: [String] {
        ["clear"]
    }
}

/// A simulator a screenshot run targets, with the status bar and the appearance the host
/// sets on it before the run.
public struct ScreenshotDeviceTarget: Hashable, Codable, Sendable {

    /// The simulator's name ("iPhone 17 Pro Max").
    public var simulatorName: String

    /// The runtime to pick the simulator from ("iOS 27.2"), the newest when `nil`.
    public var runtime: String?

    /// The status bar during the run.
    public var statusBar: StatusBarOverride

    /// The appearance during the run.
    public var appearance: DemoAppearance

    /// Creates a target.
    ///
    /// - Parameter simulatorName: The simulator's name.
    /// - Parameter runtime: The runtime to pick the simulator from, the newest when `nil`.
    /// - Parameter statusBar: The status bar during the run.
    /// - Parameter appearance: The appearance during the run.
    public init(simulatorName: String, runtime: String? = nil, statusBar: StatusBarOverride = .appStore, appearance: DemoAppearance = .dark) {
        self.simulatorName = simulatorName
        self.runtime = runtime
        self.statusBar = statusBar
        self.appearance = appearance
    }

    /// The simulator's name as a file name part ("iphone-17-pro-max"), the same the runner
    /// derives on the device.
    public var slug: String {
        ScreenshotNaming.slug(simulatorName)
    }
}

/// How screenshot files are named.
public enum ScreenshotNaming {

    /// A name as a file name part: lowercased, runs of anything but letters and digits
    /// replaced by one hyphen ("iPad Pro 13-inch (M5)" → "ipad-pro-13-inch-m5").
    ///
    /// - Parameter name: The name.
    public static func slug(_ name: String) -> String {
        var slug = ""
        var pendingHyphen = false
        for scalar in name.lowercased().unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar), scalar.isASCII {
                if pendingHyphen, !slug.isEmpty {
                    slug.append("-")
                }
                pendingHyphen = false
                slug.unicodeScalars.append(scalar)
            } else {
                pendingHyphen = true
            }
        }
        return slug
    }

    /// The file name of a shot: `<device>-<NN>-<shot>.png`.
    ///
    /// - Parameter deviceSlug: The device's slug.
    /// - Parameter index: The shot's 1-based index in the plan.
    /// - Parameter shotName: The shot's name.
    public static func fileName(deviceSlug: String, index: Int, shotName: String) -> String {
        let number = index < 10 ? "0\(index)" : "\(index)"
        return "\(deviceSlug)-\(number)-\(shotName).png"
    }
}
