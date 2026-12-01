import SwiftUI

@main
struct EditsMApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .tint(DarkroomTheme.accent)
        }
    }
}
