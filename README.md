Installing this project on a Mac.
____________________
This app uses Apple’s on-board Foundation AI Model to 
generate original stories for Morse Code practice. 
This narrows the models of Macs that can be used.

https://youtube.com/shorts/LhoOzvAWo8c?si=ZsmVc_yQCSYcPDy2

Special AI Requirements 

Hardware Requirements (Mac)
•  Any Apple Silicon Mac (M-series chip):
	•  MacBook Air: M1 or later
	•  MacBook Pro: M1 or later
	•  iMac: M1 or later
	•  Mac mini: M1 or later
	•  Mac Studio: M1 Max or later
	•  Mac Pro: M2 Ultra or later
•  Intel-based Macs are not supported (the model requires Apple 
Silicon’s Neural Engine and unified memory architecture for efficient on-device inference).

Software Requirements
•  macOS 26 (also referred to as macOS Tahoe in some contexts) or later.
•  Apple Intelligence must be enabled in System Settings > Apple Intelligence & Siri.
•  The model downloads and initializes automatically after enabling Apple Intelligence 
(this may take time and requires sufficient free storage, typically several GB).
Additional Conditions for the Model to Be Available
•  The Mac must support Apple Intelligence (tied directly to the M-series hardware above).
•  Supported language and region (initially focused on English and expanding 
to others like French, German, etc.).
•  The model runs entirely on-device offline, private, and no cloud required 
for basic inference.

For the official list of supported Macs and the latest details, 
check Apple’s Apple Intelligence page or support article on system requirements. 
If you’re building or running a specific app that uses this model, ensure Apple 
Intelligence is turned on and the model status shows as available.
_________________

To compile, install, and run a macOS Xcode project (xcodeproj) from GitHub without 
a paid Apple Developer account, follow these steps. This works because you’re 
building and running the app on your own Mac (the same machine where you’re compiling). 
No code signing or certificates are strictly required for local development and 
running in this scenario.
1. Prerequisites
•  A Mac, with an M-Series processor and running a recent macOS version.
•  Install Xcode from the Mac App Store (it’s free). Open it at least once to
complete the initial setup and install any command-line tools it prompts for.
•  No Apple Developer Program membership ($99/year) is needed. A regular
free Apple ID is sufficient for basic use (you don’t even need to sign in with
it for pure local macOS builds).
3. Download the Source Code
•  Go to the GitHub repository.
•  Click Code > Download ZIP, or clone it using Git (recommended if you want updates):
	•  Open Terminal and run: git clone
https://github.com/bobh/morse-messenger/tree/main/MorseMessenger_mac
	•  Then cd into the cloned folder.
The project should contain an .xcodeproj file.
4. Open the Project in Xcode
•  Double-click the .xcodeproj (or .xcworkspace) file to open it in Xcode.
•  Xcode may take a moment to index the project the first time.
5. Configure for Local Build (Disable or Minimize Signing)
For macOS apps built and run locally on your own machine, Xcode can often
build without full code signing. To make it reliable:
•  Select the project in the Project Navigator (left sidebar).
•  Go to the target (under Targets, usually the app name).
•  In the Signing & Capabilities tab (or General tab in older Xcode):
	•  Uncheck Automatically manage signing if it’s checked.
•  Switch to the Build Settings tab:
	•  Search for Code Signing.
	•  Set Code Signing Identity (under Debug) to Don’t Code Sign or leave it blank/empty.
	•  Do the same for Code Signing Style if present (set to Manual).
	•  Repeat for any subprojects or targets if the project has them.
This avoids signing errors for local development. (Some projects build cleanly without changes; try running first.)
If you see signing-related errors during build, go back and ensure “Don’t Code Sign” is applied only to Debug configurations.
7. Build and Run the App
•  At the top of Xcode, select the scheme (usually the app name) and choose My Mac (or “My Mac (Designed for iPad)” if applicable, but standard “My Mac” for native macOS apps) as the run destination.
•  Click the Run button (play icon) or press Command + R.
•  Xcode will build (compile) the project. If successful, it automatically launches the built app on your Mac.
The app runs directly from Xcode’s build folder (in ~/Library/Developer/Xcode/DerivedData/...). You can interact with it normally.
8. Create a Standalone Runnable App (Install It)
To get a .app bundle you can copy to /Applications or run independently (without keeping Xcode open):
•  Build the project successfully first (Product > Build, or Command + B).
•  Then choose Product > Archive. This creates an archive.
•  In the Organizer window that opens, select the archive.
•  Click Distribute App.
•  Choose Copy App or Export as Mac Application (look for the option to export an unsigned or locally signed app).
•  Select a destination folder. Xcode exports a .app bundle.
•  Drag the .app to your Applications folder or anywhere you like.
•  Double-click it to run.
Note on Gatekeeper: The first time you run an unsigned or self-built .app, macOS may show “cannot be opened because the developer cannot be verified.”
•  Right-click the .app > Open (this bypasses the warning once).
•  Or go to System Settings > Privacy & Security and approve it there. This is normal for non-notarized apps and doesn’t require a developer account.
Alternative: Command-Line Build (Optional, Using xcodebuild)
If you prefer Terminal or want to script it:
1.  cd into the project directory.
2.  Run: xcodebuild build -scheme "YourSchemeName" -destination 'platform=macOS'
	•  Find the scheme name from Xcode or by running xcodebuild -list.
3.  The built .app appears in the build folder or DerivedData.
For more advanced builds, you can disable signing entirely with flags like CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO.
Common Issues & Tips
•  Build errors: Check the Issue navigator (left sidebar) for missing dependencies (unlikely since no SPM/CocoaPods). Clean the build folder (Product > Clean Build Folder) and try again.
•  Signing errors persist: Double-check Build Settings for “Don’t Code Sign” in Debug only. Avoid setting “None” in the General tab—use Build Settings instead.
•  Project-specific setup: Some GitHub projects include a README with build instructions—read it first.
•  Running on another Mac: The exported .app may need the same bypass for Gatekeeper on other machines, and complex apps might require additional entitlements or frameworks installed.
•  Limitations: This is for personal/local use only. You cannot distribute the app widely or submit to the Mac App Store without a paid account and proper signing (Developer ID certificate + notarization).
____________________
Important Disclaimers

AI-Generated Content Notice

Fictional Call Signs: This app generates simulated Morse code contacts for practice only. 
Call signs are created by AI, not taken from FCC or other databases. Any resemblance 
to actual licensed amateur radio operators is purely coincidental. 
Amateur radio call signs appearing in AI-generated stories are fictional and 
created solely for Morse code practice purposes. The app does not intentionally 
reference real operators or their activities.

Content Disclaimer: Stories generated using Apple Foundation Models are created by 
artificial intelligence and may occasionally contain language or content that 
could be considered offensive, inappropriate, or sensitive. The developer 
does not endorse or control the specific output of the AI system. Every effort has 
been made to minimize problematic content through careful prompt engineering and 
content filtering.

User Responsibility: Users should exercise discretion when using AI-generated content, 
especially in shared or public settings. If you encounter objectionable content, 
please report it through the app's feedback mechanisms to help improve the experience.

Amateur Radio Authenticity: While AI-generated stories strive for technical accuracy, 
they may occasionally contain procedural or technical errors. These stories are 
designed for Morse code practice, not as authoritative references for amateur radio operation.
