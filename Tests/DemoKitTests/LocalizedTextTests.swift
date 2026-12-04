import Foundation
import Testing
@testable import DemoKit

struct LocalizedTextTests {

    @Test func resolvesTheLocaleLanguage() {
        let text = LocalizedText.en("Opening", fr: "Ouverture")
        #expect(text.resolved(for: Locale(identifier: "fr_FR")) == "Ouverture")
        #expect(text.resolved(for: Locale(identifier: "fr_CA")) == "Ouverture")
        #expect(text.resolved(for: Locale(identifier: "en_US")) == "Opening")
    }

    @Test func fallsBackWhenTheLanguageIsMissing() {
        let text = LocalizedText.en("Opening", fr: "Ouverture")
        #expect(text.resolved(for: Locale(identifier: "de_DE")) == "Opening")
    }

    @Test func regionWinsOverLanguage() {
        let text = LocalizedText("Opening", ["fr": "Ouverture", "fr-CA": "Début"])
        #expect(text.resolved(for: Locale(identifier: "fr_CA")) == "Début")
        #expect(text.resolved(for: Locale(identifier: "fr_FR")) == "Ouverture")
    }

    @Test func literalReadsTheSameEverywhere() {
        let text: LocalizedText = "Northern Lights"
        #expect(text.resolved(for: Locale(identifier: "fr_FR")) == "Northern Lights")
        #expect(text.resolved(for: Locale(identifier: "ja_JP")) == "Northern Lights")
        #expect(text.languages.isEmpty)
    }

    @Test func listsItsLanguages() {
        #expect(LocalizedText.en("A", fr: "B").languages == ["en", "fr"])
    }

    @Test func roundTripsThroughJSON() throws {
        let text = LocalizedText.en("Opening", fr: "Ouverture")
        let data = try JSONEncoder().encode(text)
        #expect(try JSONDecoder().decode(LocalizedText.self, from: data) == text)
    }
}
