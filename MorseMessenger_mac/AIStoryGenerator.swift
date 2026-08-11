import SwiftUI
import Foundation
//***4_27_26
import os
/* The app now prioritizes AI-generated stories when possible while maintaining full
 functionality on systems where FoundationModels isn't available. When macOS 26.0+ is
 detected and FoundationModels is available, users get fresh AI-generated amateur radio
 stories optimized for Morse code practice. Otherwise, it gracefully falls back to the
 curated text files.
*/

/* AddInstanceForFactory: No factory registered for id <CFUUID 0xc7c1178e0> F8BB1C28-BAE8-11D6-9C31-00039315CD46
 cannot open file at line 51044 of [f0ca7bba1c]
 os_unix.c:51044: (2) open(/private/var/db/DetachedSignatures) - No such file or directory
 PRECONDITION FAILURE: Process is sandboxed but 'com.apple.security.exception.mach-lookup.global-name' doesn't contain 'com.apple.audioanalyticsd'.
 Reporter disconnected. { function=sendMessage, reporterID=93368294047746 }
 Publishing changes from background threads is not allowed; make sure to publish values from the main thread (via operators like receive(on:)) on model updates.
 Unexpected generation error: CancellationError(). Using fallback story.
 */


#if canImport(FoundationModels)
import FoundationModels
#endif

//***4_27_26
extension Notification.Name {
    static let aiFallbackNotice = Notification.Name("AIFallbackNotice")
}

//***8_11_26
/// Builds amateur radio call signs stochastically.
///
/// No call sign database is ever consulted. The app ships no FCC and no international
/// registry data, performs no lookup, and reads no bundled list of call signs. Every call
/// sign is assembled character by character from random draws, which is a deliberate legal
/// constraint on this project, not an implementation detail.
///
/// `dxStems` is the only static table, and it holds ITU **country prefixes** — the radio
/// equivalent of a telephone country code. It contains no call signs and no licensee
/// records.
///
/// Deliberately carries no availability annotation so the curated story paths, which run on
/// every OS version, can use it alongside the Foundation Models path.
struct CallSignFactory {
    private static let suffixLetters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")

    /// Real ITU country prefixes with the district digit already attached, so a random digit
    /// can never fabricate an unassigned stem. HB9 is Switzerland while HB3 is nobody, which
    /// is why the digit is baked in here rather than drawn separately.
    private static let dxStems = [
        "G0", "G4", "M0", "M1", "JA1", "JA3", "JA7", "DL2", "DL5", "DL8",
        "F5", "F8", "I2", "IK4", "EA3", "EA7", "PA0", "PA3", "OH2", "OH6",
        "SM5", "SM7", "LA3", "OZ1", "SP9", "OK2", "HA5", "YO3", "LZ2", "SV1",
        "CT1", "ON4", "OE3", "HB9", "VE3", "VE7", "VK2", "VK3", "VK6", "ZL1",
        "ZL2", "PY2", "LU5", "CE3", "XE1", "ZS6", "9A2", "4X4", "5B4", "TA1",
        "LY2", "YL2", "ES5", "UR5", "VU2", "HL2", "YB1", "DU1", "9V1"
    ]

    private static let japanStems = ["JA1", "JA3", "JA7"]

    /// Highest `{CALLn}` index the curated templates use.
    private static let pooledPlaceholderCount = 12

    /// A U.S. call sign is a K, N, or W prefix of one or two letters, then a single district
    /// digit, then a suffix of one to three letters. That letters-only suffix is the rule an
    /// invented call sign like K6A3 breaks.
    static func makeUS() -> String {
        let firstLetter = ["K", "N", "W"].randomElement() ?? "W"
        // Single-letter prefixes are the minority of active calls.
        let prefix = Int.random(in: 0..<3) == 0
            ? firstLetter
            : firstLetter + String(suffixLetters.randomElement() ?? "A")
        // One-letter suffixes are rare, so weight toward two and three.
        let suffixLength = [1, 2, 2, 3, 3, 3].randomElement() ?? 3
        return "\(prefix)\(Int.random(in: 0...9))\(makeSuffix(length: suffixLength))"
    }

    static func makeDX() -> String {
        (dxStems.randomElement() ?? "G4") + makeSuffix(length: [2, 3, 3].randomElement() ?? 3)
    }

    static func makeJapan() -> String {
        (japanStems.randomElement() ?? "JA1") + makeSuffix(length: [2, 3, 3].randomElement() ?? 3)
    }

    private static func makeSuffix(length: Int) -> String {
        String((0..<length).compactMap { _ in suffixLetters.randomElement() })
    }

    /// Builds a pool of distinct format-valid call signs, roughly 80 percent U.S. and
    /// 20 percent DX.
    static func makePool(count: Int) -> [String] {
        var pool: Set<String> = []
        // Bounded so a run of duplicate draws can never spin here.
        for _ in 0..<(count * 20) where pool.count < count {
            pool.insert(Int.random(in: 0..<10) < 8 ? makeUS() : makeDX())
        }
        return pool.shuffled()
    }

    /// Fills the call sign placeholders in a curated story so the shipped text carries no
    /// fixed call signs.
    ///
    /// `{CALL1}` through `{CALL12}` draw from the mixed pool, `{DX1}` and `{DX2}` draw a DX
    /// call, and `{JACALL}` draws a Japanese call for the one story that names Japan. A given
    /// placeholder always resolves to the same call sign within a single story, so a station
    /// mentioned twice stays consistent.
    ///
    /// WM6H appears literally in one curated story as the author's own call sign, used with
    /// permission as an authorship mark. It is the only deterministic call sign in the app.
    static func fillPlaceholders(in template: String) -> String {
        var filled = template
        for (index, call) in makePool(count: pooledPlaceholderCount).enumerated() {
            filled = filled.replacing("{CALL\(index + 1)}", with: call)
        }
        filled = filled.replacing("{DX1}", with: makeDX())
        filled = filled.replacing("{DX2}", with: makeDX())
        filled = filled.replacing("{JACALL}", with: makeJapan())
        return filled
    }
}

@available(macOS 26.0, *)
class AIStoryGenerator {
    static let shared = AIStoryGenerator()
    //***4_27_26
    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "MorseMessenger", category: "AIStoryGenerator")
    
    //***4_27_26
    private func postFallbackNotice(_ message: String) {
        Task { @MainActor in
            NotificationCenter.default.post(name: .aiFallbackNotice, object: nil, userInfo: ["message": message])
        }
    }
    
    //***4_27_26
    var userDesiredTemp: Double = 0.7
    
    private var fallbackStoryIndex = 0

    //***8_11_26
    /// Curated stories, held as templates. Call signs appear only as placeholders that
    /// `CallSignFactory.fillPlaceholders(in:)` resolves stochastically at load time, so the
    /// shipped text carries no fixed call signs. The single exception is WM6H in the first
    /// story, the author's own call sign, used as an authorship mark with permission.
    private let fallbackStories = [
        """
        QSO with {CALL1} began at 1430 UTC on twenty meters. The band conditions were excellent today. Signal reports were five nine both ways. We discussed our radio setups and shared QTH information.

        My station, WM6H, runs one hundred watts to a dipole antenna. The weather here is clear with light winds. {CALL1} operates from Texas using a vertical antenna. We exchanged information about local repeaters and upcoming contests.

        QRT came at 1445 UTC after a pleasant conversation. Both operators confirmed the contact details and said seven three. The logbook entry was completed with all required information. Another successful amateur radio contact was added to the station records.

        The hobby continues to provide opportunities for learning and friendship. Each QSO brings new experiences and technical knowledge. Radio waves connect people across great distances without barriers.
        """,
        """
        {CALL1} called in from the edge of the valley and gave {CALL2} a five seven. The storm passed through early morning but power was restored by noon. Emergency nets were active on fourteen point two seven five to coordinate damage reports.

        Local repeater coverage remained solid throughout the event. {CALL3} provided liaison between served agencies and amateur operators. Traffic was handled efficiently with backup power systems working perfectly.

        Field Day preparations continue despite weather challenges. The club secured a new location with better antenna support. {CALL4} confirmed availability of additional equipment including a linear amplifier rated at fifteen hundred watts.

        Propagation on ten meters opened unexpectedly. {DX1} worked several east coast stations with fifty nine reports. Solar flux index reached one hundred forty making conditions favorable for DX operations.
        """,
        """
        Contest season kicked off with strong participation from local operators. {CALL1} operated from grid square EM75 using low power and wire antennas. QRP operations proved effective with careful frequency selection and timing.

        Digital modes gained popularity during poor band conditions. FT8 contacts were completed on multiple bands despite high noise levels. JT65 provided reliable communication when SSB became difficult.

        Technical experiments yielded interesting results this month. Antenna modeling software helped optimize the new beam design. SWR measurements confirmed proper matching across the entire twenty meter band.

        Club meetings featured presentations on software defined radio. Modern DSP techniques allow impressive performance from simple hardware. Young operators showed enthusiasm for these new technologies while respecting traditional practices.
        """,
        """
        DX expedition planning requires months of preparation and coordination. Equipment shipping to remote locations presents unique challenges. Customs documentation must be accurate to avoid delays at international borders.

        {JACALL} confirmed the pile up was well behaved during prime propagation hours. European stations provided excellent signal reports despite long path conditions. {DX1} noted aurora activity affected six meter openings.

        QSL bureau operations continue despite reduced mail service worldwide. Electronic QSL systems provide instant confirmation for award chasing. Contest logs are now submitted electronically for faster processing.

        License upgrades motivate continued learning in amateur radio service. Code practice sessions help maintain proficiency in CW operations. Technical discussions during net check ins provide valuable educational content for all participants.
        """
    ]
    
    private init() {}
    
    func generateStory() async throws -> String {
        
        #if canImport(FoundationModels)
        // Try to use AI generation when FoundationModels is available
        let systemModel = SystemLanguageModel.default
        
        // Check if FoundationModels is available
        guard systemModel.isAvailable else {
            //***4_27_26
            postFallbackNotice("AI model unavailable. Loaded an internal fallback story.")
            //***4_27_26
            AIStoryGenerator.logger.error("Model unavailable. Falling back to text story.")
            return getNextFallbackStory()
        }
        do {
            //***8_11_26
            return try await generateValidatedStory()
        } catch is CancellationError {
            AIStoryGenerator.logger.debug("AI generation cancelled.")
            throw CancellationError()
        } catch let error as LanguageModelSession.GenerationError {
            switch error {
            case .guardrailViolation(let context):
                //***4_27_26
                postFallbackNotice("AI content blocked by policy. Loaded an internal fallback story.")
                //***4_27_26
                AIStoryGenerator.logger.error("Guardrail violation: \(String(describing: context))")
                return getNextFallbackStory()
                
            case .exceededContextWindowSize:
                //***4_27_26
                postFallbackNotice("AI request too large. Loaded an internal fallback story.")
                //***4_27_26
                AIStoryGenerator.logger.error("Generation failed: exceeded context window size. Using fallback story.")
                return getNextFallbackStory()
                
            default:
                //***4_27_26
                postFallbackNotice("AI generation failed. Loaded an internal fallback story.")
                //***4_27_26
                AIStoryGenerator.logger.error("Generation failed with error: \(String(describing: error)). Using fallback story.")
                return getNextFallbackStory()
            }
        } catch {
            //***4_27_26
            postFallbackNotice("AI error encountered. Loaded an internal fallback story.")
            //***4_27_26
            AIStoryGenerator.logger.error("Unexpected generation error: \(String(describing: error)). Using fallback story.")
            // Handle any other non-GenerationError exceptions
            return getNextFallbackStory()
        }
        #else
        // Return fallback story when FoundationModels is not available
        return getNextFallbackStory()
        #endif
    }
    
    #if canImport(FoundationModels)
    // MARK: - Validated generation
    //***8_11_26

    /// Number of attempts before giving up and loading a curated story.
    private static let maxGenerationAttempts = 2

    /// Generates a story and then checks the output rather than trusting the prompt.
    ///
    /// The first attempt is rejected either for spelling call signs out phonetically or for
    /// ignoring the supplied call sign list. The second attempt is rejected only for
    /// phonetics, since that is the failure a listener actually notices — a story that used
    /// only some of the supplied calls is still perfectly good Morse practice.
    private func generateValidatedStory() async throws -> String {
        for attempt in 1...AIStoryGenerator.maxGenerationAttempts {
            try Task.checkCancellation()

            let callSigns = CallSignFactory.makePool(count: Int.random(in: 6...10))
            let session = LanguageModelSession()
            let temp = min(max(userDesiredTemp, 0.0), 2.0)
            let options = GenerationOptions(temperature: temp)
            let response = try await session.respond(
                to: AIStoryGenerator.storyPrompt(callSigns: callSigns),
                options: options
            )
            let story = cleanupStoryText(response.content)

            if AIStoryGenerator.containsPhoneticCallSign(story) {
                AIStoryGenerator.logger.warning("Attempt \(attempt) rejected: call signs spelled out phonetically.")
                continue
            }

            let coverage = AIStoryGenerator.callSignCoverage(of: callSigns, in: story)
            if attempt < AIStoryGenerator.maxGenerationAttempts && coverage < 0.5 {
                AIStoryGenerator.logger.warning("Attempt \(attempt) rejected: used only \(Int(coverage * 100)) percent of the supplied call signs.")
                continue
            }

            return story
        }

        postFallbackNotice("AI kept spelling call signs phonetically. Loaded an internal fallback story.")
        AIStoryGenerator.logger.error("All generation attempts failed validation. Using fallback story.")
        return getNextFallbackStory()
    }

    /// The live story prompt. Call signs are supplied by `makeCallSignPool` so the model
    /// never has to invent one — which is what produced invalid calls such as K6A3.
    private static func storyPrompt(callSigns: [String]) -> Prompt {
        Prompt("""
        You are writing plain text for Morse code listening practice.

        Write one original realistic amateur radio story.

        LENGTH AND STYLE
        - Length: 180 to 240 words.
        - Use simple clear English. Use short and medium sentences.
        - Topic: amateur radio operators making HF contacts.
        - Write it as a narrative about the contacts. Do not write a verbatim transcript that repeats every exchange.
        - Vary operator names, locations, and band conditions. Avoid repeating the same sentence pattern.
        - Do not include headings, markdown, explanations, or lists.

        CALL SIGNS
        - Use exactly these \(callSigns.count) call signs and no others. Every one of them is already valid. Copy each one character for character. Do not alter them and do not invent any additional call sign:
          \(callSigns.joined(separator: ", "))
        - Write every call sign as plain uppercase letters and digits, exactly as listed above.
        - Never spell a call sign out with the phonetic alphabet. Write it as letters and digits exactly as listed above, never as words such as Kilo Six Alpha Bravo Charlie. Phonetics are for voice contacts only and waste far too much time in Morse code.
        - A call sign suffix contains letters only. Never put a digit in the suffix. K6A3, W1B2, and K9B7 are invalid and must not appear.
        - Operator names are ordinary human names written separately from the call sign, for example Jim, \(callSigns.first ?? CallSignFactory.makeUS()). Never append digits to a name and never use a name in place of a call sign.

        RADIO CONTENT
        - Include common ham radio details such as CW, SSB, FT8, JS8Call, dipole, vertical, Yagi, QRP, 100W, 20 meters, or 40 meters.
        - In roughly one out of every twenty stories, include a realistic emergency communications scenario, such as passing health-and-welfare traffic after a storm, setting up a portable HF station for emergency use, or providing coverage when the phones are down.
        - Keep all radio frequencies in the HF range from 3 MHz to 30 MHz.
        - Signal reports use RST format only: three digits for CW and digital such as 599 or 579, two digits for voice such as 59 or 57.
        - Do not use a number longer than 3 digits except for a frequency or a UTC time.
        - Do not print Morse code as dots and dashes.

        PUNCTUATION
        - Use only plain ASCII characters.
        - Use only commas, periods, spaces, digits, hyphens, and slashes for punctuation.
        - Do not use exclamation marks, quotation marks, semicolons, colons, apostrophes, parentheses, brackets, or ellipses.

        Output only the story text.
        """)
    }
    #endif

    // MARK: - Output validation
    //***8_11_26

    /// NATO phonetic letter words, used only to spot a call sign that has been spelled out
    /// longhand. Correct for voice, ruinous for Morse.
    private static let phoneticLetterWords: Set<String> = [
        "alfa", "alpha", "bravo", "charlie", "delta", "echo", "foxtrot", "golf",
        "hotel", "india", "juliet", "juliett", "kilo", "lima", "mike", "november",
        "oscar", "papa", "quebec", "romeo", "sierra", "tango", "uniform", "victor",
        "whiskey", "whisky", "xray", "yankee", "zulu"
    ]

    private static let phoneticDigitWords: Set<String> = [
        "zero", "one", "two", "three", "tree", "four", "five", "fife",
        "six", "seven", "eight", "nine", "niner"
    ]

    /// True when the text spells a call sign out phonetically, as in Kilo six alpha three
    /// instead of K6A3.
    ///
    /// A hit needs a run of three or more consecutive phonetic words containing at least two
    /// letter words. That letter-word floor is what keeps ordinary prose safe: a spoken
    /// frequency such as two seven five is three digit words in a row but holds no letter
    /// words, and an operator named Mike standing beside a signal report never reaches two.
    /// Any token carrying a digit, such as 599, is absent from both sets and so breaks a run.
    private static func containsPhoneticCallSign(_ text: String) -> Bool {
        var runLength = 0
        var letterWordsInRun = 0

        for rawToken in text.lowercased().split(whereSeparator: { $0.isWhitespace }) {
            let word = String(rawToken).trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
            let isLetterWord = phoneticLetterWords.contains(word)

            guard isLetterWord || phoneticDigitWords.contains(word) else {
                runLength = 0
                letterWordsInRun = 0
                continue
            }

            runLength += 1
            if isLetterWord { letterWordsInRun += 1 }
            if runLength >= 3 && letterWordsInRun >= 2 { return true }
        }

        return false
    }

    /// Fraction of the supplied call signs that actually reached the finished story.
    private static func callSignCoverage(of callSigns: [String], in text: String) -> Double {
        guard !callSigns.isEmpty else { return 1 }
        return Double(callSigns.filter { text.contains($0) }.count) / Double(callSigns.count)
    }

    private func getNextFallbackStory() -> String {
        let template = fallbackStories[fallbackStoryIndex]
        fallbackStoryIndex = (fallbackStoryIndex + 1) % fallbackStories.count
        //***8_11_26
        return CallSignFactory.fillPlaceholders(in: template)
    }
    
    private func cleanupStoryText(_ text: String) -> String {
        var cleaned = text
        
        // Remove markdown formatting
        cleaned = cleaned.replacingOccurrences(of: "**Story:**", with: "")
        cleaned = cleaned.replacingOccurrences(of: "**", with: "")
        cleaned = cleaned.replacingOccurrences(of: "__", with: "")
        cleaned = cleaned.replacingOccurrences(of: "*", with: "")
        cleaned = cleaned.replacingOccurrences(of: "_", with: "")
        
        // Remove common AI response prefixes
        cleaned = cleaned.replacingOccurrences(of: "Here's a story:", with: "")
        cleaned = cleaned.replacingOccurrences(of: "Here is a story:", with: "")
        cleaned = cleaned.replacingOccurrences(of: "Story:", with: "")
        
        // Clean up extra whitespace and newlines
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        cleaned = cleaned.replacingOccurrences(of: "\n\n\n", with: "\n\n")
        
        return cleaned
    }
}
