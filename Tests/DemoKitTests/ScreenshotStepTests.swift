import Foundation
import Testing
@testable import DemoKit

private enum Control: String {
    case networkState = "home.toolbar.networkState"
    case networkPopover = "home.networkStatus"
}

struct ScreenshotStepTests {

    @Test func controlsNameTheSteps() {
        #expect(ScreenshotStep.tap(Control.networkState) == .tap(id: "home.toolbar.networkState"))
        #expect(ScreenshotStep.waitFor(Control.networkPopover) == .waitFor(id: "home.networkStatus"))
        #expect(ScreenshotStep.longPress(Control.networkState) == .longPress(id: "home.toolbar.networkState", seconds: 1))
        #expect(ScreenshotStep.swipe(Control.networkPopover, .down) == .swipe(id: "home.networkStatus", direction: .down))
        #expect(ScreenshotStep.type("Jib", into: Control.networkState) == .type(text: "Jib", into: "home.toolbar.networkState"))
    }

    @Test func stepsKnowTheirElement() {
        #expect(ScreenshotStep.tap(id: "a").elementIdentifier == "a")
        #expect(ScreenshotStep.type(text: "x", into: "b").elementIdentifier == "b")
        #expect(ScreenshotStep.wait(seconds: 1).elementIdentifier == nil)
    }

    @Test func shotCarriesItsSteps() throws {
        let shot = Shot("network", route: TestRoute.list, steps: [.tap(Control.networkState), .waitFor(Control.networkPopover)])
        #expect(shot.steps.count == 2)
        #expect(shot.stepTimeout == .seconds(10))
        #expect(Shot("plain", route: TestRoute.list).steps.isEmpty)

        let data = try JSONEncoder().encode(shot.steps)
        #expect(try JSONDecoder().decode([ScreenshotStep].self, from: data) == shot.steps)
    }
}
