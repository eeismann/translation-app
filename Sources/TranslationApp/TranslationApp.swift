import SwiftUI

@main
struct TranslationApp: App {
    // We use a custom window setup to ensure it's borderless and transparent
    // However, for a simple start, we can use WindowGroup with specific modifiers.
    // But to get a truly "overlay" feel without a title bar, we might need NSWindow.
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .background(Color.clear)
        }
        .windowStyle(.hiddenTitleBar) // Hides the title bar
        .windowResizability(.automatic)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") {
                    NotificationCenter.default.post(name: .showTranslationSettings, object: nil)
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}
