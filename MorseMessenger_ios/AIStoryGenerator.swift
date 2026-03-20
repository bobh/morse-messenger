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

@available(iOS 26.0, *)
class AIStoryGenerator {
    static let shared = AIStoryGenerator()
    
    /// Temperature parameter for story generation (0.0 = deterministic, 2.0 = very creative).
    /// Can be customized by the app/user.
    var userDesiredTemp: Double = 1.0

    
    private var fallbackStoryIndex = 0
    private let fallbackStories = [
        """
        QSO with W5ABC began at 1430 UTC on twenty meters. The band conditions were excellent today. Signal reports were five nine both ways. We discussed our radio setups and shared QTH information.

        My station runs one hundred watts to a dipole antenna. The weather here is clear with light winds. W5ABC operates from Texas using a vertical antenna. We exchanged information about local repeaters and upcoming contests.

        QRT came at 1445 UTC after a pleasant conversation. Both operators confirmed the contact details and said seven three. The logbook entry was completed with all required information. Another successful amateur radio contact was added to the station records.

        The hobby continues to provide opportunities for learning and friendship. Each QSO brings new experiences and technical knowledge. Radio waves connect people across great distances without barriers.
        """,
        """
        WP4JKL calling from the outskirts of KD6WBY, reporting five seven. The storm passed through early morning but power was restored by noon. Emergency nets were active on fourteen point two seven five to coordinate damage reports.

        Local repeater coverage remained solid throughout the event. KC9PQR provided liaison between served agencies and amateur operators. Traffic was handled efficiently with backup power systems working perfectly.

        Field Day preparations continue despite weather challenges. The club secured a new location with better antenna support. VE7STU confirmed availability of additional equipment including a linear amplifier rated at fifteen hundred watts.

        Propagation on ten meters opened unexpectedly to Europe. G0MNO worked several east coast stations with fifty nine reports. Solar flux index reached one hundred forty making conditions favorable for DX operations.
        """,
        """
        Contest season kicked off with strong participation from local operators. N4DEF operated from grid square EM75 using low power and wire antennas. QRP operations proved effective with careful frequency selection and timing.

        Digital modes gained popularity during poor band conditions. FT8 contacts were completed on multiple bands despite high noise levels. JT65 provided reliable communication when SSB became difficult.

        Technical experiments yielded interesting results this month. Antenna modeling software helped optimize the new beam design. SWR measurements confirmed proper matching across the entire twenty meter band.

        Club meetings featured presentations on software defined radio. Modern DSP techniques allow impressive performance from simple hardware. Young operators showed enthusiasm for these new technologies while respecting traditional practices.
        """,
        """
        DX expedition planning requires months of preparation and coordination. Equipment shipping to remote locations presents unique challenges. Customs documentation must be accurate to avoid delays at international borders.

        JA3XYZ confirmed the pile up was well behaved during prime propagation hours. European stations provided excellent signal reports despite long path conditions. VK2RST noted aurora activity affected six meter openings.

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
        
        
        /*
        U.S. Amateur Radio must follow this format:
            •    Prefix: One of
            •    K + (optional 2nd letter A–Z)
            •    N + (optional 2nd letter A–Z)
            •    W + (optional 2nd letter A–Z)
            •    Certain rare historical prefixes like AA–AL also exist, but most active calls are in the K, N, or W families.
            •    Numeral: A single digit 0–9 indicating the FCC district where the call was first issued.
            •    Suffix: One to three letters A–Z (no numbers or punctuation).
            •    1-letter suffixes are rare, mostly for very senior licensees.
            •    2- and 3-letter suffixes are the most common.
            •    No spaces, hyphens, or lowercase letters — all letters are uppercase.
         
         • Include amateur radio call signs throughout the story. Use **approximately 80 percent U.S. call signs** and **20 percent international call signs**, all in valid formats:
         Generate a valid US amateur radio call sign that matches this regex: ^(?:K|N|W)[A-Z]?\\d[A-Z]{1,3}$
         ⸻
        */

        
        
        do {
            let session = LanguageModelSession()
            
            let temp = min(max(userDesiredTemp, 0.0), 2.0)
            _ = GenerationOptions(temperature: temp)
            
            let prompt = Prompt("""
            You are fampus short story author specializing in stories about amateur radio.
            Generate a short amateur radio (ham radio) story for Morse code practice. The story must be 200–300 words and follow these rules exactly.

            REQUIREMENTS:
            • Include 10 to 14 amateur radio call signs in total.
            • 8 out of every 10 call signs must be valid U.S. call signs matching this regex: ^(?:K|N|W)[A-Z]?\\d[A-Z]{1,3}$
            • The remaining call signs must be valid international call signs using real ITU-assigned prefixes (examples: G4ABC for UK, JA1XYZ for Japan, DL2KQ for Germany, VK3DX for Australia, ZL1QO for New Zealand). Never create fictional or unassigned prefixes.
            • All operator names must be natural human names or realistic amateur radio handles (e.g., Mike, Tom, Linda, Red). Never append numbers to names. Call signs must always appear separately from names.
            • Format operator mentions as: [Name], [Call Sign] — but without square brackets. Example: Jim, W1ABC — not JimW1ABC, Jim123, or [Jim], W1ABC.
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
            • Valid RST examples: "RST 599", "59 over", "solid 579", "599 here"
            • Invalid examples: 12345, 83456, any number with more than 3 digits

            STYLE:
            • Use a realistic amateur radio narrative with authentic terminology, equipment, and operating practices.
            • Include proper signal reports using only valid RST format described above.
            • Keep the tone educational, technically accurate, and engaging.
            • Avoid repetition in sentence patterns.

            Output only the story text.
            """)
 
            let response = try await session.respond(to: prompt)
            return cleanupStoryText(response.content)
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
    
    private func getNextFallbackStory() -> String {
        let story = fallbackStories[fallbackStoryIndex]
        fallbackStoryIndex = (fallbackStoryIndex + 1) % fallbackStories.count
        return story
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
