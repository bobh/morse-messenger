import Foundation

enum MorseEvent: Equatable, Sendable {
    case tone(units: Int)
    case silence(units: Int)

    var units: Int {
        switch self {
        case .tone(let units), .silence(let units):
            return units
        }
    }
}

struct MorseToken: Equatable, Sendable {
    let character: Character
    let sourceOffset: Int
    let pattern: String
    fileprivate(set) var followingGapUnits: Int?

    var events: [MorseEvent] {
        var result: [MorseEvent] = []

        for (index, symbol) in pattern.enumerated() {
            result.append(.tone(units: symbol == "." ? 1 : 3))
            if index < pattern.count - 1 {
                result.append(.silence(units: 1))
            }
        }

        if let followingGapUnits {
            result.append(.silence(units: followingGapUnits))
        }

        return result
    }
}

struct MorseTransmission: Equatable, Sendable {
    let tokens: [MorseToken]

    var events: [MorseEvent] {
        tokens.flatMap(\.events)
    }

    var totalUnits: Int {
        events.reduce(0) { $0 + $1.units }
    }

    var filteredText: String {
        var result = ""

        for token in tokens {
            result.append(token.character)
            if token.followingGapUnits == MorseCode.wordGapUnits {
                result.append(" ")
            }
        }

        return result
    }
}

enum MorseCode {
    static let dotUnits = 1
    static let dashUnits = 3
    static let elementGapUnits = 1
    static let characterGapUnits = 3
    static let wordGapUnits = 7

    static let referenceTable: [Character: String] = [
        "A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".", "F": "..-.",
        "G": "--.", "H": "....", "I": "..", "J": ".---", "K": "-.-", "L": ".-..",
        "M": "--", "N": "-.", "O": "---", "P": ".--.", "Q": "--.-", "R": ".-.",
        "S": "...", "T": "-", "U": "..-", "V": "...-", "W": ".--", "X": "-..-",
        "Y": "-.--", "Z": "--..",
        "1": ".----", "2": "..---", "3": "...--", "4": "....-", "5": ".....",
        "6": "-....", "7": "--...", "8": "---..", "9": "----.", "0": "-----",
        ".": ".-.-.-", ",": "--..--", "?": "..--..", ":": "---...",
        "\"": ".-..-.", "'": ".----.", "-": "-....-", "/": "-..-.",
        "(": "-.--.", ")": "-.--.-"
    ]

    static func pattern(for character: Character) -> String? {
        guard let normalized = String(character).uppercased().first else { return nil }
        return referenceTable[normalized]
    }

    static func unitDuration(wpm: Double) -> Double {
        precondition(wpm > 0, "WPM must be greater than zero")
        return 1.2 / wpm
    }

    static func transmission(for text: String) -> MorseTransmission {
        var tokens: [MorseToken] = []
        var pendingWordBoundary = false

        for (sourceOffset, sourceCharacter) in text.enumerated() {
            if sourceCharacter.isWhitespace {
                if !tokens.isEmpty {
                    pendingWordBoundary = true
                }
                continue
            }

            guard let normalized = String(sourceCharacter).uppercased().first,
                  let pattern = referenceTable[normalized] else {
                continue
            }

            if !tokens.isEmpty {
                tokens[tokens.count - 1].followingGapUnits = pendingWordBoundary
                    ? wordGapUnits
                    : characterGapUnits
            }

            tokens.append(
                MorseToken(
                    character: normalized,
                    sourceOffset: sourceOffset,
                    pattern: pattern,
                    followingGapUnits: nil
                )
            )
            pendingWordBoundary = false
        }

        return MorseTransmission(tokens: tokens)
    }

    static func filteredText(_ text: String) -> String {
        transmission(for: text).filteredText
    }

    static func textToMorse(_ text: String) -> String {
        let tokens = transmission(for: text).tokens
        var result: [String] = []

        for token in tokens {
            result.append(token.pattern)
            if token.followingGapUnits == wordGapUnits {
                result.append("/")
            }
        }

        return result.joined(separator: " ")
    }
}

enum MorsePlaybackLoop {
    /// Calls `schedule` only while the task remains active. The operation is async so
    /// an audio renderer can yield between buffers and make cancellation observable.
    static func run(
        events: [MorseEvent],
        schedule: (MorseEvent) async -> Void
    ) async {
        for event in events {
            guard !Task.isCancelled else { return }
            await schedule(event)
            guard !Task.isCancelled else { return }
        }
    }
}
