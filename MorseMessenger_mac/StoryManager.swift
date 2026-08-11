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
                    of: "\\b\\d{4,}\\b",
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

enum AIStoryLoadOutcome {
    case none
    case cancelled
    case timedOut
    case failed
}

@MainActor
@Observable
final class StoryManager {
    var storyText: String = ""
    var storySource: StorySource = .aiGenerated
    var isGeneratingStory = false
    var generatedStory: String?
    var isLoadingStory = false
    var aiStoryLoadOutcome: AIStoryLoadOutcome = .none
    var aiStoryLoadFailed: Bool { aiStoryLoadOutcome == .failed }
    var aiGenerationElapsedSeconds: Int = 0
    var aiIsTakingLongerThanExpected: Bool = false

    // Added computed property to expose all story sources
    var storySources: [StorySource] { StorySource.allCases }

    private var loadStoryTask: Task<Void, Never>?
    private var generationProgressTask: Task<Void, Never>?
    private var isFirstAIRequest = true
    private let slowGenerationThresholdSeconds: Int = 20
    // Temporary diagnostic values: very high budgets to rule out timeout as root cause.
    private let firstModelReadyTimeout: TimeInterval = 300
    private let firstGenerationTimeout: TimeInterval = 300
    private let normalModelReadyTimeout: TimeInterval = 300
    private let normalGenerationTimeout: TimeInterval = 300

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
    private enum AIPhaseTimeoutError: Error {
        case modelReady
        case generation
    }

    private func stopGenerationProgressTimer() {
        generationProgressTask?.cancel()
        generationProgressTask = nil
    }

    private func resetGenerationProgressState() {
        aiGenerationElapsedSeconds = 0
        aiIsTakingLongerThanExpected = false
    }

    private func startGenerationProgressTimer() {
        stopGenerationProgressTimer()
        resetGenerationProgressState()
        generationProgressTask = Task { @MainActor in
            while !Task.isCancelled && isGeneratingStory {
                do {
                    try await Task.sleep(for: .seconds(1))
                } catch {
                    return
                }
                guard isGeneratingStory else { return }
                aiGenerationElapsedSeconds += 1
                if aiGenerationElapsedSeconds >= slowGenerationThresholdSeconds {
                    aiIsTakingLongerThanExpected = true
                }
            }
        }
    }

    private func handleAIStoryTimeout() async {
        aiStoryLoadOutcome = .timedOut
        storySource = .textFiles // Switch to text source
        isGeneratingStory = false

        // Load a random text story as fallback
        if !Task.isCancelled {
            await loadRandomStory()
        }
    }

    // Handle hard AI story load failure
    private func handleAIStoryLoadFailure() async {
        aiStoryLoadOutcome = .failed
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

    // MARK: - Model availability status
    private var modelAvailabilityStatus: (isAvailable: Bool, message: String?) {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            let model = SystemLanguageModel.default
            switch model.availability {
            case .available:
                return (true, nil)
            case .unavailable(let reason):
                return (false, "Model unavailable: \(reason)")
            }
        } else {
            return (false, "FoundationModels not available on this OS version")
        }
        #else
        return (false, "FoundationModels not available")
        #endif
    }

    var aiModelAvailable: Bool {
        return modelAvailabilityStatus.isAvailable
    }

    var aiModelStatusMessage: String? {
        switch aiStoryLoadOutcome {
        case .cancelled:
            return "AI request cancelled"
        case .timedOut:
            return "AI request timed out, loaded text story"
        case .failed:
            return "AI generation failed, loaded text story"
        case .none:
            return modelAvailabilityStatus.message
        }
    }

    init() {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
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
        aiStoryLoadOutcome = .none // Reset status for a new run
        startGenerationProgressTimer()

        if Task.isCancelled {
            isGeneratingStory = false
            return
        }

        // Add overall 30-second timeout for the entire AI story loading process
        let modelReadyTimeout = isFirstAIRequest ? firstModelReadyTimeout : normalModelReadyTimeout
        let generationTimeout = isFirstAIRequest ? firstGenerationTimeout : normalGenerationTimeout

        do {
            try await self.performAIStoryGeneration(
                modelReadyTimeout: modelReadyTimeout,
                generationTimeout: generationTimeout
            )
        } catch is CancellationError {
            // Cancellation is expected when load tasks are replaced.
            aiStoryLoadOutcome = .cancelled
            isGeneratingStory = false
            stopGenerationProgressTimer()
            resetGenerationProgressState()
            isFirstAIRequest = false
            return
        } catch let phaseTimeout as AIPhaseTimeoutError {
            if case .modelReady = phaseTimeout {
                storyText = "AI model startup timed out, loaded text story."
            } else {
                storyText = "AI generation timed out, loaded text story."
            }
            await handleAIStoryTimeout()
            stopGenerationProgressTimer()
            resetGenerationProgressState()
            isFirstAIRequest = false
        } catch {
            // Other errors during generation - also treat as failure
            await handleAIStoryLoadFailure()
            stopGenerationProgressTimer()
            resetGenerationProgressState()
            isFirstAIRequest = false
        }
    }

    private func performAIStoryGeneration(modelReadyTimeout: TimeInterval, generationTimeout: TimeInterval) async throws {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            let readyDeadline = Date().addingTimeInterval(modelReadyTimeout)

            while true {
                if Task.isCancelled {
                    isGeneratingStory = false
                    throw CancellationError()
                }

                let model = SystemLanguageModel.default
                switch model.availability {
                case .available:
                    do {
                        let aiStory = try await withTimeout(seconds: generationTimeout) {
                            try await AIStoryGenerator.shared.generateStory()
                        }
                        if !Task.isCancelled {
                            let filteredStory = contentFilter.filterContent(aiStory)
                            generatedStory = filteredStory
                            storyText = filteredStory
                            aiStoryLoadOutcome = .none
                            isGeneratingStory = false
                            stopGenerationProgressTimer()
                            resetGenerationProgressState()
                            isFirstAIRequest = false
                        }
                        return
                    } catch is TimeoutError {
                        isGeneratingStory = false
                        stopGenerationProgressTimer()
                        throw AIPhaseTimeoutError.generation
                    }

                case .unavailable(.modelNotReady):
                    let remaining = readyDeadline.timeIntervalSinceNow
                    if remaining <= 0 {
                        isGeneratingStory = false
                        throw AIPhaseTimeoutError.modelReady
                    }
                    let secondsLeft = Int(remaining.rounded(.up))
                    storyText = "AI model is downloading, please wait... (\(secondsLeft)s)"
                    let sleepSeconds = min(2.0, max(0.2, remaining))
                    do {
                        try await Task.sleep(for: .seconds(sleepSeconds))
                    } catch is CancellationError {
                        isGeneratingStory = false
                        throw CancellationError()
                    }

                case .unavailable(_):
                    // Model definitively unavailable - use text story
                    isGeneratingStory = false
                    if !Task.isCancelled {
                        await loadRandomStory()
                    }
                    stopGenerationProgressTimer()
                    resetGenerationProgressState()
                    isFirstAIRequest = false
                    return
                }
            }
        } else {
            isGeneratingStory = false
            if !Task.isCancelled {
                await loadRandomStory()
            }
            stopGenerationProgressTimer()
            resetGenerationProgressState()
            isFirstAIRequest = false
        }
        #else
        isGeneratingStory = false
        if !Task.isCancelled {
            await loadRandomStory()
        }
        stopGenerationProgressTimer()
        resetGenerationProgressState()
        isFirstAIRequest = false
        #endif
    }

    func loadNewStory() {
        // Force regeneration by clearing existing story and reloading
        loadStoryTask?.cancel()
        loadStoryTask = Task { @MainActor in
            generatedStory = nil // Clear cached story to force regeneration
            aiStoryLoadOutcome = .none // Reset status for new attempt
            await loadStoryForSource()
        }
    }

    func onStorySourceChanged() {
        loadStoryTask = Task { @MainActor in
            await loadStoryForSource()
        }
    }
}
