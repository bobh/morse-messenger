import SwiftUI
import Foundation
/* The app now prioritizes AI-generated stories when possible while maintaining full
 functionality on systems where FoundationModels isn't available. When iOS 26.0+ is
 detected and FoundationModels is available, users get fresh AI-generated amateur radio
 stories optimized for Morse code practice. Otherwise, it gracefully falls back to the
 curated text files.
*/
#if canImport(FoundationModels)
import FoundationModels
#endif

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

@available(iOS 26.0, *)
class AIStoryGenerator {
    static let shared = AIStoryGenerator()
    
    /// Temperature parameter for story generation (0.0 = deterministic, 2.0 = very creative).
    /// Can be customized by the app/user.
    var userDesiredTemp: Double = 1.0

    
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
            return getNextFallbackStory()
        }
        
        
        do {
            //***8_11_26
            return try await generateValidatedStory()
        } catch let error as LanguageModelSession.GenerationError {
            switch error {
            case .guardrailViolation(let context):
                // Display the guardrail violation context and exit
                print("🚨 GUARDRAIL VIOLATION DETECTED 🚨")
                print("Context: \(context)")
                print("Error Description: \(error.localizedDescription)")
                print("Debug Description: \(String(describing: error))")

                // Display to user and exit app
                DispatchQueue.main.async {
                    let alert = UIAlertController(
                        title: "Content Policy Violation",
                        message: "The AI story generator detected a content policy violation.\n\nContext: \(context)\n\nThe app will now exit to maintain compliance with content guidelines.",
                        preferredStyle: .alert
                    )

                    alert.addAction(UIAlertAction(title: "Exit", style: .default) { _ in
                        exit(1)
                    })

                    // Present the alert on the root view controller
                    if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                       let window = windowScene.windows.first,
                       let rootViewController = window.rootViewController {
                        rootViewController.present(alert, animated: true)
                    } else {
                        // Fallback: exit immediately if we can't show the alert
                        exit(1)
                    }
                }

                // Return a placeholder while the alert is being shown
                return "Content policy violation detected. App will exit."

            case .exceededContextWindowSize:
                return getNextFallbackStory()

            default:
                return getNextFallbackStory()
            }
        } catch {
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

            let callSigns = CallSignFactory.makePool(count: Int.random(in: 10...14))
            let session = LanguageModelSession()
            let temp = min(max(userDesiredTemp, 0.0), 2.0)
            let options = GenerationOptions(temperature: temp)
            let response = try await session.respond(
                to: AIStoryGenerator.storyPrompt(callSigns: callSigns),
                options: options
            )
            let story = cleanupStoryText(response.content)

            if AIStoryGenerator.containsPhoneticCallSign(story) {
                print("Attempt \(attempt) rejected: call signs spelled out phonetically.")
                continue
            }

            let coverage = AIStoryGenerator.callSignCoverage(of: callSigns, in: story)
            if attempt < AIStoryGenerator.maxGenerationAttempts && coverage < 0.5 {
                print("Attempt \(attempt) rejected: used only \(Int(coverage * 100)) percent of the supplied call signs.")
                continue
            }

            return story
        }

        print("All generation attempts failed validation. Using fallback story.")
        return getNextFallbackStory()
    }

    /// The live story prompt. Call signs are supplied by `makeCallSignPool` so the model
    /// never has to invent one — which is what produced invalid calls such as K6A3.
    private static func storyPrompt(callSigns: [String]) -> Prompt {
        Prompt("""
            You are a famous short story author specializing in stories about amateur radio.
            Generate a short amateur radio (ham radio) story for Morse code practice. The story must be 200–300 words and follow these rules exactly.

            REQUIREMENTS:
            • Use exactly these \(callSigns.count) call signs and no others. Every one of them is already valid. Copy each one character for character. Do not alter them and do not invent any additional call sign:
              \(callSigns.joined(separator: ", "))
            • Write every call sign as plain uppercase letters and digits, exactly as listed above.
            • Never spell a call sign out with the phonetic alphabet. Write it as letters and digits exactly as listed above, never as words such as Kilo Six Alpha Bravo Charlie. Phonetics are for voice contacts only and waste far too much time in Morse code.
            • A call sign suffix contains letters only. Never put a digit in the suffix. K6A3, W1B2, and K9B7 are invalid and must not appear.
            • All operator names must be natural human names or realistic amateur radio handles (e.g., Mike, Tom, Linda, Red). Never append numbers to names. Call signs must always appear separately from names. Never use a name in place of a call sign.
            • Format operator mentions as name first, then call sign, with no square brackets. Example: Jim, \(callSigns.first ?? CallSignFactory.makeUS()). Never run the name and the call sign together as one word and never append digits to a name.
            • Never enclose names or call signs in square brackets or any other special characters.
            • Include at least three different technical details:
              – One antenna type (e.g., dipole, Yagi, vertical, end-fed wire)
              – One power level (e.g., QRP, 100W)
              – One operating mode (e.g., CW, SSB, JS8Call, FT8)
            • When mentioning frequencies, only use values from 3 MHz to 30 MHz (e.g., 3.5 MHz, 7 MHz, 14 MHz, 21 MHz, 28 MHz).
            • Do not include Morse code as printed dots and dashes such as .-..
            • Do not use banned punctuation characters: ! " ; : ' ( ) [ ] …
            • Do not use double quotation marks at all. For dialogue, use commas or narrative phrasing instead.
            • Sentences must be short to medium length for clear Morse readability.
            • Every story must vary operator names, locations, and propagation conditions so no two are identical.
            • In roughly one out of every twenty stories, include a realistic emergency communications scenario (such as passing health-and-welfare traffic after a storm, setting up a portable HF station for emergency use, or providing coverage when phones are down).

            SIGNAL REPORTS - CRITICAL REQUIREMENTS:
            • Signal reports MUST use proper RST format only:
              - For CW/Digital: 3 digits like 599, 579, 559, 339 (Readability 1-5, Signal 1-9, Tone 1-9)
              - For SSB/Phone: 2 digits like 59, 57, 55, 33 (Readability 1-5, Signal 1-9)
            • NEVER use numbers longer than 3 digits for any purpose in amateur radio context
            • NEVER use random multi-digit numbers like 12345, 83456, 74568 - these are meaningless
            • Valid RST examples: RST 599, 59 over, solid 579, 599 here
            • Invalid examples: 12345, 83456, any number with more than 3 digits

            STYLE:
            • Use a realistic amateur radio narrative with authentic terminology, equipment, and operating practices.
            • Write it as a narrative about the contacts. Do not write a verbatim transcript that repeats every exchange.
            • Include proper signal reports using only valid RST format described above.
            • Keep the tone educational, technically accurate, and engaging.
            • Avoid repetition in sentence patterns.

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
