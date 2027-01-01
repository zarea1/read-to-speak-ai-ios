import SwiftUI

// MARK: - مشغّل مشاهد الحوار
//
// مشهد مرئي خفيف متحرك بشخصيتين أصليتين مرسومتين برمجيًا بأشكال
// SwiftUI وخلفية تتغير حسب سياق الوحدة، جملة تلو الأخرى بصوت الجهاز
// (يعمل دون إنترنت قدر الإمكان). كل كلمة/عبارة قابلة للضغط ومعناها
// العربي تحتها من مفردات الوحدة/قاموس المشهد مع fallback واضح،
// وترجمة الجملة كاملة قابلة للإخفاء، وتشغيل/إيقاف وسرعة
// 0.75/1/1.25 وتكرار جملة/مشهد وتقديم/رجوع وشريط تقدم ووقت تقديري
// وإبراز تقريبي للكلمة المنطوقة بتزامن زمني، ثم دور المتعلم:
// تسجيل وتعرف وتلوين صحيح/مفقود/مستبدل وإعادة محاولة وإضافة كلمة.

enum SceneRepeatMode: String, CaseIterable {
    case none = "بدون تكرار"
    case line = "تكرار الجملة"
    case scene = "تكرار المشهد"
}

struct ScenePlayerView: View {
    let unit: LearningUnit
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService
    @StateObject private var recorder = RecorderService()

    @State private var lineIndex = 0
    @State private var isPlaying = false
    @State private var speed: Double = 1.0
    @State private var repeatMode: SceneRepeatMode = .none
    @State private var showTranslation = true
    @State private var elapsedInLine: Double = 0
    @State private var selectedTerm: String? = nil
    @State private var selectedMeaning: String? = nil
    @State private var lookupRequest: WordTapRequest? = nil
    @State private var showLearnerTurn = false

    private var scene: DialogueScene { SceneCatalog.scene(for: unit) }
    private var line: SceneLineData {
        scene.lines[min(lineIndex, max(scene.lines.count - 1, 0))]
    }
    private var lineWords: [String] {
        line.text.split(separator: " ").map(String.init)
    }
    /// مدة تقديرية للسطر عند السرعة الحالية (نحو 140 كلمة/دقيقة).
    private var lineDuration: Double {
        max(1.6, Double(lineWords.count) / (140.0 * speed) * 60.0 + 0.4)
    }
    private var totalDuration: Double {
        scene.lines.reduce(0) { sum, item in
            sum + max(1.6, Double(item.text.split(separator: " ").count)
                      / (140.0 * speed) * 60.0 + 0.4)
        }
    }
    private var elapsedTotal: Double {
        let before = scene.lines.prefix(lineIndex).reduce(0) { sum, item in
            sum + max(1.6, Double(item.text.split(separator: " ").count)
                      / (140.0 * speed) * 60.0 + 0.4)
        }
        return min(before + elapsedInLine, totalDuration)
    }
    private var highlightedWord: Int {
        guard isPlaying, !lineWords.isEmpty else { return -1 }
        let fraction = min(elapsedInLine / lineDuration, 0.999)
        return Int(fraction * Double(lineWords.count))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                stage
                progressCard
                lineCard
                controlsCard
                learnerTurnCard
            }
            .padding(16)
        }
        .appBackground()
        .navigationTitle("مشهد الحوار")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            stopPlayback()
            if recorder.isRecording { recorder.stopRecording() }
            recorder.stopPlayback()
        }
        .onReceive(Timer.publish(every: 0.1, on: .main, in: .common)
            .autoconnect()) { _ in
            tick()
        }
        .sheet(item: $lookupRequest) { item in
            WordLookupSheet(term: item.term, context: item.context)
        }
    }

    // MARK: الترويسة والمسرح

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                LevelBadge(level: unit.level)
                Text(unit.language.titleNative)
                    .font(.caption.weight(.bold)).foregroundStyle(Theme.primary)
                    .environment(\.layoutDirection, .leftToRight)
                Text("• \(scene.context.titleAR) • \(scene.lines.count) أسطر حوار")
                    .font(.caption).foregroundStyle(Theme.muted)
                Spacer(minLength: 0)
            }
            Text(unit.titleTarget)
                .font(.title3.bold()).foregroundStyle(Theme.primary)
                .environment(\.layoutDirection, .leftToRight)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(unit.titleAR) — مشهد أصلي بشخصيتين: \(scene.speakerNames[0]) و\(scene.speakerNames[1]). الصوت من جهازك ويعمل دون إنترنت قدر الإمكان.")
                .font(.subheadline).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var stage: some View {
        // الحركة الوحيدة في هذه الصفحة: حركة الشخصيتين أثناء الكلام
        TimelineView(.animation(minimumInterval: 1.0 / 30.0,
                                paused: !isPlaying)) { timeline in
            let phase = timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                SceneBackground(context: scene.context)
                HStack(alignment: .bottom, spacing: 16) {
                    SceneCharacter(
                        name: scene.speakerNames[0],
                        isActive: line.speaker == 0,
                        isSpeaking: isPlaying && line.speaker == 0,
                        phase: phase, flip: false)
                    Spacer(minLength: 0)
                    SceneCharacter(
                        name: scene.speakerNames[1],
                        isActive: line.speaker == 1,
                        isSpeaking: isPlaying && line.speaker == 1,
                        phase: phase, flip: true)
                }
                .padding(16)
            }
            .frame(height: 232)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card,
                                        style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card,
                                      style: .continuous)
                .stroke(Theme.line, lineWidth: 1))
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityLabel(
                "مشهد \(scene.context.titleAR) بشخصيتين: \(scene.speakerNames[0]) و\(scene.speakerNames[1])، المتحدث الآن \(scene.speakerNames[line.speaker])")
        }
    }

    // MARK: التقدم والوقت

    private var progressCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text("السطر \(lineIndex + 1) من \(scene.lines.count)")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.primary)
                    Spacer(minLength: 0)
                    Text("\(timeText(elapsedTotal)) / \(timeText(totalDuration)) تقديري")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Theme.muted)
                        .environment(\.layoutDirection, .leftToRight)
                }
                ProgressTrack(
                    fraction: totalDuration > 0
                        ? elapsedTotal / totalDuration : 0,
                    height: 9)
                Text("المتحدث: \(scene.speakerNames[line.speaker]) • إبراز الكلمة المنطوقة تقريبي بتزامن زمني مع صوت الجهاز.")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    private func timeText(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    // MARK: السطر الحالي وكلماته

    private var lineCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text(scene.speakerNames[line.speaker])
                        .font(.headline).foregroundStyle(Theme.primary)
                        .environment(\.layoutDirection, .leftToRight)
                    Spacer(minLength: 0)
                    Button {
                        showTranslation.toggle()
                    } label: {
                        Label(showTranslation ? "إخفاء الترجمة" : "إظهار الترجمة",
                              systemImage: showTranslation ? "eye.slash" : "eye")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.primary)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 40)
                            .background(Theme.surfaceMuted)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                // كل كلمة قابلة للضغط، والمنطوقة الآن مبرزة تقريبيًا
                WordFlowLayout(spacing: 0, lineSpacing: 8) {
                    ForEach(Array(lineWords.enumerated()), id: \.offset) { index, token in
                        Button {
                            selectWord(token)
                        } label: {
                            Text(token)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(index == highlightedWord
                                                 ? Theme.onPrimary : Theme.ink)
                                .underline(true,
                                           color: Theme.primary.opacity(0.35))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 4)
                                .background(index == highlightedWord
                                            ? Theme.primary : Color.clear)
                                .clipShape(RoundedRectangle(
                                    cornerRadius: 8, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("معنى كلمة \(token)")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.layoutDirection, .leftToRight)

                phraseChips
                selectedWordCard

                if showTranslation {
                    HStack(alignment: .top, spacing: 8) {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(Theme.primary)
                            .frame(width: 3)
                        Text(line.meaningAR)
                            .font(.body).foregroundStyle(Theme.muted)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    Text("الترجمة مخفية — حاول فهم السطر بنفسك ثم أظهرها.")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
            }
        }
    }

    @ViewBuilder
    private var phraseChips: some View {
        let phrases = SceneCatalog.phrases(in: line.text, unit: unit)
        if !phrases.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("عبارات في هذا السطر — اضغطها لمعناها:")
                    .font(.caption.weight(.bold)).foregroundStyle(Theme.muted)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(phrases) { item in
                            Button {
                                selectedTerm = item.word
                                selectedMeaning = item.meaningAR
                            } label: {
                                Text(item.word)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.primary)
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 40)
                                    .background(Theme.primarySurface)
                                    .clipShape(Capsule())
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    @ViewBuilder
    private var selectedWordCard: some View {
        if let selectedTerm {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(selectedTerm)
                        .font(.headline).foregroundStyle(Theme.primary)
                        .environment(\.layoutDirection, .leftToRight)
                    IconButton(symbol: "speaker.wave.2.fill",
                               label: "انطق \(selectedTerm)") {
                        speech.speakSlowly(selectedTerm, language: unit.language)
                    }
                    Spacer(minLength: 0)
                }
                if let selectedMeaning {
                    Text(selectedMeaning).font(.subheadline)
                } else {
                    Text("معنى هذه الكلمة غير متوفر في قاموس المشهد والوحدة. اضغط «اطلب معناها واحفظها» لجلبه وحفظها في «كلماتي» \(unit.language.titleAR).")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button {
                    lookupRequest = WordTapRequest(
                        term: selectedTerm,
                        context: WordContext.make(
                            sentenceEN: line.text, sentenceAR: line.meaningAR,
                            unit: unit, sourceTitle: "مشهد حوار: \(unit.titleAR)"))
                } label: {
                    Label("اطلب معناها واحفظها في كلماتي",
                          systemImage: "plus.circle")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.primary)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 40)
                        .background(Theme.surfaceMuted)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.background)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                        style: .continuous))
        }
    }

    private func selectWord(_ token: String) {
        let term = token.trimmingCharacters(
            in: CharacterSet(charactersIn: ".,!?;:\"'()[]{}¿¡«»—–-"))
        guard !term.isEmpty else { return }
        selectedTerm = term
        selectedMeaning = SceneCatalog.wordMeaning(term, unit: unit)
    }

    // MARK: التحكم بالتشغيل

    private var controlsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    SecondaryButton(title: "السطر السابق",
                                    symbol: "chevron.right") {
                        goToLine(lineIndex - 1)
                    }
                    PrimaryButton(
                        title: isPlaying
                            ? (speech.isPaused ? "متابعة" : "إيقاف مؤقت")
                            : "تشغيل المشهد",
                        symbol: isPlaying && !speech.isPaused
                            ? "pause.fill" : "play.fill") {
                        togglePlay()
                    }
                    SecondaryButton(title: "السطر التالي",
                                    symbol: "chevron.left") {
                        goToLine(lineIndex + 1)
                    }
                }
                HStack(spacing: 8) {
                    SecondaryButton(title: "تكرار السطر",
                                    symbol: "arrow.counterclockwise") {
                        repeatMode = .line
                        playLine(fromStart: true)
                    }
                    SecondaryButton(title: "إيقاف",
                                    symbol: "stop.fill") {
                        stopPlayback()
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("سرعة النطق").font(.subheadline.bold())
                    HStack(spacing: 8) {
                        ForEach([0.75, 1.0, 1.25], id: \.self) { value in
                            ChoiceChip(
                                title: value == 1.0 ? "1× طبيعية"
                                    : (value < 1 ? "0.75× بطيئة" : "1.25× سريعة"),
                                selected: speed == value) {
                                speed = value
                                if isPlaying { playLine(fromStart: true) }
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("التكرار التلقائي").font(.subheadline.bold())
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(SceneRepeatMode.allCases, id: \.rawValue) { mode in
                                ChoiceChip(title: mode.rawValue,
                                           selected: repeatMode == mode) {
                                    repeatMode = mode
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }

    private func togglePlay() {
        if isPlaying {
            if speech.isPaused {
                speech.resume()
            } else {
                speech.pause()
            }
            return
        }
        playLine(fromStart: elapsedInLine == 0)
    }

    private func playLine(fromStart: Bool) {
        if fromStart { elapsedInLine = 0 }
        selectedTerm = nil
        selectedMeaning = nil
        isPlaying = true
        speech.speakAtSpeed(line.text, speed: speed, language: unit.language)
    }

    private func stopPlayback() {
        isPlaying = false
        elapsedInLine = 0
        speech.stop()
    }

    private func goToLine(_ index: Int) {
        let clamped = min(max(index, 0), scene.lines.count - 1)
        lineIndex = clamped
        elapsedInLine = 0
        selectedTerm = nil
        selectedMeaning = nil
        if isPlaying {
            speech.speakAtSpeed(line.text, speed: speed,
                                language: unit.language)
        }
    }

    private func tick() {
        guard isPlaying, !speech.isPaused else { return }
        elapsedInLine += 0.1
        guard elapsedInLine >= lineDuration else { return }
        switch repeatMode {
        case .line:
            playLine(fromStart: true)
        case .none, .scene:
            if lineIndex + 1 < scene.lines.count {
                lineIndex += 1
                playLine(fromStart: true)
            } else if repeatMode == .scene {
                lineIndex = 0
                playLine(fromStart: true)
            } else {
                isPlaying = false
                elapsedInLine = 0
                speech.stop()
                showLearnerTurn = true
            }
        }
    }

    // MARK: دور المتعلم

    private var learnerTurnCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "دورك الآن: قل السطر بصوتك",
                              symbol: "mic.fill")
                Text("سجّل السطر الحالي، وسيتعرف التطبيق على كلامك بـ\(store.recognitionLocale) ويُلوّن الصحيح والمفقود والمستبدل. أعد المحاولة متى شئت، وأضف أي كلمة إلى «كلماتي» \(unit.language.titleAR).")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                SentenceBlock(
                    sentence: line.text,
                    meaningAR: showTranslation ? line.meaningAR : nil,
                    context: WordContext.make(
                        sentenceEN: line.text, sentenceAR: line.meaningAR,
                        unit: unit, sourceTitle: "مشهد حوار: \(unit.titleAR)"),
                    font: .body.weight(.semibold),
                    meaningsVisible: showTranslation)
                RecordingPanel(recorder: recorder, targetText: line.text,
                               analyze: true, language: unit.language)
                AddUnknownWordButton(context: WordContext.make(
                    sentenceEN: line.text, sentenceAR: line.meaningAR,
                    unit: unit, sourceTitle: "مشهد حوار: \(unit.titleAR)"))
                if showLearnerTurn {
                    Text("انتهى المشهد. أحسنت المتابعة — الآن سجّل السطر الأخير أو ارجع لأي سطر وكرّره.")
                        .font(.caption).foregroundStyle(Theme.primary)
                }
            }
        }
    }
}

// MARK: - شخصية مرسومة برمجيًا

struct SceneCharacter: View {
    let name: String
    let isActive: Bool
    let isSpeaking: Bool
    let phase: Double
    let flip: Bool

    var body: some View {
        let bob = isSpeaking ? sin(phase * 4.0) * 3.0 : 0.0
        let armAngle = isSpeaking ? sin(phase * 5.0) * 14.0 : 4.0
        VStack(spacing: 4) {
            // فقاعة كلام للمتحدث الحالي
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isActive ? Theme.primary : Theme.surfaceMuted)
                    .frame(width: 92, height: 30)
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { dot in
                        Circle()
                            .fill(isActive ? Color.white : Theme.muted)
                            .frame(width: 6, height: 6)
                            .opacity(isSpeaking
                                     ? 0.45 + 0.55 * abs(sin(phase * 6.0 + Double(dot)))
                                     : 0.7)
                    }
                }
            }
            ZStack {
                // ذراع تتحرك أثناء الكلام
                Capsule()
                    .fill(Theme.primaryLight)
                    .frame(width: 12, height: 52)
                    .rotationEffect(.degrees(flip ? -armAngle - 18 : armAngle + 18),
                                    anchor: .top)
                    .offset(x: flip ? -30 : 30, y: 18)
                // جسم
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isActive ? Theme.primary : Theme.muted)
                    .frame(width: 62, height: 78)
                    .offset(y: 34)
                // رأس
                Circle()
                    .fill(Color(red: 242 / 255, green: 205 / 255,
                                blue: 168 / 255))
                    .frame(width: 54, height: 54)
                    .offset(y: -16)
                // شعر
                Circle()
                    .trim(from: 0.5, to: 1.0)
                    .fill(Theme.ink)
                    .frame(width: 56, height: 56)
                    .rotationEffect(.degrees(180))
                    .offset(y: -20)
                // عينان
                HStack(spacing: 12) {
                    Circle().fill(Theme.ink).frame(width: 5, height: 5)
                    Circle().fill(Theme.ink).frame(width: 5, height: 5)
                }
                .offset(y: -18)
                // فم يفتح ويغلق أثناء الكلام
                Capsule()
                    .fill(Theme.ink)
                    .frame(width: 14,
                           height: isSpeaking
                               ? 4 + abs(sin(phase * 9.0)) * 6 : 3)
                    .offset(y: -4)
            }
            .frame(width: 92, height: 132)
            .offset(y: bob)
            Text(name)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(isActive ? Theme.primary : Theme.muted)
                .environment(\.layoutDirection, .leftToRight)
        }
        .frame(width: 104)
        .accessibilityHidden(true)
    }
}

// MARK: - خلفية المشهد حسب السياق

struct SceneBackground: View {
    let context: SceneContext

    var body: some View {
        ZStack {
            Theme.primarySurface
            // أرضية
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Rectangle().fill(Theme.surfaceMuted).frame(height: 44)
            }
            contextShapes
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var contextShapes: some View {
        switch context {
        case .nature:
            ZStack {
                Circle().fill(Theme.card).frame(width: 52, height: 52)
                    .offset(x: -118, y: -64)
                Triangle().fill(Theme.primaryLight)
                    .frame(width: 150, height: 92).offset(x: -86, y: 34)
                Triangle().fill(Theme.primary)
                    .frame(width: 170, height: 108).offset(x: 92, y: 28)
            }
        case .city, .travel:
            HStack(alignment: .bottom, spacing: 8) {
                ForEach([92, 132, 76, 118, 88], id: \.self) { height in
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Theme.primaryLight.opacity(0.55))
                        .frame(width: 44, height: CGFloat(height))
                }
            }
            .offset(y: -22)
        case .market:
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.card).frame(width: 56, height: 34)
                    }
                }
                HStack(spacing: 8) {
                    ForEach(0..<4, id: \.self) { _ in
                        Circle().fill(Theme.primaryLight)
                            .frame(width: 26, height: 26)
                    }
                }
            }
            .offset(y: -58)
        case .home:
            ZStack {
                Triangle().fill(Theme.primary)
                    .frame(width: 190, height: 62).offset(y: -66)
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Theme.card).frame(width: 150, height: 96)
                    .offset(y: -8)
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Theme.primarySurface).frame(width: 44, height: 44)
                    .offset(x: -34, y: -18)
            }
        case .health:
            ZStack {
                Circle().fill(Theme.card).frame(width: 92, height: 92)
                    .offset(y: -52)
                Image(systemName: "cross.fill")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(Theme.danger)
                    .offset(y: -52)
            }
        case .technology:
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.primaryDark).frame(width: 76, height: 132)
                    .offset(y: -34)
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.card).frame(width: 62, height: 104)
                    .offset(y: -38)
                HStack(spacing: 4) {
                    ForEach([18, 34, 24, 42], id: \.self) { height in
                        Capsule().fill(Theme.primary)
                            .frame(width: 7, height: CGFloat(height))
                    }
                }
                .offset(y: -38)
            }
        case .culture:
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.card).frame(width: 168, height: 104)
                    .offset(y: -42)
                Rectangle().fill(Theme.line).frame(width: 3, height: 104)
                    .offset(y: -42)
                Circle().fill(Theme.primaryLight).frame(width: 40, height: 40)
                    .offset(x: -42, y: -56)
                Circle().fill(Theme.primary).frame(width: 28, height: 28)
                    .offset(x: 42, y: -34)
            }
        case .school, .work:
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.primaryDark).frame(width: 220, height: 104)
                    .offset(y: -48)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach([150, 110, 132], id: \.self) { width in
                        Capsule().fill(Theme.card.opacity(0.85))
                            .frame(width: CGFloat(width), height: 7)
                    }
                }
                .offset(x: -18, y: -48)
            }
        }
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
