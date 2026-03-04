import Foundation
import Testing
@testable import Vox

struct VoxTests {
    @Test
    func textProcessorAppliesDeterministicCleanup() {
        let processor = RuleBasedTextProcessor()
        let output = processor.process(raw: " um   um  hello ,world!! this is    a test ")

        #expect(output == "Um hello, world! This is a test")
    }
}
