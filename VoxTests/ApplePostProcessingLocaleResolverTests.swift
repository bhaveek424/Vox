import Foundation
import Testing
@testable import Vox

struct ApplePostProcessingLocaleResolverTests {
    @Test
    func resolvesExactRequestedLocaleWhenSupported() {
        let locale = ApplePostProcessingLocaleResolver.resolve(
            requested: Locale(identifier: "en_US"),
            preferredLanguageIdentifiers: ["en-US", "en"],
            supports: { $0.identifier == "en_US" }
        )

        #expect(locale?.identifier == "en_US")
    }

    @Test
    func fallsBackToBasePreferredLanguageWhenRegionalVariantIsUnsupported() {
        let locale = ApplePostProcessingLocaleResolver.resolve(
            requested: Locale(identifier: "en_IN"),
            preferredLanguageIdentifiers: ["en-IN", "en"],
            supports: { $0.identifier == "en" }
        )

        #expect(locale?.identifier == "en")
    }

    @Test
    func returnsNilWhenNoCandidateLocaleIsSupported() {
        let locale = ApplePostProcessingLocaleResolver.resolve(
            requested: Locale(identifier: "fr_CA"),
            preferredLanguageIdentifiers: ["fr-CA", "fr"],
            supports: { _ in false }
        )

        #expect(locale == nil)
    }
}
