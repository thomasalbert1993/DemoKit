import Foundation
import Testing
@testable import DemoKit

struct ScreenshotPlanTests {

    private let plan = ScreenshotPlan(locales: [.enUS, .frFR], shots: [
        Shot("home", route: TestRoute.list),
        Shot("home-landscape", route: TestRoute.list, orientation: .landscape, devices: .pad),
        Shot("detail-light", route: TestRoute.detail(number: "3", scrollTo: 0), appearance: .light),
        Shot("detail", route: TestRoute.detail(number: "3", scrollTo: 0), devices: .phone),
    ], fixedTime: Date(timeIntervalSince1970: 1_765_000_000))

    @Test func shotsAreFilteredByFamilyAndKeepTheirIndex() {
        let onPad = plan.shots(for: .pad)
        #expect(onPad.map(\.index) == [1, 2, 3])
        #expect(onPad.map(\.shot.name) == ["home", "home-landscape", "detail-light"])

        let onPhone = plan.shots(for: .phone)
        #expect(onPhone.map(\.index) == [1, 3, 4])
    }

    @Test func shotsAreFilteredByAppearance() {
        let dark = plan.shots(for: .phone, appearance: .dark)
        #expect(dark.map(\.shot.name) == ["home", "detail"])
        let light = plan.shots(for: .pad, appearance: .light)
        #expect(light.map(\.shot.name) == ["detail-light"])
    }

    @Test func launchCarriesTheShotAndThePlan() {
        let shot = plan.shots[1]
        let launch = plan.launch(for: shot, in: .frFR)
        #expect(launch.locale == .frFR)
        #expect(launch.route == .list)
        #expect(launch.orientation == .landscape)
        #expect(launch.appearance == .dark)
        #expect(launch.fixedTime == plan.fixedTime)
    }

    @Test func shotDefaults() {
        let shot = Shot("x", route: TestRoute.list)
        #expect(shot.orientation == .portrait)
        #expect(shot.appearance == .dark)
        #expect(shot.devices == .all)
        #expect(shot.settleDelay == .milliseconds(500))
        #expect(shot.readyTimeout == .seconds(60))
    }

    @Test func slugsAreFileNameSafe() {
        #expect(ScreenshotNaming.slug("iPad Pro 13-inch (M5)") == "ipad-pro-13-inch-m5")
        #expect(ScreenshotNaming.slug("iPhone 17 Pro Max") == "iphone-17-pro-max")
        #expect(ScreenshotNaming.slug("  Odd__Name!! ") == "odd-name")
        #expect(ScreenshotNaming.slug("Élan") == "lan")
    }

    @Test func fileNamesAreNumbered() {
        #expect(ScreenshotNaming.fileName(deviceSlug: "iphone-17-pro", index: 3, shotName: "home") == "iphone-17-pro-03-home.png")
        #expect(ScreenshotNaming.fileName(deviceSlug: "iphone-17-pro", index: 12, shotName: "home") == "iphone-17-pro-12-home.png")
    }

    @Test func deviceTargetSlugMatchesTheRunner() {
        let target = ScreenshotDeviceTarget(simulatorName: "iPad Pro 13-inch (M5)", runtime: "iOS 27.2")
        #expect(target.slug == "ipad-pro-13-inch-m5")
        #expect(target.statusBar == .appStore)
        #expect(target.appearance == .dark)
    }
}

struct StatusBarOverrideTests {

    @Test func appStoreDefaults() {
        let arguments = StatusBarOverride.appStore.simctlArguments
        #expect(arguments.first == "override")
        #expect(arguments.contains(["--time", "9:41"]))
        #expect(arguments.contains(["--batteryState", "charged"]))
        #expect(arguments.contains(["--batteryLevel", "100"]))
        #expect(arguments.contains(["--wifiBars", "3"]))
        #expect(arguments.contains(["--cellularBars", "4"]))
        #expect(arguments.contains(["--dataNetwork", "wifi"]))
        #expect(arguments.contains(["--operatorName", ""]))
    }

    @Test func customValuesAndClamping() {
        var statusBar = StatusBarOverride(time: "21:30", batteryLevel: 130, batteryState: .discharging, wifiBars: -1, cellularBars: 9, dataNetwork: .fiveG, operatorName: nil)
        #expect(statusBar.simctlArguments.contains(["--time", "21:30"]))
        #expect(statusBar.simctlArguments.contains(["--batteryLevel", "100"]))
        #expect(statusBar.simctlArguments.contains(["--batteryState", "discharging"]))
        #expect(statusBar.simctlArguments.contains(["--wifiBars", "0"]))
        #expect(statusBar.simctlArguments.contains(["--cellularBars", "4"]))
        #expect(statusBar.simctlArguments.contains(["--dataNetwork", "5g"]))
        #expect(!statusBar.simctlArguments.contains("--operatorName"))

        statusBar.batteryLevel = 80
        #expect(statusBar.simctlArguments.contains(["--batteryLevel", "80"]))
        #expect(StatusBarOverride.simctlClearArguments == ["clear"])
    }

    @Test func roundTripsThroughJSON() throws {
        let statusBar = StatusBarOverride(time: "21:30", batteryLevel: 80, dataNetwork: .lteA)
        let data = try JSONEncoder().encode(statusBar)
        #expect(try JSONDecoder().decode(StatusBarOverride.self, from: data) == statusBar)
    }
}

private extension Array where Element == String {

    /// Whether the pair appears consecutively.
    func contains(_ pair: [String]) -> Bool {
        guard pair.count == 2 else { return false }
        return indices.dropLast().contains { self[$0] == pair[0] && self[$0 + 1] == pair[1] }
    }
}

struct ScreenshotPlanCatalogTests {

    private struct Catalog: DemoCatalog {
        let identifier = "app.screenshots"
        let version = 3
        func makeContent(locale: Locale, clock: DemoClock) -> String { "content" }
    }

    @Test func planCarriesItsCatalogIdentifier() throws {
        let plan = ScreenshotPlan(locales: [.enUS], shots: [Shot("home", route: TestRoute.list)], catalog: Catalog())
        #expect(plan.catalog == "app.screenshots")
        let launch = plan.launch(for: plan.shots[0], in: .enUS)
        #expect(launch.catalog == "app.screenshots")

        let decoded = try DemoLaunch<TestRoute>.decode(try launch.encoded())
        #expect(decoded.catalog == "app.screenshots")
    }

    @Test func planWithoutCatalogSeedsTheAppsOwn() throws {
        let plan = ScreenshotPlan(locales: [.enUS], shots: [Shot("home", route: TestRoute.list)])
        #expect(plan.catalog == nil)
        let decoded = try DemoLaunch<TestRoute>.decode(try plan.launch(for: plan.shots[0], in: .enUS).encoded())
        #expect(decoded.catalog == nil)
    }

    @Test func olderLaunchesWithoutTheKeyStillDecode() throws {
        let json = #"{"appearance":"dark","locale":{"language":"en","region":"US"},"orientation":"portrait","route":{"list":{}}}"#
        let decoded = try DemoLaunch<TestRoute>.decode(Data(json.utf8).base64EncodedString())
        #expect(decoded.catalog == nil)
    }
}

@MainActor
struct DemoEnvironmentPlumbingTests {

    private struct Connectivity: Codable, Hashable, Sendable {
        var cloud: Bool
        static let connected = Connectivity(cloud: true)
        static let offline = Connectivity(cloud: false)
    }

    private enum WorldRoute: DemoRoute {
        case home
        var screen: Screen { .home }
        enum Screen: Hashable, Sendable { case home }
        typealias Environment = Connectivity
    }

    private struct PlainCatalog: DemoCatalog {
        let identifier = "plain"
        let version = 1
        func makeContent(locale: Locale, clock: DemoClock) -> String { "content" }
    }

    private struct WorldCatalog: DemoCatalog {
        let identifier = "world"
        let version = 1
        func makeContent(locale: Locale, clock: DemoClock) -> String { "content" }
        func makeEnvironment() -> Connectivity { .connected }
    }

    @Test func catalogsHaveNoEnvironmentUnlessTheySayOtherwise() {
        let plain: Void = PlainCatalog().makeEnvironment()
        _ = plain
        #expect(WorldCatalog().makeEnvironment() == .connected)
    }

    @Test func routesHaveNoEnvironmentUnlessTheySayOtherwise() throws {
        let launch = DemoLaunch(locale: .enUS, route: TestRoute.list)
        #expect(launch.environment == nil)
        let decoded = try DemoLaunch<TestRoute>.decode(try launch.encoded())
        #expect(decoded.environment == nil)
        #expect(NoDemoEnvironment() == NoDemoEnvironment())
    }

    @Test func theShotsEnvironmentWinsOverThePlansAndTravelsWhole() throws {
        let plan = ScreenshotPlan(locales: [.enUS], shots: [
            Shot("connected", route: WorldRoute.home),
            Shot("offline", route: WorldRoute.home, environment: .offline),
        ], catalog: WorldCatalog(), environment: .connected)

        let first = plan.launch(for: plan.shots[0], in: .enUS)
        let second = plan.launch(for: plan.shots[1], in: .enUS)
        #expect(first.environment == .connected)
        #expect(second.environment == .offline)
        #expect(first.catalog == "world")

        let decoded = try DemoLaunch<WorldRoute>.decode(try second.encoded())
        #expect(decoded.environment == .offline)
        #expect(ScreenshotSession(launch: decoded).environment == .offline)
        #expect(ScreenshotPlan(locales: [.enUS], shots: [Shot("x", route: WorldRoute.home)]).launch(for: Shot("x", route: WorldRoute.home), in: .enUS).environment == nil)
    }
}
