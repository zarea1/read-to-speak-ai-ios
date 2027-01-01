import SwiftUI
import AVKit
import AVFoundation

// MARK: - Market pilot lesson (v1.5.0)
//
// One JSON lesson, five steps, one step per screen:
// Watch -> Words -> Read & Record -> Speak -> Review.
// Real video media does not exist yet: the player uses AVKit when a
// cached/downloaded/remote MP4 is available and otherwise falls back
// to a clearly labelled placeholder picture + device speech audio.

struct LessonPictureView: View {
    let picture: LessonPicture
    var aspectRatio: CGFloat = 4 / 3

    var body: some View {
        ZStack(alignment: .topLeading) {
            Image(picture.assetName)
                .resizable()
                .scaledToFill()
                .aspectRatio(aspectRatio, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .clipped()
                .accessibilityLabel(picture.altAR)
            if picture.isPlaceholder {
                Text("صورة مؤقتة — Placeholder")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.onPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Theme.primary)
                    .clipShape(Capsule())
                    .padding(8)
                    .accessibilityLabel("صورة مؤقتة بانتظار الصورة الحقيقية")
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                    style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                  style: .continuous)
            .stroke(Theme.line, lineWidth: 1))
    }
}

struct MarketPilotCard: View {
    let lesson: JSONLesson
    @EnvironmentObject private var store: ProgressStore

    var body: some View {
        let progress = store.pilotProgress(lessonID: lesson.id)
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    SectionHeader(title: "درس تجريبي: \(lesson.titleAR)",
                                  symbol: "play.rectangle.fill",
                                  subtitle: "A2 • حوالي \(lesson.estimatedMinutes) دقائق • شاهد، كلمات، اقرأ وسجّل، تحدّث، راجع")
                    LevelBadge(level: .a2)
                }
                LessonPictureView(picture: lesson.cover, aspectRatio: 16 / 9)
                EnglishText(text: lesson.titleEN,
                            font: .title3.bold(), color: Theme.primary)
                Text(lesson.goalAR)
                    .font(.subheadline).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                ProgressTrack(fraction: progress.fraction)
                Text(progress.isComplete
                     ? "أكملت الدرس التجريبي. يمكنك إعادته في أي وقت."
                     : "أنجزت \(Set(progress.completedSteps).count) من 5 خطوات.")
                    .font(.caption).foregroundStyle(Theme.muted)
                NavigationLink {
                    MarketLessonView(lesson: lesson)
                } label: {
                    PrimaryLinkLabel(
                        title: progress.completedSteps.isEmpty
                            ? "Continue lesson — ابدأ الدرس"
                            : "Continue lesson — تابع الدرس",
                        symbol: "play.fill")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("تابع درس السوق التجريبي")
            }
        }
    }
}

struct MarketLessonView: View {
    let lesson: JSONLesson
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService
    @Environment(\.dismiss) private var dismiss
    @State private var step: LessonStep = .watch
    @State private var restoredStep = false
    @State private var meaningsVisible = true
    @State private var revealedWordIDs: Set<String> = []
    @State private var reviewChecks: Set<Int> = []
    @State private var finished = false
    @StateObject private var readRecorder = RecorderService()
    @StateObject private var speakRecorder = RecorderService()

    var body: some View {
        VStack(spacing: 0) {
            progressHeader
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    stepContent
                }
                .padding(16)
            }
            footer
        }
        .appBackground()
        .navigationTitle("\(lesson.titleAR) — \(step.titleAR)")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !restoredStep else { return }
            restoredStep = true
            let saved = store.pilotProgress(lessonID: lesson.id).currentStep
            step = LessonStep(rawValue: min(max(saved, 0), 4)) ?? .watch
        }
        .onDisappear {
            speech.stop()
            if readRecorder.isRecording { readRecorder.stopRecording() }
            if speakRecorder.isRecording { speakRecorder.stopRecording() }
            readRecorder.stopPlayback()
            speakRecorder.stopPlayback()
        }
    }

    private var progressHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("الخطوة \(step.rawValue + 1) من 5")
                    .font(.caption.weight(.bold)).foregroundStyle(Theme.primary)
                Spacer()
                Text("\(step.titleAR) • \(step.titleEN)")
                    .font(.caption.weight(.bold)).foregroundStyle(Theme.muted)
            }
            ProgressTrack(fraction: Double(step.rawValue + 1) / 5)
                .accessibilityLabel("تقدم الدرس")
                .accessibilityValue("الخطوة \(step.rawValue + 1) من 5")
            HStack(spacing: 4) {
                ForEach(LessonStep.allCases) { item in
                    Button {
                        step = item
                        store.setPilotCurrentStep(item, lessonID: lesson.id)
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: store.pilotProgress(lessonID: lesson.id)
                                .completedSteps.contains(item.rawValue)
                                ? "checkmark.circle.fill" : item.symbol)
                            Text(item.titleAR).font(.caption.weight(.bold))
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(step == item ? Theme.onPrimary : Theme.primary)
                        .background(step == item ? Theme.primary : Theme.card)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                                    style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("خطوة \(item.titleAR)")
                    .accessibilityAddTraits(step == item ? [.isSelected] : [])
                }
            }
        }
        .padding(16)
        .background(Theme.background)
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .watch: watchStep
        case .words: wordsStep
        case .readRecord: readRecordStep
        case .speak: speakStep
        case .review: reviewStep
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if step.rawValue > 0 {
                SecondaryButton(title: "السابق", symbol: "chevron.right") {
                    if let previous = LessonStep(rawValue: step.rawValue - 1) {
                        step = previous
                        store.setPilotCurrentStep(previous, lessonID: lesson.id)
                    }
                }
            }
            PrimaryButton(
                title: step == .review ? "إنهاء الدرس" : "أتممت الخطوة — التالي",
                symbol: "checkmark") {
                store.completePilotStep(step, lessonID: lesson.id)
                if let next = LessonStep(rawValue: step.rawValue + 1) {
                    step = next
                } else {
                    finished = true
                }
            }
        }
        .padding(16)
        .background(Theme.background)
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.line).frame(height: 1)
        }
    }

    // MARK: Watch

    private var watchStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "1) شاهد الحوار: سارة تشتري من عمر",
                                  symbol: "play.rectangle.fill",
                                  subtitle: "فيديو تفاعلي 54 ثانية عند إضافة ملف الفيديو؛ حاليًا صورة مؤقتة + صوت الجهاز")
                    Text(lesson.goalAR)
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    InteractiveLessonVideoView(lesson: lesson)
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "تمثيل الأدوار: أنت سارة",
                                  symbol: "mic.fill",
                                  subtitle: "سجّل جمل سارة بعد المشاهدة واسمع صوتك")
                    ForEach(Array(lesson.speak.rolePlayLines.enumerated()),
                            id: \.offset) { _, line in
                        SentenceBlock(
                            sentence: line.textEN, meaningAR: line.textAR,
                            context: pilotContext(sentence: line.textEN,
                                                  meaning: line.textAR),
                            meaningsVisible: meaningsVisible)
                    }
                    MeaningsToggle(visible: $meaningsVisible)
                    RecordingPanel(
                        recorder: speakRecorder,
                        targetText: lesson.speak.rolePlayLines
                            .map(\.textEN).joined(separator: " "),
                        analyze: false, language: .english)
                }
            }
        }
    }

    // MARK: Words

    private var wordsStep: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "2) الكلمات الثماني",
                              symbol: "text.book.closed.fill",
                              subtitle: "صورة لكل كلمة ملموسة، والمعنى بالعربي، ومثال مترجم")
                ForEach(lesson.words) { word in
                    wordCard(word)
                }
            }
        }
    }

    private func wordCard(_ word: LessonWord) -> some View {
        let known = store.pilotProgress(lessonID: lesson.id)
            .knownWordIDs.contains(word.id)
        return VStack(alignment: .leading, spacing: 8) {
            LessonPictureView(picture: word.picture)
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    EnglishText(text: word.word, font: .title3.bold(),
                                color: Theme.primary)
                    Text("\(word.meaningAR) • \(word.partOfSpeechEN) • \(word.ipa)")
                        .font(.subheadline).foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                IconButton(symbol: "speaker.wave.2.fill",
                           label: "انطق \(word.word)") {
                    speech.speakNaturally("\(word.word). \(word.exampleEN)",
                                          language: .english)
                }
            }
            SentenceBlock(sentence: word.exampleEN, meaningAR: word.exampleAR,
                          context: pilotContext(sentence: word.exampleEN,
                                                meaning: word.exampleAR),
                          meaningsVisible: meaningsVisible)
            HStack(spacing: 8) {
                SecondaryButton(title: known ? "أعرفها ✓" : "علّم: أعرفها",
                                symbol: "checkmark.circle.fill") {
                    store.togglePilotKnownWord(wordID: word.id,
                                               lessonID: lesson.id)
                }
                SecondaryButton(title: "أضف إلى كلماتي",
                                symbol: "text.book.closed.fill") {
                    addToWordBank(word)
                }
            }
        }
        .padding(12)
        .background(Theme.background)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                    style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                  style: .continuous)
            .stroke(Theme.line, lineWidth: 1))
    }

    // MARK: Read & Record

    private var readRecordStep: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "3) \(lesson.readAloud.titleAR)",
                              symbol: "mic.fill",
                              subtitle: "التقييم مطابقة كلمات التعرف الصوتي بالنص، لا تحليل فونيمات")
                MeaningsToggle(visible: $meaningsVisible)
                ForEach(lesson.video.lines) { line in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(lesson.character(id: line.speaker)?.nameAR ?? line.speaker)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.primary)
                        SentenceBlock(
                            sentence: line.textEN, meaningAR: line.textAR,
                            context: pilotContext(sentence: line.textEN,
                                                  meaning: line.textAR),
                            meaningsVisible: meaningsVisible)
                    }
                }
                HStack(spacing: 8) {
                    SecondaryButton(title: "استمع بطيئًا", symbol: "tortoise.fill") {
                        speech.speakSlowly(lesson.readAloud.textEN, language: .english)
                    }
                    SecondaryButton(title: "استمع طبيعيًا",
                                    symbol: "speaker.wave.2.fill") {
                        speech.speakNaturally(lesson.readAloud.textEN, language: .english)
                    }
                }
                RecordingPanel(recorder: readRecorder,
                               targetText: lesson.readAloud.textEN,
                               analyze: true, language: .english) { analysis in
                    store.recordPilotAnalysis(analysis, lessonID: lesson.id)
                }
                let progress = store.pilotProgress(lessonID: lesson.id)
                if progress.attempts > 0 {
                    Text("محاولاتك: \(progress.attempts) • أفضل دقة كلمات: \(Int(progress.bestAccuracy * 100))٪")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
            }
        }
    }

    // MARK: Speak

    private var speakStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "4) تحدّث: مثّل دور سارة",
                                  symbol: "bubble.left.fill")
                    SentenceBlock(sentence: lesson.speak.promptEN,
                                  meaningAR: lesson.speak.promptAR,
                                  context: pilotContext(
                                    sentence: lesson.speak.promptEN,
                                    meaning: lesson.speak.promptAR),
                                  font: .body.weight(.semibold),
                                  meaningsVisible: meaningsVisible)
                    MeaningsToggle(visible: $meaningsVisible)
                    ForEach(Array(lesson.speak.rolePlayLines.enumerated()),
                            id: \.offset) { index, line in
                        HStack(alignment: .top, spacing: 8) {
                            Text("\(index + 1)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Theme.onPrimary)
                                .frame(width: 28, height: 28)
                                .background(Theme.primary)
                                .clipShape(Circle())
                            SentenceBlock(
                                sentence: line.textEN, meaningAR: line.textAR,
                                context: pilotContext(sentence: line.textEN,
                                                      meaning: line.textAR),
                                meaningsVisible: meaningsVisible)
                        }
                    }
                    RecordingPanel(
                        recorder: speakRecorder,
                        targetText: lesson.speak.rolePlayLines
                            .map(\.textEN).joined(separator: " "),
                        analyze: true, language: .english) { analysis in
                        store.recordPilotAnalysis(analysis, lessonID: lesson.id)
                    }
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "تدريب إضافي",
                                  symbol: "waveform",
                                  subtitle: "النطق والمحادثة ما زالا متاحين من داخل الدرس والتقدم")
                    NavigationLink {
                        PronunciationView()
                    } label: {
                        SecondaryLinkLabel(title: "تمارين النطق", symbol: "waveform")
                    }
                    .buttonStyle(.plain)
                    NavigationLink {
                        ConversationView()
                    } label: {
                        SecondaryLinkLabel(title: "المحادثة",
                                           symbol: "bubble.left.and.bubble.right.fill")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Review

    private var reviewStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            if finished || store.pilotProgress(lessonID: lesson.id).isComplete {
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "أكملت درس السوق التجريبي",
                                      symbol: "checkmark.circle.fill",
                                      subtitle: "تقدمك محفوظ على الجهاز، ويمكنك إعادة أي خطوة")
                        PrimaryButton(title: "عودة إلى اليوم", symbol: "house.fill") {
                            dismiss()
                        }
                    }
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "5) راجع دون النظر إلى المعنى أولًا",
                                  symbol: "arrow.triangle.2.circlepath")
                    Text(lesson.review.promptAR)
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    ForEach(lesson.words) { word in
                        HStack(spacing: 12) {
                            EnglishText(text: word.word,
                                        font: .headline, color: Theme.primary)
                            Spacer(minLength: 0)
                            if revealedWordIDs.contains(word.id) {
                                Text(word.meaningAR).font(.subheadline)
                            } else {
                                Button("أظهر المعنى") {
                                    revealedWordIDs.insert(word.id)
                                }
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Theme.primary)
                                .frame(minHeight: 44)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    SecondaryButton(title: "أضف الكلمات الثماني إلى كلماتي",
                                    symbol: "text.book.closed.fill") {
                        lesson.words.forEach(addToWordBank)
                    }
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "قائمة إتقان الدرس", symbol: "target")
                    ForEach(Array(lesson.review.checklistAR.enumerated()),
                            id: \.offset) { index, item in
                        Toggle(item, isOn: Binding(
                            get: { reviewChecks.contains(index) },
                            set: { isOn in
                                if isOn { reviewChecks.insert(index) }
                                else { reviewChecks.remove(index) }
                            }))
                        .font(.subheadline)
                        .frame(minHeight: 44)
                    }
                    Text("أنت الحكم الأخير: هل تستطيع الشراء من السوق بالإنجليزية دون قراءة الحوار؟")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
            }
        }
    }

    private func pilotContext(sentence: String, meaning: String) -> WordContext {
        WordContext(sentenceEN: sentence, sentenceAR: meaning,
                    unitID: lesson.id,
                    unitTitle: "\(lesson.titleAR) — \(lesson.titleEN)",
                    level: lesson.level, date: Date(), language: "en")
    }

    private func addToWordBank(_ word: LessonWord) {
        var personal = PersonalWord(word: word.word)
        personal.language = "en"
        personal.meaningAR = word.meaningAR
        personal.ipa = word.ipa
        personal.partOfSpeechAR = word.partOfSpeechEN
        personal.exampleEN = word.exampleEN
        personal.exampleAR = word.exampleAR
        personal.source = "درس السوق التجريبي (JSON)"
        personal.level = lesson.level
        personal.contexts = [pilotContext(sentence: word.exampleEN,
                                          meaning: word.exampleAR)]
        _ = store.mergePersonalWord(personal)
    }
}

// MARK: - Interactive video / fallback player

private struct TappedLessonWord: Identifiable {
    var id: String { word + "|" + lineID }
    let word: String
    let lineID: String
}

struct InteractiveLessonVideoView: View {
    let lesson: JSONLesson
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService

    @State private var player: AVPlayer? = nil
    @State private var isPlaying = false
    @State private var currentTime: Double = 0
    @State private var speed: Double = 1
    @State private var showEnglish = true
    @State private var showArabic = true
    @State private var tappedWord: TappedLessonWord? = nil
    @State private var activePause: LessonPauseQuestion? = nil
    @State private var selectedChoiceID: String? = nil
    @State private var shownPauseIDs: Set<String> = []
    @State private var downloadMessage: String? = nil
    @State private var isDownloading = false
    @State private var cachedVideoExists = false
    @State private var lastSpokenLineID: String? = nil

    private let ticker = Timer.publish(every: 0.1, on: .main, in: .common)
        .autoconnect()

    private var duration: Double { lesson.video.durationSeconds }
    private var currentLine: LessonLine {
        lesson.video.lines.last { currentTime >= $0.start }
            ?? lesson.video.lines[0]
    }
    private var highlightedWordIndex: Int {
        let line = currentLine
        let span = max(line.end - line.start, 0.1)
        let fraction = min(max((currentTime - line.start) / span, 0), 0.999)
        return min(Int(fraction * Double(line.words.count)),
                   max(line.words.count - 1, 0))
    }
    private var cacheURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lessons", isDirectory: true)
            .appendingPathComponent(lesson.video.localFileName)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            videoSurface
            subtitleBlock
            controls
            if let activePause {
                pauseQuestionCard(activePause)
            }
            downloadCard
        }
        .onAppear { preparePlayer() }
        .onDisappear { pauseAll() }
        .onReceive(ticker) { _ in tick() }
        .sheet(item: $tappedWord) { tapped in
            tappedWordSheet(tapped)
        }
    }

    @ViewBuilder
    private var videoSurface: some View {
        if let player {
            VideoPlayer(player: player)
                .aspectRatio(16 / 9, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                            style: .continuous))
                .accessibilityLabel("فيديو حوار السوق بين سارة وعمر")
        } else {
            ZStack(alignment: .bottomLeading) {
                LessonPictureView(picture: lesson.cover, aspectRatio: 16 / 9)
                Text("بديل مؤقت: صورة + صوت — لا يوجد فيديو حقيقي بعد")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.onPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Theme.primary)
                    .clipShape(Capsule())
                    .padding(8)
            }
        }
    }

    private var subtitleBlock: some View {
        let line = currentLine
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(lesson.character(id: line.speaker)?.nameEN ?? line.speaker)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.onPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Theme.primary)
                    .clipShape(Capsule())
                    .environment(\.layoutDirection, .leftToRight)
                Text(lesson.character(id: line.speaker)?.nameAR ?? "")
                    .font(.caption.weight(.bold)).foregroundStyle(Theme.muted)
                Spacer()
                Text("\(formatTime(currentTime)) / \(formatTime(duration))")
                    .font(.caption.monospacedDigit()).foregroundStyle(Theme.muted)
                    .environment(\.layoutDirection, .leftToRight)
            }
            if showEnglish {
                WordFlowLayout(spacing: 4, lineSpacing: 8) {
                    ForEach(Array(line.words.enumerated()), id: \.offset) { index, word in
                        Button {
                            pauseAll()
                            tappedWord = TappedLessonWord(word: word,
                                                          lineID: line.id)
                        } label: {
                            Text(word)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(index == highlightedWordIndex && isPlaying
                                                 ? Theme.onPrimary : Theme.ink)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 4)
                                .frame(minHeight: 44)
                                .background(index == highlightedWordIndex && isPlaying
                                            ? Theme.primary : Color.clear)
                                .clipShape(RoundedRectangle(cornerRadius: 8,
                                                            style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("كلمة \(word)، اضغط لمعناها")
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
                Text("اضغط أي كلمة: سيتوقف التشغيل ويظهر معناها وصورتها.")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
            if showArabic {
                Text(line.textAR)
                    .font(.body).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !showEnglish && !showArabic {
                Text("الترجمة مخفية للاختبار الذاتي.")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.background)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                    style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                  style: .continuous)
            .stroke(Theme.line, lineWidth: 1))
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 8) {
            Slider(value: Binding(
                get: { currentTime },
                set: { seek(to: $0) }), in: 0...duration)
                .accessibilityLabel("موضع الفيديو")
                .accessibilityValue("\(formatTime(currentTime)) من \(formatTime(duration))")
            HStack(spacing: 8) {
                PrimaryButton(title: isPlaying ? "إيقاف مؤقت" : "تشغيل",
                              symbol: isPlaying ? "pause.fill" : "play.fill") {
                    isPlaying ? pauseAll() : play()
                }
                SecondaryButton(title: "أعد السطر", symbol: "arrow.counterclockwise") {
                    replayLine()
                }
            }
            HStack(spacing: 8) {
                ChoiceChip(title: "0.75×", selected: speed == 0.75) {
                    setSpeed(0.75)
                }
                ChoiceChip(title: "1×", selected: speed == 1) {
                    setSpeed(1)
                }
                Spacer(minLength: 0)
                ChoiceChip(title: "EN", selected: showEnglish) {
                    showEnglish.toggle()
                }
                .accessibilityLabel("إظهار أو إخفاء الترجمة الإنجليزية")
                ChoiceChip(title: "عربي", selected: showArabic) {
                    showArabic.toggle()
                }
                .accessibilityLabel("إظهار أو إخفاء الترجمة العربية")
            }
            HStack(spacing: 8) {
                SecondaryButton(title: "السطر السابق", symbol: "chevron.right") {
                    jumpLine(offset: -1)
                }
                SecondaryButton(title: "السطر التالي", symbol: "chevron.left") {
                    jumpLine(offset: 1)
                }
            }
        }
    }

    private func pauseQuestionCard(_ question: LessonPauseQuestion) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "توقف وفكّر", symbol: "questionmark.circle.fill",
                          subtitle: "اختر ردًا واحدًا قبل متابعة الحوار")
            SentenceBlock(sentence: question.promptEN,
                          meaningAR: question.promptAR,
                          context: WordContext(sentenceEN: question.promptEN,
                                               sentenceAR: question.promptAR,
                                               unitID: lesson.id,
                                               unitTitle: lesson.titleAR,
                                               level: lesson.level,
                                               language: "en"),
                          font: .body.weight(.semibold))
            ForEach(question.choices) { choice in
                let selected = selectedChoiceID == choice.id
                Button {
                    selectedChoiceID = choice.id
                    store.answerPilotPause(questionID: question.id,
                                           choiceID: choice.id,
                                           lessonID: lesson.id)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        EnglishText(text: choice.textEN,
                                    font: .body.weight(.semibold),
                                    color: selected ? Theme.onPrimary : Theme.ink)
                        Text(choice.textAR)
                            .font(.caption)
                            .foregroundStyle(selected ? Theme.onPrimary : Theme.muted)
                        if selected {
                            Text(choice.explanationAR)
                                .font(.subheadline)
                                .foregroundStyle(Theme.onPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .background(selected
                                ? (choice.isCorrect ? Theme.success : Theme.danger)
                                : Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                                style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                              style: .continuous)
                        .stroke(Theme.line, lineWidth: 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("اختيار: \(choice.textEN)")
            }
            if selectedChoiceID != nil {
                PrimaryButton(title: "تابع الحوار", symbol: "play.fill") {
                    activePause = nil
                    selectedChoiceID = nil
                    play()
                }
            }
        }
        .padding(12)
        .background(Theme.primarySurface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner,
                                    style: .continuous))
    }

    private var downloadCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(cachedVideoExists
                 ? "الفيديو محفوظ على الجهاز ويعمل دون إنترنت."
                 : lesson.video.downloadNoteAR)
                .font(.caption).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            if let downloadMessage {
                Text(downloadMessage).font(.caption).foregroundStyle(Theme.primary)
            }
            HStack(spacing: 8) {
                SecondaryButton(
                    title: isDownloading ? "جارٍ التنزيل…" : "تنزيل الفيديو دون إنترنت",
                    symbol: "arrow.down.circle.fill") {
                    Task { await downloadVideo() }
                }
                .disabled(isDownloading || lesson.video.remoteURL == nil)
                .opacity(lesson.video.remoteURL == nil ? 0.55 : 1)
                if cachedVideoExists {
                    SecondaryButton(title: "احذف النسخة المحفوظة", symbol: "trash") {
                        deleteCachedVideo()
                    }
                }
            }
            if lesson.video.remoteURL == nil {
                Text("زر التنزيل معطّل بصراحة حتى تضيف رابط MP4 حقيقيًا في market.json.")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    private func tappedWordSheet(_ tapped: TappedLessonWord) -> some View {
        let meaning = lesson.meaning(for: tapped.word)
        let picture = lesson.picture(for: tapped.word)
        return NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    LessonPictureView(picture: picture)
                    EnglishText(text: tapped.word, font: .largeTitle.bold(),
                                color: Theme.primary)
                    Text(meaning ?? "لا يوجد معنى محفوظ لهذه الكلمة في بيانات الدرس بعد.")
                        .font(.title3).foregroundStyle(Theme.ink)
                    Text("توقف التشغيل عند ضغط الكلمة. أغلق البطاقة ثم اضغط تشغيل للمتابعة.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    PrimaryButton(title: "انطق الكلمة", symbol: "speaker.wave.2.fill") {
                        speech.speakNaturally(tapped.word, language: .english)
                    }
                    if let word = lesson.words.first(where: {
                        JSONLesson.normalized($0.word) == JSONLesson.normalized(tapped.word)
                    }) {
                        SentenceBlock(sentence: word.exampleEN,
                                      meaningAR: word.exampleAR,
                                      context: WordContext(
                                        sentenceEN: word.exampleEN,
                                        sentenceAR: word.exampleAR,
                                        unitID: lesson.id,
                                        unitTitle: lesson.titleAR,
                                        level: lesson.level, language: "en"))
                    }
                }
                .padding(16)
            }
            .appBackground()
            .navigationTitle("معنى الكلمة")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: Playback engine

    private func preparePlayer() {
        cachedVideoExists = FileManager.default.fileExists(atPath: cacheURL.path)
        if cachedVideoExists {
            player = AVPlayer(url: cacheURL)
        } else if let remote = lesson.video.remoteURL,
                  let url = URL(string: remote) {
            player = AVPlayer(url: url)
        }
        player?.rate = 0
    }

    private func play() {
        if currentTime >= duration - 0.05 {
            seek(to: 0)
            shownPauseIDs = []
        }
        isPlaying = true
        if let player {
            player.rate = Float(speed)
            player.play()
        } else {
            speakCurrentLineIfNeeded(force: true)
        }
    }

    private func pauseAll() {
        isPlaying = false
        player?.pause()
        speech.stop()
    }

    private func seek(to time: Double) {
        currentTime = min(max(time, 0), duration)
        lastSpokenLineID = nil
        player?.seek(to: CMTime(seconds: currentTime, preferredTimescale: 600))
        if isPlaying && player == nil {
            speakCurrentLineIfNeeded(force: true)
        }
    }

    private func replayLine() {
        seek(to: currentLine.start)
        play()
    }

    private func jumpLine(offset: Int) {
        let lines = lesson.video.lines
        guard let index = lines.firstIndex(where: { $0.id == currentLine.id })
        else { return }
        let target = min(max(index + offset, 0), lines.count - 1)
        seek(to: lines[target].start)
    }

    private func setSpeed(_ value: Double) {
        speed = value
        if isPlaying {
            player?.rate = Float(value)
            if player == nil { speakCurrentLineIfNeeded(force: true) }
        }
    }

    private func tick() {
        guard isPlaying, activePause == nil else { return }
        if let player {
            let seconds = player.currentTime().seconds
            if seconds.isFinite { currentTime = min(seconds, duration) }
        } else {
            currentTime = min(currentTime + 0.1 * speed, duration)
            speakCurrentLineIfNeeded()
        }
        if let question = lesson.video.pauseQuestions.first(where: {
            currentTime >= $0.atSeconds
                && !shownPauseIDs.contains($0.id)
                && store.pilotProgress(lessonID: lesson.id)
                    .answeredPauseQuestions[$0.id] == nil
        }) {
            shownPauseIDs.insert(question.id)
            activePause = question
            selectedChoiceID = nil
            pauseAll()
            return
        }
        if currentTime >= duration {
            pauseAll()
            currentTime = duration
        }
    }

    private func speakCurrentLineIfNeeded(force: Bool = false) {
        let line = currentLine
        guard force || lastSpokenLineID != line.id else { return }
        lastSpokenLineID = line.id
        speech.speakAtSpeed(line.textEN, speed: speed, language: .english)
    }

    private func downloadVideo() async {
        guard let remote = lesson.video.remoteURL,
              let url = URL(string: remote) else {
            downloadMessage = "لا يوجد رابط فيديو في market.json بعد."
            return
        }
        isDownloading = true
        downloadMessage = nil
        defer { isDownloading = false }
        do {
            let (temporaryURL, response) = try await URLSession.shared.download(from: url)
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode) else {
                downloadMessage = "فشل التنزيل: رد الخادم غير ناجح. يعمل بديل الصورة والصوت."
                return
            }
            let folder = cacheURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(
                at: folder, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: cacheURL.path) {
                try FileManager.default.removeItem(at: cacheURL)
            }
            try FileManager.default.moveItem(at: temporaryURL, to: cacheURL)
            cachedVideoExists = true
            player = AVPlayer(url: cacheURL)
            downloadMessage = "تم تنزيل الفيديو وحفظه للعمل دون إنترنت."
        } catch {
            downloadMessage = "تعذّر تنزيل الفيديو. يعمل بديل الصورة والصوت، وتقدّمك لم يتأثر."
        }
    }

    private func deleteCachedVideo() {
        pauseAll()
        try? FileManager.default.removeItem(at: cacheURL)
        cachedVideoExists = false
        player = nil
        preparePlayer()
        downloadMessage = "حُذفت النسخة المحفوظة؛ يعمل بديل الصورة والصوت أو البث عند توفر الرابط."
    }

    private func formatTime(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
