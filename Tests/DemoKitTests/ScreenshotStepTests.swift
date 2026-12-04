import Foundation
import Testing
@testable import DemoKit

private enum TestControl: DemoControl {
    case networkState
    case networkPopover
    case serverRow(id: String)

    var key: String {
        switch self {
            case .networkState: "home.toolbar.networkState"
            case .networkPopover: "home.networkStatus"
            case .serverRow(let id): "home.networkStatus.server.\(id)"
        }
    }
}

private enum ControlRoute: DemoRoute {
    case home
    var screen: Screen { .home }
    enum Screen: Hashable, Sendable { case home }
    typealias Control = TestControl
}

struct ScreenshotStepTests {

    @Test func stepsKnowTheirControl() {
        #expect(ScreenshotStep.tap(TestControl.networkState).control?.key == "home.toolbar.networkState")
        #expect(ScreenshotStep.type("Jib", into: TestControl.networkState).control == .networkState)
        #expect(ScreenshotStep<TestControl>.wait(seconds: 1).control == nil)
        #expect(ScreenshotStep.longPress(TestControl.networkState) == .longPress(.networkState, seconds: 1))
        #expect(ScreenshotStep.tap(TestControl.serverRow(id: "4")).control?.key == "home.networkStatus.server.4")
    }

    @Test func shotStepsInferTheRoutesControl() {
        let shot = Shot("network", route: ControlRoute.home, steps: [.tap(.networkState), .waitFor(.networkPopover), .tap(.serverRow(id: "4"))])
        #expect(shot.steps.count == 3)
        #expect(shot.steps.map { $0.control?.key } == ["home.toolbar.networkState", "home.networkStatus", "home.networkStatus.server.4"])
        #expect(shot.stepTimeout == .seconds(10))
        #expect(Shot("plain", route: TestRoute.list).steps.isEmpty)
        #expect(NoDemoControl().key.isEmpty)
    }
}
