#if os(macOS)
import Foundation
import ImageIO
import DemoKit

/// Takes an app's App Store screenshots from the host, end to end:
///
/// 1. `xcodebuild build-for-testing` of the screenshots scheme, once, for the first device.
/// 2. For every device: boot, appearance, status bar, `xcodebuild test-without-building` of
///    the UI test bundle with the output directory in the runner's environment.
/// 3. The PNGs' sizes, to check against App Store Connect's.
///
/// ```swift
/// let configuration = ScreenshotOrchestrator.Configuration(
///     project: repository.appendingPathComponent("MyApp.xcodeproj"),
///     scheme: "MyApp - Screenshots",
///     testBundle: "MyAppScreenshots",
///     devices: [.init(simulatorName: "iPhone 17", runtime: "iOS 27.2")],
///     output: repository.appendingPathComponent("fastlane/screenshots")
/// )
/// try ScreenshotOrchestrator(configuration: OrchestratorOptions.apply(CommandLine.arguments.dropFirst(), to: configuration)).run()
/// ```
public struct ScreenshotOrchestrator {

    /// What a run needs: the project, its scheme and bundle, the devices, where the PNGs go.
    public struct Configuration: Sendable {

        /// The `.xcodeproj` (or `.xcworkspace`) to build.
        public var project: URL

        /// The scheme whose test action runs the screenshots bundle.
        public var scheme: String

        /// The UI test bundle's name, for `-only-testing`.
        public var testBundle: String

        /// The simulators to run, in order, each with its status bar and appearance.
        public var devices: [ScreenshotDeviceTarget]

        /// Where the `<locale>/` folders go.
        public var output: URL

        /// Where the result bundles go, `output/.results` by default.
        public var results: URL?

        /// Whether to reuse the last build instead of building.
        public var skipBuild = false

        /// Extra arguments for every `xcodebuild` call — `-skipMacroValidation`, say.
        public var xcodebuildArguments: [String] = ["-skipMacroValidation", "-skipPackagePluginValidation"]

        /// Creates a configuration.
        ///
        /// - Parameter project: The `.xcodeproj` or `.xcworkspace` to build.
        /// - Parameter scheme: The scheme whose test action runs the screenshots bundle.
        /// - Parameter testBundle: The UI test bundle's name.
        /// - Parameter devices: The simulators to run.
        /// - Parameter output: Where the `<locale>/` folders go.
        public init(project: URL, scheme: String, testBundle: String, devices: [ScreenshotDeviceTarget], output: URL) {
            self.project = project
            self.scheme = scheme
            self.testBundle = testBundle
            self.devices = devices
            self.output = output
        }

        /// Whether `project` is a workspace.
        var isWorkspace: Bool { project.pathExtension == "xcworkspace" }
    }

    /// A capture the run produced.
    public struct Capture: Sendable {
        /// The locale folder's name ("fr-FR").
        public let locale: String
        /// The PNG.
        public let file: URL
        /// The pixel size, `nil` when unreadable.
        public let pixelSize: (width: Int, height: Int)?
    }

    /// The configuration.
    public let configuration: Configuration

    /// Where progress is written.
    public var log: @Sendable (String) -> Void = { print($0) }

    /// - Parameter configuration: What the run needs.
    public init(configuration: Configuration) {
        self.configuration = configuration
    }

    /// Runs the screenshots on every device and returns the captures found in the output.
    @discardableResult
    public func run() throws -> [Capture] {
        let results = configuration.results ?? configuration.output.appendingPathComponent(".results", isDirectory: true)
        try FileManager.default.createDirectory(at: results, withIntermediateDirectories: true)

        if !configuration.skipBuild, let first = configuration.devices.first {
            try build(for: first)
        }
        let testRun = try findTestRun()
        log("▸ Test run: \(testRun.lastPathComponent)")

        for device in configuration.devices {
            try run(device: device, testRun: testRun, results: results)
        }
        let captures = captures()
        report(captures)
        return captures
    }


    //---------------
    // MARK: Private
    //---------------

    private var projectArguments: [String] {
        [configuration.isWorkspace ? "-workspace" : "-project", configuration.project.path]
    }

    /// Builds the scheme for testing, for the first device's simulator: a concrete destination
    /// builds the active architecture only (the generic one also links x86_64, which some
    /// binaries lack); the products run on every simulator of the machine.
    private func build(for device: ScreenshotDeviceTarget) throws {
        log("▸ Building \(configuration.scheme) for testing…")
        let simulator = try Simulator.find(name: device.simulatorName, runtime: device.runtime)
        try Shell.xcrun(["xcodebuild", "build-for-testing"] + projectArguments + [
            "-scheme", configuration.scheme,
            "-destination", "platform=iOS Simulator,id=\(simulator.udid)",
            "-quiet",
        ] + configuration.xcodebuildArguments, echo: true)
    }

    /// The newest simulator .xctestrun the scheme produced, in the default DerivedData.
    private func findTestRun() throws -> URL {
        let derivedData = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Developer/Xcode/DerivedData")
        let enumerator = FileManager.default.enumerator(at: derivedData, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])
        var newest: (URL, Date)?
        while let url = enumerator?.nextObject() as? URL {
            // Only the products folders hold them: no need to walk into the build intermediates.
            if ["Intermediates.noindex", "SourcePackages", "Index.noindex"].contains(url.lastPathComponent) {
                enumerator?.skipDescendants()
                continue
            }
            guard url.pathExtension == "xctestrun", url.lastPathComponent.hasPrefix(configuration.scheme), url.lastPathComponent.contains("iphonesimulator") else { continue }
            let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            if newest == nil || date > newest!.1 { newest = (url, date) }
        }
        guard let newest else { throw OrchestrationError.testRunNotFound(scheme: configuration.scheme) }
        return newest.0
    }

    private func run(device: ScreenshotDeviceTarget, testRun: URL, results: URL) throws {
        let simulator = try Simulator.find(name: device.simulatorName, runtime: device.runtime)
        log("▸ \(simulator.name) (\(simulator.udid))")
        try simulator.boot()
        try simulator.set(appearance: device.appearance)
        try simulator.set(statusBar: device.statusBar)
        defer { simulator.clearStatusBar() }

        let resultBundle = results.appendingPathComponent("\(device.slug).xcresult")
        try? FileManager.default.removeItem(at: resultBundle)
        do {
            try Shell.xcrun([
                "xcodebuild", "test-without-building",
                "-xctestrun", testRun.path,
                "-destination", "platform=iOS Simulator,id=\(simulator.udid)",
                "-only-testing:\(configuration.testBundle)",
                "-resultBundlePath", resultBundle.path,
                "-quiet",
            ], environment: [
                "TEST_RUNNER_SCREENSHOTS_DIR": configuration.output.path,
                "TEST_RUNNER_SCREENSHOTS_APPEARANCE": device.appearance.rawValue,
            ], echo: true)
        }
        catch {
            // A failed shot fails the test, the others were still taken: report and go on.
            log("⚠️ \(simulator.name): the test run reported failures — see \(resultBundle.path)")
        }
    }

    /// The PNGs in the output, by locale folder.
    private func captures() -> [Capture] {
        guard let locales = try? FileManager.default.contentsOfDirectory(at: configuration.output, includingPropertiesForKeys: nil) else { return [] }
        return locales
            .filter { $0.hasDirectoryPath && !$0.lastPathComponent.hasPrefix(".") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .flatMap { locale -> [Capture] in
                let files = ((try? FileManager.default.contentsOfDirectory(at: locale, includingPropertiesForKeys: nil)) ?? [])
                    .filter { $0.pathExtension == "png" }
                    .sorted { $0.lastPathComponent < $1.lastPathComponent }
                return files.map { Capture(locale: locale.lastPathComponent, file: $0, pixelSize: Self.pixelSize(of: $0)) }
            }
    }

    private static func pixelSize(of file: URL) -> (width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int else { return nil }
        return (width, height)
    }

    private func report(_ captures: [Capture]) {
        log("\n▸ Screenshots in \(configuration.output.path)")
        for capture in captures {
            let size = capture.pixelSize.map { "\($0.width)×\($0.height)" } ?? "?"
            log("  \(capture.locale)/\(capture.file.lastPathComponent)  \(size)")
        }
    }
}

/// The command line of a screenshots tool, applied over a configuration:
///
/// ```
/// --devices "iPhone 17,iPad Pro 13-inch (M5)"   the simulators to run (default: the configuration's)
/// --runtime "iOS 27.2"                           the runtime the simulators are picked from
/// --time 21:30  --battery 80                     status bar overrides, on every device
/// --appearance light|dark                        the appearance, on every device
/// --output <dir>                                 where the <locale>/ folders go
/// --skip-build                                   reuse the last build
/// --help                                         prints this and exits
/// ```
public enum OrchestratorOptions {

    /// The configuration with the arguments applied. `--help` prints the usage and exits.
    ///
    /// - Parameter arguments: The arguments, the executable's name excluded.
    /// - Parameter configuration: The defaults.
    public static func apply(_ arguments: some Sequence<String>, to configuration: ScreenshotOrchestrator.Configuration) throws -> ScreenshotOrchestrator.Configuration {
        var configuration = configuration
        var runtime: String?? = .none
        var names: [String]?
        var time: String?
        var battery: Int?
        var appearance: DemoAppearance?

        var iterator = arguments.makeIterator()
        while let option = iterator.next() {
            switch option {
                case "--devices": names = iterator.next()?.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                case "--runtime": runtime = .some(iterator.next())
                case "--time": time = iterator.next()
                case "--battery": battery = iterator.next().flatMap { Int($0) }
                case "--appearance": appearance = iterator.next().flatMap(DemoAppearance.init(rawValue:))
                case "--output": configuration.output = iterator.next().map { URL(fileURLWithPath: $0, isDirectory: true) } ?? configuration.output
                case "--skip-build": configuration.skipBuild = true
                case "--help":
                    print(usage(for: configuration))
                    exit(0)
                default: throw OrchestrationError.unknownOption(option)
            }
        }

        if let names {
            let known = configuration.devices
            configuration.devices = names.map { name in
                known.first { $0.simulatorName == name } ?? ScreenshotDeviceTarget(simulatorName: name, runtime: known.first?.runtime)
            }
        }
        configuration.devices = configuration.devices.map { device in
            var device = device
            if case .some(let runtime) = runtime { device.runtime = runtime }
            if let appearance { device.appearance = appearance }
            if let time { device.statusBar.time = time }
            if let battery { device.statusBar.batteryLevel = battery }
            return device
        }
        return configuration
    }

    /// The usage text.
    public static func usage(for configuration: ScreenshotOrchestrator.Configuration) -> String {
        """
        usage: screenshots [options]
          --devices "A,B"     simulators to run (default: \(configuration.devices.map(\.simulatorName).joined(separator: ", ")))
          --runtime "iOS X.Y" runtime to pick them from (default: \(configuration.devices.first?.runtime ?? "newest"))
          --time HH:MM        status bar time (default: \(configuration.devices.first?.statusBar.time ?? "9:41"))
          --battery 0-100     status bar battery level (default: \(configuration.devices.first?.statusBar.batteryLevel ?? 100))
          --appearance light|dark
          --output <dir>      destination (default: \(configuration.output.path))
          --skip-build        reuse the last build-for-testing
        """
    }
}
#endif
