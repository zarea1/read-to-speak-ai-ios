import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("اليوم", systemImage: "sun.max.fill") }
            PathView()
                .tabItem { Label("المسار", systemImage: "map.fill") }
            PronunciationView()
                .tabItem { Label("النطق", systemImage: "waveform") }
            ConversationView()
                .tabItem { Label("المحادثة", systemImage: "bubble.left.and.bubble.right.fill") }
            ProgressViewTab()
                .tabItem { Label("تقدمي", systemImage: "chart.bar.fill") }
        }
    }
}

// MARK: - اليوم

struct TodayView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    levelPicker
                    todayUnitCard
                    dailyDrillCard
                    methodCard
                }
                .padding(16)
            }
            .appBackground()
            .navigationTitle("Read to Speak AI")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: "book.pages.fill")
                    .font(.title)
                    .foregroundStyle(Theme.gold)
                VStack(alignment: .leading, spacing: 2) {
                    Text("اقرأ… ثم تحدّث بثقة")
                        .font(.title2.bold()).foregroundStyle(.white)
                    Text("Listen → Shadow → Read aloud → Speak")
                        .font(.caption).foregroundStyle(Theme.goldSoft)
                        .environment(\.layoutDirection, .leftToRight)
                }
                Spacer()
            }
            Text("منهج متدرج من A2 إلى C2: استمع، قلّد كالظل، اقرأ بصوت عالٍ، فعّل الكلمات، ثم تحدّث وراجع.")
                .font(.subheadline).foregroundStyle(.white.opacity(0.9))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [Theme.navy, Theme.navySoft],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var levelPicker: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("مستواك الحالي").font(.headline).foregroundStyle(Theme.navy)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(CEFRLevel.allCases) { level in
                            Button {
                                store.currentLevel = level
                            } label: {
                                Text(level.rawValue)
                                    .font(.subheadline.bold())
                                    .padding(.horizontal, 14).padding(.vertical, 9)
                                    .foregroundStyle(store.currentLevel == level ? .white : Theme.navy)
                                    .background(store.currentLevel == level ? Theme.turquoise : Theme.goldSoft.opacity(0.6))
                                    .clipShape(Capsule())
                            }
                            .environment(\.layoutDirection, .leftToRight)
                        }
                    }
                }
                Text("\(store.currentLevel.titleAR) — \(store.currentLevel.goalAR)")
                    .font(.subheadline).foregroundStyle(Theme.muted)
            }
        }
    }

    private var todayUnitCard: some View {
        let unit = store.nextUnit
        let progress = store.progress(for: unit)
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("وحدة اليوم").font(.headline).foregroundStyle(Theme.navy)
                    Spacer()
                    LevelBadge(level: unit.level)
                }
                EnglishText(text: unit.titleEN, font: .title3.bold(), color: Theme.navy)
                Text(unit.titleAR).font(.subheadline).foregroundStyle(Theme.muted)
                HStack(spacing: 6) {
                    ForEach(0..<6, id: \.self) { step in
                        Capsule()
                            .fill(progress.completedSteps.contains(step) ? Theme.turquoise : Theme.goldSoft)
                            .frame(height: 7)
                    }
                }
                Text("أنجزت \(progress.completedSteps.count) من 6 خطوات في هذه الوحدة.")
                    .font(.caption).foregroundStyle(Theme.muted)
                NavigationLink {
                    UnitView(unit: unit)
                } label: {
                    HStack {
                        Image(systemName: "play.fill")
                        Text(progress.completedSteps.isEmpty ? "ابدأ الوحدة" : "تابع الوحدة").font(.headline)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 13)
                    .foregroundStyle(.white).background(Theme.navy)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
    }

    private var dailyDrillCard: some View {
        let drills = PronunciationContent.drills
        let day = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
        let drill = drills[day % drills.count]
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                Label("تمرين نطق اليوم: \(drill.kind.rawValue)", systemImage: drill.kind.symbol)
                    .font(.headline).foregroundStyle(Theme.navy)
                EnglishText(text: drill.promptEN, font: .body.weight(.semibold))
                Text(drill.tipAR).font(.subheadline).foregroundStyle(Theme.muted)
                SecondaryButton(title: "استمع إلى النموذج", symbol: "speaker.wave.2.fill") {
                    speech.speakNaturally(drill.promptEN)
                }
            }
        }
    }

    private var methodCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text("طريقة كل وحدة").font(.headline).foregroundStyle(Theme.navy)
                ForEach(UnitStep.allCases, id: \.rawValue) { step in
                    HStack(spacing: 10) {
                        Text("\(step.rawValue + 1)")
                            .font(.caption.bold()).foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(Theme.turquoise).clipShape(Circle())
                        Text(step.titleAR).font(.subheadline)
                        Spacer()
                        Text(step.titleEN).font(.caption).foregroundStyle(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                }
            }
        }
    }
}

enum UnitStep: Int, CaseIterable {
    case listen, shadow, readAloud, vocabulary, speak, review
    var titleEN: String {
        switch self {
        case .listen: return "Listen"
        case .shadow: return "Shadow"
        case .readAloud: return "Read aloud"
        case .vocabulary: return "Active Vocabulary"
        case .speak: return "Speak"
        case .review: return "Review"
        }
    }
    var titleAR: String {
        switch self {
        case .listen: return "استمع"
        case .shadow: return "قلّد كالظل"
        case .readAloud: return "اقرأ بصوت عالٍ"
        case .vocabulary: return "الكلمات النشطة"
        case .speak: return "تحدّث"
        case .review: return "راجع"
        }
    }
    var symbol: String {
        switch self {
        case .listen: return "ear.fill"
        case .shadow: return "person.wave.2.fill"
        case .readAloud: return "mic.fill"
        case .vocabulary: return "text.book.closed.fill"
        case .speak: return "bubble.left.fill"
        case .review: return "arrow.triangle.2.circlepath"
        }
    }
}

// MARK: - المسار

struct PathView: View {
    @EnvironmentObject private var store: ProgressStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("المسار الكامل: A2 → B1 → B1+ → B2 → B2+ → C1 → C2")
                        .font(.headline).foregroundStyle(Theme.navy)
                        .environment(\.layoutDirection, .leftToRight)
                    Text("42 وحدة أصلية، 6 وحدات في كل مستوى. تستطيع فتح أي وحدة، لكن التدرج بالترتيب يعطي أفضل نتيجة.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    ForEach(CEFRLevel.allCases) { level in
                        levelSection(level)
                    }
                }
                .padding(16)
            }
            .appBackground()
            .navigationTitle("المسار")
        }
    }

    private func levelSection(_ level: CEFRLevel) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                LevelBadge(level: level)
                VStack(alignment: .leading, spacing: 1) {
                    Text(level.titleAR).font(.headline).foregroundStyle(Theme.navy)
                    Text(level.goalAR).font(.caption).foregroundStyle(Theme.muted)
                }
                Spacer()
                Text("\(Int(store.levelFraction(level) * 100))٪")
                    .font(.subheadline.bold()).foregroundStyle(Theme.turquoise)
            }
            ForEach(Content.units(for: level)) { unit in
                NavigationLink {
                    UnitView(unit: unit)
                } label: {
                    unitRow(unit)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func unitRow(_ unit: LearningUnit) -> some View {
        let progress = store.progress(for: unit)
        return HStack(spacing: 12) {
            ZStack {
                Circle().fill(progress.isComplete ? Theme.turquoise : Theme.goldSoft)
                    .frame(width: 42, height: 42)
                if progress.isComplete {
                    Image(systemName: "checkmark").foregroundStyle(.white).font(.headline)
                } else {
                    Text("\(unit.order)").font(.headline).foregroundStyle(Theme.navy)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                EnglishText(text: unit.titleEN, font: .subheadline.weight(.semibold))
                Text("\(unit.titleAR) • \(unit.wordCount) كلمة • 6 خطوات")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
            Spacer()
            if progress.bestAccuracy > 0 {
                Text("\(Int(progress.bestAccuracy * 100))٪")
                    .font(.caption.bold()).foregroundStyle(Theme.success)
            }
            Image(systemName: "chevron.left").font(.caption).foregroundStyle(Theme.muted)
        }
        .padding(13)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .stroke(Theme.gold.opacity(0.3), lineWidth: 1))
    }
}

// MARK: - تقدمي + تصدير/استيراد

struct ProgressViewTab: View {
    @EnvironmentObject private var store: ProgressStore
    @State private var showingExporter = false
    @State private var showingImporter = false
    @AppStorage("rts.aiServerURL") private var aiServerURL = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    summaryCard
                    levelsCard
                    errorsCard
                    syncCard
                    serverCard
                    aboutCard
                }
                .padding(16)
            }
            .appBackground()
            .navigationTitle("تقدمي")
            .fileExporter(isPresented: $showingExporter,
                          document: ProgressDocument(data: store.exportData()),
                          contentType: .json,
                          defaultFilename: "ReadToSpeakAI-progress") { result in
                if case .failure(let error) = result {
                    store.importMessage = "تعذّر تصدير الملف: \(error.localizedDescription)"
                }
            }
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url):
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    if let data = try? Data(contentsOf: url) {
                        store.importData(data)
                    } else {
                        store.importMessage = "تعذّرت قراءة الملف المختار."
                    }
                case .failure(let error):
                    store.importMessage = "تعذّر اختيار الملف: \(error.localizedDescription)"
                }
            }
            .alert("المزامنة", isPresented: Binding(
                get: { store.importMessage != nil },
                set: { if !$0 { store.importMessage = nil } }
            )) {
                Button("حسنًا", role: .cancel) { store.importMessage = nil }
            } message: {
                Text(store.importMessage ?? "")
            }
        }
    }

    private var summaryCard: some View {
        Card {
            HStack(spacing: 16) {
                ProgressRing(fraction: Double(store.completedUnitsCount) / 42.0,
                             label: "\(store.completedUnitsCount)/42")
                VStack(alignment: .leading, spacing: 6) {
                    Text("وحدات مكتملة").font(.headline).foregroundStyle(Theme.navy)
                    Text("أيام دراسة مسجلة: \(store.streakDays.count)")
                    Text("محاولات قراءة محللة: \(store.totalAttempts)")
                    Text("متوسط أفضل دقة: \(Int(store.averageBestAccuracy * 100))٪")
                    Text("كلمات نشطة أتقنتها: \(store.knownWords.count)")
                }
                .font(.subheadline).foregroundStyle(Theme.ink)
                Spacer()
            }
        }
    }

    private var levelsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("تقدم المستويات").font(.headline).foregroundStyle(Theme.navy)
                ForEach(CEFRLevel.allCases) { level in
                    HStack(spacing: 10) {
                        LevelBadge(level: level)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Theme.goldSoft).frame(height: 9)
                                Capsule().fill(Theme.turquoise)
                                    .frame(width: geo.size.width * store.levelFraction(level), height: 9)
                            }
                        }
                        .frame(height: 9)
                        .environment(\.layoutDirection, .leftToRight)
                        Text("\(Int(store.levelFraction(level) * 100))٪")
                            .font(.caption.bold()).foregroundStyle(Theme.muted)
                            .frame(width: 42, alignment: .leading)
                    }
                }
            }
        }
    }

    private var errorsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("كلمات تتكرر أخطاؤك فيها").font(.headline).foregroundStyle(Theme.navy)
                if store.repeatedErrors.isEmpty {
                    Text("لا توجد أخطاء مسجلة بعد. سجّل قراءتك في أي وحدة وسيظهر هنا ما يحتاج تدريبًا.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                } else {
                    ForEach(store.repeatedErrors, id: \.word) { item in
                        HStack {
                            Text(item.word).font(.body.weight(.semibold))
                                .environment(\.layoutDirection, .leftToRight)
                            Spacer()
                            Text("فاتتك \(item.count) مرة")
                                .font(.caption).foregroundStyle(Theme.danger)
                        }
                    }
                    Text("درّب هذه الكلمات في جمل قصيرة بصوت عالٍ، ثم أعد قراءة الوحدة.")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
            }
        }
    }

    private var syncCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("المزامنة اليدوية مع الموقع").font(.headline).foregroundStyle(Theme.navy)
                Text("صدّر تقدمك ملف JSON واستورده في الموقع، أو العكس. الاستيراد يدمج ولا يمسح نتيجتك الأفضل. لا توجد مزامنة سحابية تلقائية في هذا الإصدار.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                HStack(spacing: 10) {
                    SecondaryButton(title: "تصدير JSON", symbol: "square.and.arrow.up") {
                        showingExporter = true
                    }
                    SecondaryButton(title: "استيراد JSON", symbol: "square.and.arrow.down") {
                        showingImporter = true
                    }
                }
            }
        }
    }

    private var serverCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("خادم محادثة AI (اختياري)").font(.headline).foregroundStyle(Theme.navy)
                Text("لا يوجد أي مفتاح API داخل التطبيق، لأن أي مفتاح مضمّن يمكن استخراجه. إذا ربطت خادم موقعك الذي يحتفظ بالمفتاح، ضع عنوانه HTTPS هنا وستعمل المحادثة الذكية عبره. بدونه يعمل مدرّب محلي بقواعد محدودة ويُعلن ذلك بوضوح.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                TextField("https://your-site.example/api/chat", text: $aiServerURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .padding(11)
                    .background(Theme.ivory)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .environment(\.layoutDirection, .leftToRight)
                Text(aiServerURL.trimmingCharacters(in: .whitespaces).hasPrefix("https://")
                     ? "الحالة: سيُستخدم الخادم، وعند فشل الاتصال يعود التطبيق للمدرّب المحلي مع تنبيه."
                     : "الحالة الحالية: مدرّب محلي فقط (تصحيحات قاعدية وأسئلة متابعة).")
                    .font(.caption).foregroundStyle(Theme.turquoise)
            }
        }
    }

    private var aboutCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Text("Read to Speak AI — الإصدار 1.0 (بناء 1)")
                    .font(.headline).foregroundStyle(Theme.navy)
                Text("تقدمك وتسجيلاتك تبقى على هاتفك. التعرف على الكلام قد يستخدم خدمة Apple وفق إعدادات جهازك، ويفضّل التطبيق المعالجة على الجهاز متى توفرت.")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }
}
