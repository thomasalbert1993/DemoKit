import Foundation
import Testing
@testable import DemoKit

enum TestRoute: DemoRoute {
    case list
    case detail(number: String, scrollTo: Int)

    var screen: Screen {
        switch self {
            case .list: .list
            case .detail: .detail
        }
    }

    enum Screen: Hashable, Sendable { case list, detail }
}

struct DemoLaunchTests {

    @Test func roundTripsThroughLaunchArguments() throws {
        let fixedTime = Date(timeIntervalSince1970: 1_765_000_000)
        let launch = DemoLaunch(locale: .frFR, route: TestRoute.detail(number: "12", scrollTo: 3), fixedTime: fixedTime, orientation: .landscape, appearance: .light)

        let arguments = try launch.launchArguments()
        let decoded = try #require(DemoLaunch<TestRoute>.current(arguments: ["app"] + arguments, environment: [:]))

        #expect(decoded.locale == .frFR)
        #expect(decoded.route == .detail(number: "12", scrollTo: 3))
        #expect(decoded.fixedTime == fixedTime)
        #expect(decoded.orientation == .landscape)
        #expect(decoded.appearance == .light)
    }

    @Test func launchArgumentsCarryTheLocale() throws {
        let arguments = try DemoLaunch(locale: .frFR, route: TestRoute.list).launchArguments()
        #expect(arguments.first == "-demo-launch")
        #expect(arguments.suffix(4) == ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"])
    }

    @Test func encodedValueIsBase64WithoutPlistSyntax() throws {
        let encoded = try DemoLaunch(locale: .enUS, route: TestRoute.list).encoded()
        #expect(Data(base64Encoded: encoded) != nil)
        #expect(!encoded.hasPrefix("{"))
        #expect(!encoded.hasPrefix("("))
    }

    @Test func absentArgumentGivesNil() {
        #expect(DemoLaunch<TestRoute>.current(arguments: ["app", "-other", "x"], environment: [:]) == nil)
        #expect(!DemoLaunch<TestRoute>.isPresent(arguments: ["app"], environment: [:]))
    }

    @Test func presenceIsDetectedWithoutDecoding() {
        #expect(DemoLaunch<TestRoute>.isPresent(arguments: ["app", "-demo-launch", "garbage"], environment: [:]))
        #expect(DemoLaunch<TestRoute>.isPresent(arguments: ["app"], environment: ["DEMO_LAUNCH": "x"]))
    }

    @Test func environmentIsTheFallback() throws {
        let encoded = try DemoLaunch(locale: .enUS, route: TestRoute.list).encoded()
        let decoded = DemoLaunch<TestRoute>.current(arguments: ["app"], environment: ["DEMO_LAUNCH": encoded])
        #expect(decoded?.route == .list)
    }

    @Test func corruptValuesGiveNil() {
        #expect(DemoLaunch<TestRoute>.current(arguments: ["app", "-demo-launch", "not base64 at all"], environment: [:]) == nil)
        #expect(DemoLaunch<TestRoute>.current(arguments: ["app", "-demo-launch"], environment: [:]) == nil)
        let wrongJSON = Data("{\"nope\":1}".utf8).base64EncodedString()
        #expect(DemoLaunch<TestRoute>.current(arguments: ["app", "-demo-launch", wrongJSON], environment: [:]) == nil)
    }

    @Test func clockFollowsFixedTime() {
        let fixedTime = Date(timeIntervalSince1970: 1_765_000_000)
        #expect(DemoLaunch(locale: .enUS, route: TestRoute.list, fixedTime: fixedTime).clock.now() == fixedTime)
        let systemNow = DemoLaunch(locale: .enUS, route: TestRoute.list).clock.now()
        #expect(abs(systemNow.timeIntervalSinceNow) < 5)
    }
}
