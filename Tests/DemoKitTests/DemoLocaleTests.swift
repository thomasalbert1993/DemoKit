import Foundation
import Testing
@testable import DemoKit

struct DemoLocaleTests {

    @Test func identifiersFollowAppStoreConnect() {
        #expect(DemoLocale.enUS.identifier == "en-US")
        #expect(DemoLocale.frFR.identifier == "fr-FR")
    }

    @Test func parsesBothSeparators() {
        #expect(DemoLocale(identifier: "fr-FR") == .frFR)
        #expect(DemoLocale(identifier: "fr_FR") == .frFR)
        #expect(DemoLocale(identifier: "fr") == nil)
        #expect(DemoLocale(identifier: "fr-FR-extra") == nil)
    }

    @Test func launchArgumentsSwitchTheProcess() {
        #expect(DemoLocale.frFR.launchArguments == ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"])
    }

    @Test func foundationLocaleMatches() {
        let locale = DemoLocale.frFR.locale
        #expect(locale.language.languageCode?.identifier == "fr")
        #expect(locale.language.region?.identifier == "FR")
    }
}
