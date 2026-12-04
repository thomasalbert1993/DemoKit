import Foundation
import Testing
@testable import DemoKit

enum AppRoute: DemoRoute {
    case list
    case home(cue: String)
    case editor(cue: String)

    var screen: Screen {
        switch self {
            case .list: .list
            case .home: .home
            case .editor: .editor
        }
    }

    enum Screen: Hashable, Sendable { case list, home, editor }
}

@MainActor
struct ScreenshotSessionTests {

    private func session(_ route: AppRoute) -> ScreenshotSession<AppRoute> {
        let session = ScreenshotSession(launch: DemoLaunch(locale: .enUS, route: route))
        session.settleDelay = 0
        return session
    }

    @Test func readyNeedsTheContentAndTheRoutesScreen() {
        let session = session(.home(cue: "3"))
        #expect(!session.isReady)

        session.didShow(.home)
        #expect(!session.isReady)      // the content isn't in place yet

        session.contentDidLoad()
        #expect(session.isReady)
    }

    @Test func contentFirstThenScreen() {
        let session = session(.list)
        session.contentDidLoad()
        #expect(!session.isReady)
        session.didShow(.list)
        #expect(session.isReady)
    }

    @Test func otherScreensAreIgnored() {
        let session = session(.editor(cue: "3"))
        session.contentDidLoad()
        session.didShow(.list)
        session.didShow(.home)        // the Home the route passes through
        #expect(!session.isReady)
        session.didShow(.editor)
        #expect(session.isReady)
    }

    @Test func typeErasedReportsReachTheSession() {
        let session = session(.home(cue: "3"))
        session.contentDidLoad()
        (session as any DemoScreenReporting).didShow(AnyHashable("home"), extraDelay: 0)   // another app's screen type
        #expect(!session.isReady)
        DemoScreens.current?.didShow(AnyHashable(AppRoute.Screen.home), extraDelay: 0)
        #expect(session.isReady)
    }

    @Test func readyFiresOnReadyOnce() async throws {
        let session = session(.list)
        var fired: [AppRoute] = []
        session.onReady = { fired.append($0) }
        session.contentDidLoad()
        session.didShow(.list)
        session.didShow(.list)
        session.contentDidLoad()
        try await Task.sleep(for: .milliseconds(50))
        #expect(fired == [.list])
    }

    @Test func creatingASessionMakesItCurrent() {
        let session = session(.list)
        #expect(DemoScreens.current === session)
    }
}

struct LaunchDetectionTests {

    @Test func normalLaunch() {
        let detection = DemoLaunch<AppRoute>.detect(arguments: ["app"], environment: [:], isTestHost: false)
        if case .none = detection {} else { Issue.record("expected .none") }
        #expect(detection.launch == nil)
        #expect(detection.error == nil)
    }

    @Test func readableLaunch() throws {
        let encoded = try DemoLaunch(locale: .frFR, route: AppRoute.home(cue: "3")).encoded()
        let detection = DemoLaunch<AppRoute>.detect(arguments: ["app", "-demo-launch", encoded], environment: [:], isTestHost: false)
        #expect(detection.launch?.route == .home(cue: "3"))
        #expect(detection.error == nil)
    }

    @Test func unreadableLaunchSaysWhy() {
        let handMade = Data(#"{"locale":{"language":"fr","region":"FR"},"route":"home","orientation":"portrait","appearance":"dark"}"#.utf8).base64EncodedString()
        let detection = DemoLaunch<AppRoute>.detect(arguments: ["app", "-demo-launch", handMade], environment: [:], isTestHost: false)
        #expect(detection.launch == nil)
        #expect(detection.error?.contains("-demo-launch") == true)

        let missing = DemoLaunch<AppRoute>.detect(arguments: ["app", "-demo-launch"], environment: [:], isTestHost: false)
        #expect(missing.error != nil)
    }

    @Test func testHostsNeverRun() throws {
        let encoded = try DemoLaunch(locale: .frFR, route: AppRoute.list).encoded()
        let detection = DemoLaunch<AppRoute>.detect(arguments: ["app", "-demo-launch", encoded], environment: [:], isTestHost: true)
        #expect(detection.launch == nil)
        #expect(detection.error == nil)
    }
}
