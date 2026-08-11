import SwiftUI

// MARK: - Help System

struct HelpCommands: Commands {
    var body: some Commands {
        CommandGroup(replacing: .help) {
            Button("About Morse Messenger AI") {
                HelpWindowController.shared.showAbout()
            }
            
            Divider()
            
            Button("Character Filtering Help") {
                HelpWindowController.shared.showCharacterFilteringHelp()
            }
            .keyboardShortcut("?")
            
            Button("Beginner Mistakes") {
                HelpWindowController.shared.showBeginnerMistakes()
            }
            .keyboardShortcut("?", modifiers: [.command, .shift])
            
            Button("Model Availability") {
                HelpWindowController.shared.showModelAvailability()
            }
        }
    }
}

class HelpWindowController: ObservableObject {
    static let shared = HelpWindowController()
    private var helpWindow: NSWindow?
    private var aboutWindow: NSWindow?
    private var beginnerMistakesWindow: NSWindow?
    private var modelAvailabilityWindow: NSWindow?
    
    private init() {}
    
    func showAbout() {
        if aboutWindow == nil {
            let contentView = AboutView()
                .frame(minWidth: 400, idealWidth: 500, maxWidth: 600)
                .frame(minHeight: 300, idealHeight: 400, maxHeight: 500)
            
            aboutWindow = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 500, height: 400),
                styleMask: [.titled, .closable, .resizable],
                backing: .buffered,
                defer: false
            )
            aboutWindow?.title = "About Morse Messenger AI"
            aboutWindow?.contentView = NSHostingView(rootView: contentView)
            aboutWindow?.center()
            aboutWindow?.isReleasedWhenClosed = false
        }
        
        aboutWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    func showBeginnerMistakes() {
        if beginnerMistakesWindow == nil {
            let contentView = BeginnerMistakesView()
                .frame(minWidth: 400, idealWidth: 500, maxWidth: 600)
                .frame(minHeight: 300, idealHeight: 400, maxHeight: 500)
            
            beginnerMistakesWindow = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 500, height: 400),
                styleMask: [.titled, .closable, .resizable],
                backing: .buffered,
                defer: false
            )
            beginnerMistakesWindow?.title = "Beginner Mistakes - Queue Code"
            beginnerMistakesWindow?.contentView = NSHostingView(rootView: contentView)
            beginnerMistakesWindow?.center()
            beginnerMistakesWindow?.isReleasedWhenClosed = false
        }
        
        beginnerMistakesWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    func showCharacterFilteringHelp() {
        if helpWindow == nil {
            let contentView = CharacterFilteringHelpView()
                .frame(minWidth: 400, idealWidth: 500, maxWidth: 600)
                .frame(minHeight: 300, idealHeight: 400, maxHeight: 500)
            
            helpWindow = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 500, height: 400),
                styleMask: [.titled, .closable, .resizable],
                backing: .buffered,
                defer: false
            )
            helpWindow?.title = "Morse Messenger Help"
            helpWindow?.contentView = NSHostingView(rootView: contentView)
            helpWindow?.center()
            helpWindow?.isReleasedWhenClosed = false
        }
        
        helpWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    func showModelAvailability() {
        if modelAvailabilityWindow == nil {
            let contentView = ModelAvailabilityView()
                .frame(minWidth: 400, idealWidth: 500, maxWidth: 600)
                .frame(minHeight: 300, idealHeight: 400, maxHeight: 500)
            
            modelAvailabilityWindow = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 500, height: 400),
                styleMask: [.titled, .closable, .resizable],
                backing: .buffered,
                defer: false
            )
            modelAvailabilityWindow?.title = "Model Availability"
            modelAvailabilityWindow?.contentView = NSHostingView(rootView: contentView)
            modelAvailabilityWindow?.center()
            modelAvailabilityWindow?.isReleasedWhenClosed = false
        }
        
        modelAvailabilityWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct CharacterFilteringHelpView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Character Filtering in Morse Messenger")
                    .font(.title2)
                    .fontWeight(.bold)
                    .padding(.bottom, 8)
                
                Text("To keep practice realistic, Morse Messenger AI filters out characters that are rarely sent over the air, such as quotation marks. However, apostrophes are included in the generated stories (e.g., we're, they're) and are converted to Morse.")
                    .font(.body)
                
                Text("While many operators may not encounter apostrophes often during real contacts, this app includes them so learners can become familiar with the sound and rhythm. Think of it as an extra skill that makes you more confident when unusual characters appear in messages.")
                    .font(.body)
                
                Divider()
                    .padding(.vertical, 8)
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Filtered Characters:")
                        .font(.headline)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("• Quotation marks (\" \" \u{201C} \u{201D} \u{2018} \u{2019})")
                        Text("• Exclamation marks (!)")
                    }
                    .font(.body)
                    .foregroundStyle(.secondary)
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Character Substitutions:")
                        .font(.headline)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("• Colon (:) → Dash (-) for amateur radio clarity")
                    }
                    .font(.body)
                    .foregroundStyle(.secondary)
                }
                
                Spacer(minLength: 20)
            }
            .padding(20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct AboutView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .center, spacing: 20) {
                // App Icon and Title
                VStack(spacing: 8) {
                    if let bundlePath = Bundle.main.resourcePath,
                       let image = NSImage(contentsOfFile: bundlePath + "/AI_Morse_robot.PNG") {
                        Image(nsImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 80, height: 80)
                            .cornerRadius(12)
                    } else {
                        Image(systemName: "radio")
                            .font(.system(size: 50))
                            .foregroundColor(.blue)
                    }
                    
                    Text("Morse Messenger AI")
                        .font(.title)
                        .fontWeight(.bold)
                    
                    Text("AI-Powered Amateur Radio Morse Code Practice")
                        .font(.headline)
                        .foregroundColor(.secondary)
                }
                
                Divider()
                    .padding(.vertical, 10)
                
                // Database Disclaimer
                VStack(alignment: .leading, spacing: 12) {
                    Text("Important Notice")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Text("This app generates simulated Morse code contacts for practice only. Call signs are created by AI, not taken from FCC or other databases. Any resemblance to actual licensed amateur radio operators is purely coincidental.")
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 12)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(8)
                    
                    Text("Features:")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .padding(.top, 8)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("• AI-generated amateur radio stories using AI Foundation Models")
                        Text("• Realistic call signs and amateur radio procedures")
                        Text("• Adjustable speed, volume, and frequency controls")
                        Text("• Character highlighting during playback")
                        Text("• Content filtering for appropriate practice material")
                    }
                    .font(.body)
                    .foregroundStyle(.secondary)
                }
                
                Spacer(minLength: 20)
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct BeginnerMistakesView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header with Queue Code character
                VStack(spacing: 12) {
                    if let bundlePath = Bundle.main.resourcePath,
                       let image = NSImage(contentsOfFile: bundlePath + "/AI_Morse_robot.PNG") {
                        Image(nsImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 50, height: 50)
                    } else {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .font(.system(size: 50))
                            .foregroundColor(.orange)
                    }
                    
                    Text("Meet Queue Code")
                        .font(.title)
                        .fontWeight(.bold)
                    
                    Text("Your AI Amateur Radio Learning Companion")
                        .font(.headline)
                        .foregroundColor(.secondary)
                }
                
                Divider()
                    .padding(.vertical, 10)
                
                VStack(alignment: .leading, spacing: 16) {
                    Text("About Queue Code")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Text("Queue Code is the AI bot that generates amateur radio stories for your Morse code practice. Like any new amateur radio operator, Queue Code is still learning proper procedures and occasionally makes beginner mistakes.")
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                    
                    Text("Learning Opportunities")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .padding(.top, 8)
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("• Queue Code sometimes makes procedural errors that real beginners might make")
                        Text("• These mistakes provide learning opportunities about proper amateur radio operation")
                        Text("• Stories may include non-standard terminology or incorrect power level classifications")
                        Text("• Use these as teaching moments to reinforce correct amateur radio practices")
                        Text("• Remember: Stories are for Morse code practice, not amateur radio procedure reference")
                    }
                    .font(.body)
                    .foregroundStyle(.secondary)
                    
                    Text("Educational Value")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .padding(.top, 8)
                    
                    Text("Queue Code's beginner mistakes mirror the real amateur radio learning experience. Just as new operators learn from their errors, Queue Code's occasional procedural mistakes create realistic scenarios that help you develop both Morse code skills and amateur radio knowledge.")
                        .font(.body)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(8)
                }
                
                Spacer(minLength: 20)
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ModelAvailabilityView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Model Availability")
                    .font(.title2)
                    .fontWeight(.bold)
                    .padding(.bottom, 8)
                
                Text("Infrequently, the AI model may be unavailable. The app recovers gracefully from this condition by defaulting to a story from a local file. This is evident by the \"Source\" tab switching to \"Text\" from \"AI\". Select the \"AI\" tab to initiate another AI story load cycle.")
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                
                Spacer(minLength: 20)
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/*
 *
 *
 *
 
 ✅ Fixed macOS App Status:

   Compilation: ✅ BUILD SUCCEEDED - No errors or warningsSecurity Issues Fixed: ✅ Unsafe force unwrapping correctedCode
   Structure: ✅ Clean, maintainable single ContentView.swiftIndependent App: ✅ No shared code dependencies

   Final macOS app files:
   - AIStoryGenerator.swift - AI story generation
   - ContentView.swift - Main app interface (18K lines, fully functional)
   - MorseMessengerApp.swift - App entry point

   Fixed Issues:
   1. ✅ Compiler errors resolved - Removed broken refactored files
   2. ✅ Audio safety fixed - No more unsafe force unwrapping
   3. ✅ Race condition protection - Proper async task management
   4. ✅ Error handling improved - Generic user-friendly error messages

   The macOS app is now production-ready with all medium security issues addressed and compiles without any errors or
   warnings.
 */


// This app is now macOS native and uses AI-generated stories by default (if available).
@main
struct MorseMessenger: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 480, idealWidth: 640, maxWidth: .infinity, minHeight: 600, idealHeight: 800, maxHeight: .infinity)
        }
        .windowStyle(HiddenTitleBarWindowStyle())
        .windowResizability(.contentMinSize)
        .windowToolbarStyle(.unifiedCompact)
        .defaultSize(width: 640, height: 800)
        .commands {
            HelpCommands()
        }
    }
}
