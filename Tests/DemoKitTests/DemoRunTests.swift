import Foundation
import Testing
@testable import DemoKit

struct DemoRunTests {

    @Test func throwawayDefaultsStartEmpty() {
        let suite = "demokit.tests.throwaway.\(UUID().uuidString)"
        let first = DemoRun.throwawayDefaults(suiteName: suite)
        first.set("x", forKey: "leftover")
        #expect(first.string(forKey: "leftover") == "x")

        let second = DemoRun.throwawayDefaults(suiteName: suite)
        #expect(second.string(forKey: "leftover") == nil)
        UserDefaults.standard.removePersistentDomain(forName: suite)
    }
}
