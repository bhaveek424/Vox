import Foundation

final class RuleBasedTextProcessor: TextProcessor {
    private let fillerWords: Set<String> = [
        "um", "uh", "erm", "hmm", "like", "you know"
    ]

    func process(raw: String) -> String {
        let normalizedWhitespace = normalizeWhitespace(in: raw)
        let withoutDuplicateFillers = dedupeFillers(in: normalizedWhitespace)
        let cleanedPunctuation = cleanupPunctuation(in: withoutDuplicateFillers)
        return capitalizeSentences(in: cleanedPunctuation)
    }

    private func normalizeWhitespace(in text: String) -> String {
        text.replacingOccurrences(
            of: #"\s+"#,
            with: " ",
            options: .regularExpression
        )
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func dedupeFillers(in text: String) -> String {
        guard !text.isEmpty else { return text }

        let components = text.split(separator: " ").map(String.init)
        var result: [String] = []
        var previousNormalized = ""

        for token in components {
            let normalizedToken = token
                .trimmingCharacters(in: .punctuationCharacters)
                .lowercased()

            let shouldDrop =
                fillerWords.contains(normalizedToken) &&
                previousNormalized == normalizedToken

            if !shouldDrop {
                result.append(token)
            }

            previousNormalized = normalizedToken
        }

        return result.joined(separator: " ")
    }

    private func cleanupPunctuation(in text: String) -> String {
        guard !text.isEmpty else { return text }

        var cleaned = text
        // 1. Remove spaces before punctuation: "hello ," → "hello,"
        cleaned = cleaned.replacingOccurrences(
            of: #"\s+([,.;:!?])"#,
            with: "$1",
            options: .regularExpression
        )
        // 2. Collapse repeated punctuation BEFORE adding spaces: "!!" → "!"
        cleaned = cleaned.replacingOccurrences(
            of: #"([,.;:!?]){2,}"#,
            with: "$1",
            options: .regularExpression
        )
        // 3. Insert space after punctuation when followed by non-space: "hello,world" → "hello, world"
        cleaned = cleaned.replacingOccurrences(
            of: #"([,.;:!?])(\S)"#,
            with: "$1 $2",
            options: .regularExpression
        )

        return cleaned
    }

    private func capitalizeSentences(in text: String) -> String {
        guard !text.isEmpty else { return text }

        var output = ""
        var shouldCapitalize = true

        for character in text {
            if shouldCapitalize, character.isLetter {
                output.append(String(character).uppercased())
                shouldCapitalize = false
            } else {
                output.append(character)
            }

            if ".!?".contains(character) {
                shouldCapitalize = true
            }
        }

        return output
    }
}
