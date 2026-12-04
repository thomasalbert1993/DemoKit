import Foundation
import Testing
@testable import DemoKit

enum TestFeature: Hashable, Sendable {
    case sync
    case export
}

@MainActor
struct DemoSessionTests {

    @Test func inactiveSessionAllowsEverything() {
        let session = DemoSession<TestFeature>(restrictedFeatures: [.sync])
        #expect(!session.isActive)
        #expect(session.context == nil)
        #expect(session.isAllowed(.sync))
        #expect(session.attempt(.sync) == .allowed)
    }

    @Test func activeSessionBlocksRestrictedFeaturesOnly() {
        let session = DemoSession<TestFeature>(restrictedFeatures: [.sync])
        session.activate(context: "demo")
        #expect(session.isActive)
        #expect(session.context == "demo")
        #expect(!session.isAllowed(.sync))
        #expect(session.isAllowed(.export))
        #expect(session.attempt(.sync) == .blocked(.sync))
        #expect(session.attempt(.export) == .allowed)
    }

    @Test func blockedAttemptsAreReportedOnce() {
        var reported: [TestFeature] = []
        let session = DemoSession<TestFeature>(restrictedFeatures: [.sync])
        session.onBlocked = { reported.append($0) }
        session.activate(context: "demo")

        session.attempt(.sync)
        session.attempt(.export)
        #expect(reported == [.sync])
    }

    @Test func performRunsOnlyWhenAllowed() {
        var ran = 0
        let session = DemoSession<TestFeature>(restrictedFeatures: [.sync])
        session.activate(context: "demo")

        #expect(!session.perform(.sync) { ran += 1 })
        #expect(session.perform(.export) { ran += 1 })
        #expect(ran == 1)
    }

    @Test func performRethrows() {
        struct Failure: Error {}
        let session = DemoSession<TestFeature>()
        #expect(throws: Failure.self) {
            try session.perform(.sync) { throw Failure() }
        }
    }

    @Test func deactivationClearsTheContext() {
        let session = DemoSession<TestFeature>(restrictedFeatures: [.sync])
        session.activate(context: "demo")
        session.deactivate()
        #expect(!session.isActive)
        #expect(session.context == nil)
        #expect(session.isAllowed(.sync))
    }

    @Test func restrictionsCanChangeWhileActive() {
        let session = DemoSession<TestFeature>()
        session.activate(context: "demo")
        #expect(session.isAllowed(.sync))
        session.restrictedFeatures.insert(.sync)
        #expect(!session.isAllowed(.sync))
    }
}
