import SwiftUI

@main
struct ReadToSpeakAIApp: App {
    @StateObject private var store = ProgressStore()
    @StateObject private var speech = SpeechService()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(speech)
                .environment(\.layoutDirection, .rightToLeft)
                .tint(Theme.turquoise)
        }
    }
}
