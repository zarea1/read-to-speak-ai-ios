import SwiftUI
import UIKit

@main
struct ReadToSpeakAIApp: App {
    @StateObject private var store = ProgressStore()
    @StateObject private var speech = SpeechService()
    @State private var showingSplash = true

    init() {
        Self.configureChrome()
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView()
                    .environmentObject(store)
                    .environmentObject(speech)
                if showingSplash {
                    SplashView()
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            // تصميم فاتح ثابت بهوية واحدة، لا يتغير مع وضع النظام الداكن
            .preferredColorScheme(.light)
            .tint(Theme.primary)
            .task {
                // الحركة الوحيدة في التطبيق: اختفاء شاشة البداية
                try? await Task.sleep(nanoseconds: 1_100_000_000)
                withAnimation(.easeOut(duration: 0.35)) {
                    showingSplash = false
                }
            }
        }
    }

    /// شريط تبويبات أبيض وشريط تنقل عاجي بحد دافئ وأيقونات
    /// بترولية/رمادية دافئة، بنفس رموز Theme والموقع حتى لا
    /// يختلف إطار النظام عن الشاشات.
    private static func configureChrome() {
        let primary = UIColor(red: 11 / 255, green: 79 / 255, blue: 92 / 255, alpha: 1) // #0B4F5C
        let muted = UIColor(red: 95 / 255, green: 110 / 255, blue: 117 / 255, alpha: 1) // #5F6E75
        let line = UIColor(red: 226 / 255, green: 220 / 255, blue: 207 / 255, alpha: 1) // #E2DCCF

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = .white
        tab.shadowColor = line
        for item in [tab.stackedLayoutAppearance,
                     tab.inlineLayoutAppearance,
                     tab.compactInlineLayoutAppearance] {
            item.selected.iconColor = primary
            item.selected.titleTextAttributes = [.foregroundColor: primary]
            item.normal.iconColor = muted
            item.normal.titleTextAttributes = [.foregroundColor: muted]
        }
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab

        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = UIColor(red: 250 / 255, green: 247 / 255,
                                      blue: 240 / 255, alpha: 1) // #FAF7F0
        nav.shadowColor = line
        nav.titleTextAttributes = [.foregroundColor: primary]
        nav.largeTitleTextAttributes = [.foregroundColor: primary]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
    }
}
