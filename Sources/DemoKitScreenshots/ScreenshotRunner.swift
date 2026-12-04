import Foundation
import XCTest
import DemoKit

/// What became of one shot in one locale.
public struct ScreenshotRecord: Sendable {

    /// The locale the shot was taken in.
    public let locale: DemoLocale

    /// The shot's name.
    public let shotName: String

    /// The shot's 1-based index in the plan.
    public let index: Int

    /// The file written, `nil` when the capture lives in the test attachments only.
    public let fileURL: URL?

    /// The capture's size in points, `.zero` when the app never reported ready.
    public let size: CGSize

    /// Whether the app reported ready in time.
    public let isReady: Bool
}

/// Runs a screenshot plan against the app under test: for every locale and shot, launches the
/// app with the shot's `DemoLaunch`, waits for the `DemoReady` marker, captures the screen and
/// writes the PNG.
///
/// ```swift
/// final class ScreenshotTests: XCTestCase {
///     @MainActor
///     func testScreenshots() throws {
///         continueAfterFailure = true
///         try ScreenshotRunner(plan: AppScreenshots.plan).run(in: self)
///     }
/// }
/// ```
///
/// The files go to `ScreenshotOutput.directory/<locale>/<device>-<NN>-<shot>.png`: a simulator
/// process writes to the host's file system directly. Every capture is also attached to the
/// test, so `xcrun xcresulttool export attachments` recovers them when no directory is set.
public struct ScreenshotRunner<Route: Codable & Sendable> {

    /// The plan to run.
    public let plan: ScreenshotPlan<Route>

    /// Where the captures go.
    public let output: ScreenshotOutput

    /// The application under test, built for every shot.
    public let makeApplication: @MainActor () -> XCUIApplication

    /// Creates a runner.
    ///
    /// - Parameter plan: The plan to run.
    /// - Parameter output: Where the captures go, the environment's by default.
    /// - Parameter makeApplication: The application under test, the test bundle's target by default.
    public init(
        plan: ScreenshotPlan<Route>,
        output: ScreenshotOutput = .fromEnvironment(),
        makeApplication: @escaping @MainActor () -> XCUIApplication = { XCUIApplication() }
    ) {
        self.plan = plan
        self.output = output
        self.makeApplication = makeApplication
    }

    /// Runs the plan on the current device. A shot whose app never reports ready fails the
    /// test case and the run goes on with the next one.
    ///
    /// - Parameter testCase: The test the captures are attached to and failures reported on.
    ///
    /// - Returns: One record per shot taken on this device, in run order.
    @MainActor
    @discardableResult
    public func run(in testCase: XCTestCase) throws -> [ScreenshotRecord] {
        let device = ScreenshotDevice.current()
        let shots = plan.shots(for: device.family, appearance: output.appearanceFilter)
        var records: [ScreenshotRecord] = []

        for locale in plan.locales {
            let localeDirectory = try makeLocaleDirectory(for: locale)

            for (index, shot) in shots {
                let fileName = output.fileName(locale, device, index, shot.name)
                let record = try capture(shot, index: index, locale: locale, fileName: fileName, in: localeDirectory, testCase: testCase)
                records.append(record)
            }
        }
        report(records, device: device)
        return records
    }


    //---------------
    // MARK: Private
    //---------------

    private func makeLocaleDirectory(for locale: DemoLocale) throws -> URL? {
        guard let directory = output.directory else { return nil }
        let localeDirectory = directory.appendingPathComponent(locale.identifier, isDirectory: true)
        try FileManager.default.createDirectory(at: localeDirectory, withIntermediateDirectories: true)
        return localeDirectory
    }

    @MainActor
    private func capture(
        _ shot: Shot<Route>,
        index: Int,
        locale: DemoLocale,
        fileName: String,
        in localeDirectory: URL?,
        testCase: XCTestCase
    ) throws -> ScreenshotRecord {
        #if os(iOS)
        XCUIDevice.shared.orientation = shot.orientation == .landscape ? .landscapeLeft : .portrait
        #endif

        let app = makeApplication()
        app.launchArguments += try plan.launch(for: shot, in: locale).launchArguments()
        app.launch()
        defer { app.terminate() }

        let marker = app.descendants(matching: .any)[DemoReady.identifier]
        guard marker.waitForExistence(timeout: shot.readyTimeout.seconds) else {
            XCTFail("\(locale.identifier)/\(fileName): the app never reported ready (\(DemoReady.identifier)) within \(shot.readyTimeout)")
            return ScreenshotRecord(locale: locale, shotName: shot.name, index: index, fileURL: nil, size: .zero, isReady: false)
        }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: shot.settleDelay.seconds))

        // The gestures, then the same settle before the capture.
        if !shot.steps.isEmpty {
            do {
                try perform(shot.steps, in: app, timeout: shot.stepTimeout.seconds)
            }
            catch {
                XCTFail("\(locale.identifier)/\(fileName): \(error)")
                return ScreenshotRecord(locale: locale, shotName: shot.name, index: index, fileURL: nil, size: .zero, isReady: false)
            }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: shot.settleDelay.seconds))
        }

        let screenshot = XCUIScreen.main.screenshot()
        let data = screenshot.pngRepresentation

        let attachment = XCTAttachment(uniformTypeIdentifier: "public.png", name: "\(locale.identifier)/\(fileName)", payload: data, userInfo: nil)
        attachment.lifetime = .keepAlways
        testCase.add(attachment)

        var fileURL: URL?
        if let localeDirectory {
            let url = localeDirectory.appendingPathComponent(fileName)
            do {
                try data.write(to: url, options: .atomic)
                fileURL = url
            } catch {
                // The attachment still carries the capture: the host exports it from the result bundle.
                XCTContext.runActivity(named: "\(fileName): not written to \(url.path) — \(error.localizedDescription)") { _ in }
            }
        }
        return ScreenshotRecord(locale: locale, shotName: shot.name, index: index, fileURL: fileURL, size: screenshot.image.size, isReady: true)
    }

    /// Plays the steps, each waiting for its element.
    @MainActor
    private func perform(_ steps: [ScreenshotStep], in app: XCUIApplication, timeout: TimeInterval) throws {
        for step in steps {
            if case .wait(let seconds) = step {
                RunLoop.current.run(until: Date(timeIntervalSinceNow: seconds))
                continue
            }
            guard let id = step.elementIdentifier else { continue }
            let element = app.descendants(matching: .any)[id]
            guard element.waitForExistence(timeout: timeout) else {
                throw StepError.elementNotFound(id: id, step: step)
            }
            switch step {
                case .tap:
                    element.tap()
                case .longPress(_, let seconds):
                    element.press(forDuration: seconds)
                case .swipe(_, let direction):
                    switch direction {
                        case .up: element.swipeUp()
                        case .down: element.swipeDown()
                        case .left: element.swipeLeft()
                        case .right: element.swipeRight()
                    }
                case .type(let text, _):
                    element.tap()
                    element.typeText(text)
                case .waitFor, .wait:
                    break
            }
        }
    }

    /// A step the runner couldn't play.
    public enum StepError: Error, CustomStringConvertible {
        /// No element carries the identifier within the step timeout.
        case elementNotFound(id: String, step: ScreenshotStep)

        public var description: String {
            switch self {
                case .elementNotFound(let id, let step):
                    "no element \"\(id)\" for the step \(step) — is the control named with demoControl(_:)?"
            }
        }
    }

    @MainActor
    private func report(_ records: [ScreenshotRecord], device: ScreenshotDevice) {
        let lines = records.map { record in
            let status = record.isReady ? "\(Int(record.size.width))×\(Int(record.size.height)) pt" : "NOT READY"
            let destination = record.fileURL?.path ?? "attachment only"
            return "\(record.locale.identifier)  \(record.shotName)  \(status)  \(destination)"
        }
        XCTContext.runActivity(named: "Screenshots on \(device.name): \(records.filter(\.isReady).count)/\(records.count) ready") { _ in
            lines.forEach { print($0) }
        }
    }
}

extension Duration {

    /// The duration in seconds.
    var seconds: TimeInterval {
        let parts = components
        return TimeInterval(parts.seconds) + TimeInterval(parts.attoseconds) / 1e18
    }
}
