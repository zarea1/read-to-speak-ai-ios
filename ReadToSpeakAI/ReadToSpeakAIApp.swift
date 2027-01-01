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
            // الوضع الداكن مدعوم: نفس لون التمييز البترولي، أسطح داكنة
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
        func adaptive(_ light: (CGFloat, CGFloat, CGFloat),
                      _ dark: (CGFloat, CGFloat, CGFloat)) -> UIColor {
            UIColor { traits in
                let rgb = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(red: rgb.0 / 255, green: rgb.1 / 255,
                               blue: rgb.2 / 255, alpha: 1)
            }
        }
        let primary = adaptive((11, 79, 92), (94, 184, 198)) // #0B4F5C
        let muted = adaptive((95, 110, 117), (168, 186, 190)) // #5F6E75
        let line = adaptive((226, 220, 207), (48, 74, 80)) // #E2DCCF
        let card = adaptive((255, 255, 255), (22, 42, 47))
        let background = adaptive((250, 247, 240), (13, 27, 31)) // #FAF7F0

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = card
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
nav.backgroundColor = background
        nav.shadowColor = line
        nav.titleTextAttributes = [.foregroundColor: primary]
        nav.largeTitleTextAttributes = [.foregroundColor: primary]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
    }
}
