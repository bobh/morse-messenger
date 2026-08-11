import SwiftUI
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - Content Filtering System

/// Defines different types of content that can be filtered from stories
enum ContentFilterType {
    case character(String)           // Individual characters to remove
    case word(String)               // Complete words to remove
    case phrase(String)             // Multi-word phrases to remove
    case regex(String)              // Regular expression patterns
    case substitute(from: String, to: String)  // Character/string substitution
    case invalidSignalReport        // Remove invalid amateur radio signal reports
}

/// Manages content filtering for story text
struct ContentFilter {
    private let filters: [ContentFilterType]

    init(filters: [ContentFilterType] = []) {
        self.filters = filters
    }

    /// Apply all configured filters to the input text
    func filterContent(_ text: String) -> String {
        var filteredText = text

        for filter in filters {
            switch filter {
            case .character(let char):
                filteredText = filteredText.replacingOccurrences(of: char, with: "")

            case .word(let word):
                // Remove whole words with word boundaries
                let pattern = "\\b\(NSRegularExpression.escapedPattern(for: word))\\b"
                filteredText = filteredText.replacingOccurrences(
                    of: pattern,
                    with: "",
                    options: [.regularExpression, .caseInsensitive]
                )

            case .phrase(let phrase):
                filteredText = filteredText.replacingOccurrences(
                    of: phrase,
                    with: "",
                    options: .caseInsensitive
                )

            case .regex(let pattern):
                filteredText = filteredText.replacingOccurrences(
                    of: pattern,
                    with: "",
                    options: .regularExpression
                )

            case .substitute(let from, let to):
                filteredText = filteredText.replacingOccurrences(of: from, with: to)

            case .invalidSignalReport:
                // Remove invalid signal reports (numbers with 4+ digits)
                // This catches things like 83456, 74568
                filteredText = filteredText.replacingOccurrences(
                    of: "\\\\b\\\\d{4,}\\\\b",
                    with: "599",
                    options: .regularExpression
                )
            }
        }

        // Clean up multiple spaces and normalize whitespace
        return filteredText
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum StorySource: String, CaseIterable {
    case textFiles = "Text Files"
    case aiGenerated = "AI Generated"
}

@MainActor
@Observable
final class StoryManager {
    var storyText: String = ""
    var storySource: StorySource = .aiGenerated
    var isGeneratingStory = false
    var generatedStory: String?
    var isLoadingStory = false
    var aiStoryLoadFailed = false

    private var loadStoryTask: Task<Void, Never>?
    private var modelRetryCount = 0
    private let maxModelRetries = 10 // Maximum retries for model availability

    // Timeout helper function
    private func withTimeout<T: Sendable>(seconds: TimeInterval, operation: @escaping @Sendable () async throws -> T) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            // Add the actual operation
            group.addTask {
                try await operation()
            }

            // Add the timeout task
            group.addTask {
                try await Task.sleep(for: .seconds(seconds))
                throw TimeoutError()
            }

            // Return the first completed task (either success or timeout)
            guard let result = try await group.next() else {
                throw TimeoutError()
            }

            // Cancel remaining tasks
            group.cancelAll()
            return result
        }
    }

    // Custom timeout error
    private struct TimeoutError: Error {}

    // Handle AI story load failure
    private func handleAIStoryLoadFailure() async {
        aiStoryLoadFailed = true
        storySource = .textFiles // Switch to text source
        isGeneratingStory = false

        // Load a random text story as fallback
        if !Task.isCancelled {
            await loadRandomStory()
        }
    }

    // Content filtering system
    private let contentFilter: ContentFilter = {
        // Default filters - expandable for future customization
        let defaultFilters: [ContentFilterType] = [
            .character("\""),   // Standard quotation marks
            .character("\u{201C}"),    // Left double quotation mark
            .character("\u{201D}"),    // Right double quotation mark
            .character("\u{2018}"),    // Left single quotation mark
            .character("\u{2019}"),    // Right single quotation mark
            .character("!"),    // Exclamation mark (not common in amateur radio)
            .character("°"),    // Degree symbol (Unicode U+00B0, decimal 176)
            .character("\u{00B0}"),    // Degree symbol using Unicode notation
            .substitute(from: ":", to: "-"),    // Colon to dash for amateur radio clarity
            .invalidSignalReport,    // Remove invalid amateur radio signal reports
        ]
        return ContentFilter(filters: defaultFilters)
    }()

    private var modelAvailabilityStatus: (isAvailable: Bool, message: String?) {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let model = SystemLanguageModel.default
            switch model.availability {
            case .available:
                return (true, "✅ AI Model Available")

            case .unavailable(.deviceNotEligible):
                return (false, "Device not compatible with AI models")

            case .unavailable(.appleIntelligenceNotEnabled):
                return (false, "Enable AI models in Settings")

            case .unavailable(.modelNotReady):
                return (false, "AI model downloading, please wait")

            case .unavailable(let reason):
                // Handle any future unknown reasons
                return (false, "AI model unavailable (\(reason))")
            }
        }
        #endif
        // Foundation Models never available on iOS < 26
        return (false, nil)
    }

    var aiModelAvailable: Bool {
        return modelAvailabilityStatus.isAvailable
    }

    var aiModelStatusMessage: String? {
        if aiStoryLoadFailed {
            return "AI Story load failure"
        }
        return modelAvailabilityStatus.message
    }

    init() {
        // Initialize with default to AI generated, will fall back to text if needed
        // This handles the case where model becomes available after initialization
        storySource = .aiGenerated

        // If model is definitively unavailable (device not eligible, not enabled), use text
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let model = SystemLanguageModel.default
            switch model.availability {
            case .unavailable(.deviceNotEligible), .unavailable(.appleIntelligenceNotEnabled):
                storySource = .textFiles
            case .available, .unavailable(.modelNotReady), .unavailable(_):
                // Keep .aiGenerated - will handle model not ready in loadAIGeneratedStory()
                break
            }
        } else {
            storySource = .textFiles
        }
        #else
        storySource = .textFiles
        #endif
    }

    func loadStoryForSource() async {
        guard !isLoadingStory && !isGeneratingStory else { return }
        isLoadingStory = true
        defer { isLoadingStory = false }

        switch storySource {
        case .textFiles:
            await loadRandomStory()
        case .aiGenerated:
            await loadAIGeneratedStory()
        }
    }

    func loadRandomStory() async {
        let files = ["story", "Allentown", "ColdHarbor"]
        guard let name = files.randomElement(),
              let url = Bundle.main.url(forResource: name, withExtension: "txt") else {
            storyText = "Missing story file."
            return
        }

        do {
            let content = try String(contentsOf: url, encoding: .utf8)
            //***8_11_26
            // Curated stories ship with call sign placeholders rather than fixed call signs.
            let withCallSigns = CallSignFactory.fillPlaceholders(in: content)
            storyText = contentFilter.filterContent(withCallSigns)
        } catch {
            storyText = "Unable to load story. Please try again."
        }
    }

    func loadAIGeneratedStory() async {
        if Task.isCancelled { return }

        isGeneratingStory = true
        storyText = ""
        aiStoryLoadFailed = false // Reset failure state

        if Task.isCancelled {
            isGeneratingStory = false
            return
        }

        // Add overall 30-second timeout for the entire AI story loading process
        do {
            try await withTimeout(seconds: 30) {
                try await self.performAIStoryGeneration()
            }
        } catch is TimeoutError {
            // Timeout occurred - handle as AI story load failure
            await handleAIStoryLoadFailure()
        } catch {
            // Other errors during generation - also treat as failure
            await handleAIStoryLoadFailure()
        }
    }

    private func performAIStoryGeneration() async throws {

        if #available(iOS 26.0, *) {
            // Check if model is actually available before trying to generate
            let model = SystemLanguageModel.default
            switch model.availability {
            case .available:
                // Generate AI story when model is available
                let aiStory = try await AIStoryGenerator.shared.generateStory()

                if !Task.isCancelled {
                    let filteredStory = contentFilter.filterContent(aiStory)
                    modelRetryCount = 0 // Reset retry count on success
                    generatedStory = filteredStory
                    storyText = filteredStory
                    isGeneratingStory = false
                }

            case .unavailable(.modelNotReady):
                // Model is downloading - wait and retry with limit
                if modelRetryCount < maxModelRetries {
                    modelRetryCount += 1
                    storyText = "AI model is downloading, please wait... (\(modelRetryCount)/\(maxModelRetries))"
                    isGeneratingStory = true // Keep loading state

                    // Wait a bit and retry
                    try? await Task.sleep(for: .seconds(2))
                    if !Task.isCancelled {
                        // Retry AI story generation
                        await loadAIGeneratedStory()
                    }
                } else {
                    // Max retries reached, fall back to text
                    modelRetryCount = 0 // Reset for next attempt
                    isGeneratingStory = false
                    if !Task.isCancelled {
                        await loadRandomStory()
                    }
                }

            case .unavailable(_):
                // Model definitively unavailable - use text story
                isGeneratingStory = false
                if !Task.isCancelled {
                    await loadRandomStory()
                }
            }
        } else {
            isGeneratingStory = false
            if !Task.isCancelled {
                await loadRandomStory()
            }
        }
    }

    func loadNewStory() {
        // Force regeneration by clearing existing story and reloading
        loadStoryTask?.cancel()
        loadStoryTask = Task {
            generatedStory = nil // Clear cached story to force regeneration
            aiStoryLoadFailed = false // Reset failure state for new attempt
            await loadStoryForSource()
        }
    }

    func onStorySourceChanged() {
        loadStoryTask = Task {
            await loadStoryForSource()
        }
    }
}
