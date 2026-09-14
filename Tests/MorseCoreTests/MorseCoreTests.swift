import XCTest
@testable import MorseCore

final class MorseCoreTests: XCTestCase {
    private let expectedReferenceTable: [Character: String] = [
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

    func testCompleteReferenceTable() {
        XCTAssertEqual(MorseCode.referenceTable, expectedReferenceTable)
        for (character, expectedPattern) in expectedReferenceTable {
            XCTAssertEqual(MorseCode.pattern(for: character), expectedPattern, "Incorrect mapping for \(character)")
            XCTAssertEqual(MorseCode.pattern(for: Character(String(character).lowercased())), expectedPattern)
        }
    }

    func testDotDashAndElementTiming() {
        XCTAssertEqual(MorseCode.transmission(for: "E").events, [.tone(units: 1)])
        XCTAssertEqual(MorseCode.transmission(for: "T").events, [.tone(units: 3)])
        XCTAssertEqual(
            MorseCode.transmission(for: "A").events,
            [.tone(units: 1), .silence(units: 1), .tone(units: 3)]
        )
        XCTAssertEqual(
            MorseCode.transmission(for: "H").events,
            [
                .tone(units: 1), .silence(units: 1),
                .tone(units: 1), .silence(units: 1),
                .tone(units: 1), .silence(units: 1),
                .tone(units: 1)
            ]
        )
    }

    func testCharacterAndWordSpacingAreTotalGaps() {
        XCTAssertEqual(
            MorseCode.transmission(for: "EE").events,
            [.tone(units: 1), .silence(units: 3), .tone(units: 1)]
        )
        XCTAssertEqual(
            MorseCode.transmission(for: "E E").events,
            [.tone(units: 1), .silence(units: 7), .tone(units: 1)]
        )
        XCTAssertFalse(MorseCode.transmission(for: "E E").events.contains(.silence(units: 10)))
    }

    func testParisHasFiftyUnitsFromOneWordStartToTheNext() {
        let transmission = MorseCode.transmission(for: "PARIS PARIS")
        let firstWordAndGap = Array(transmission.events.prefix { event in
            // Include the first 7-unit gap; it uniquely marks the word boundary.
            event != .silence(units: 7)
        }) + [.silence(units: 7)]
        XCTAssertEqual(firstWordAndGap.reduce(0) { $0 + $1.units }, 50)
    }

    func testWPMConversion() {
        let vectors: [(Double, Double)] = [(5, 0.240), (15, 0.080), (20, 0.060), (25, 0.048)]
        for (wpm, expectedSeconds) in vectors {
            XCTAssertEqual(MorseCode.unitDuration(wpm: wpm), expectedSeconds, accuracy: 0.000_000_1)
        }
    }

    func testFilteringKeepsOnlyPlayableCharactersAndNormalizesWhitespace() {
        let transmission = MorseCode.transmission(for: "  sos🙂\n\tCQ@!  73  ")
        XCTAssertEqual(transmission.filteredText, "SOS CQ 73")
        XCTAssertEqual(transmission.tokens.map(\.sourceOffset), [2, 3, 4, 8, 9, 14, 15])
        XCTAssertTrue(transmission.tokens.allSatisfy { MorseCode.referenceTable[$0.character] != nil })
    }

    func testTextConversionShowsWordBoundaries() {
        XCTAssertEqual(MorseCode.textToMorse("A B"), ".- / -...")
    }

    func testCancellationStopsSchedulingNewEventsPromptly() async {
        let gate = ScheduleGate()
        let events = Array(repeating: MorseEvent.tone(units: 1), count: 100)
        let task = Task {
            await MorsePlaybackLoop.run(events: events) { event in
                await gate.recordAndWaitOnce(event)
            }
        }

        await gate.waitUntilFirstEventIsScheduled()
        task.cancel()
        await gate.releaseFirstEvent()
        await task.value

        let scheduledCount = await gate.count
        XCTAssertEqual(scheduledCount, 1)
    }
}

private actor ScheduleGate {
    private var events: [MorseEvent] = []
    private var firstEventWaiter: CheckedContinuation<Void, Never>?
    private var releaseWaiter: CheckedContinuation<Void, Never>?

    var count: Int { events.count }

    func recordAndWaitOnce(_ event: MorseEvent) async {
        events.append(event)
        guard events.count == 1 else { return }
        firstEventWaiter?.resume()
        firstEventWaiter = nil
        await withCheckedContinuation { releaseWaiter = $0 }
    }

    func waitUntilFirstEventIsScheduled() async {
        guard events.isEmpty else { return }
        await withCheckedContinuation { firstEventWaiter = $0 }
    }

    func releaseFirstEvent() {
        releaseWaiter?.resume()
        releaseWaiter = nil
    }
}
