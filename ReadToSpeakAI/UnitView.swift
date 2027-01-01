import SwiftUI

struct UnitView: View {
    let unit: LearningUnit
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var speech: SpeechService
    @StateObject private var recorder = RecorderService()
    @StateObject private var speakRecorder = RecorderService()
    @State private var step: UnitStep = .listen
    @State private var meaningsVisible = true
    @State private var shadowIndex = 0
    @State private var reviewDone = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                sceneCard
                canDoCard
                stepBar
                stepContent
                navigationButtons
            }
            .padding(16)
        }
        .appBackground()
        .navigationTitle(unit.titleAR)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            speech.stop()
            // إيقاف آمن يحفظ التسجيل ولا يرميه عند مغادرة الشاشة
            if recorder.isRecording { recorder.stopRecording() }
            if speakRecorder.isRecording { speakRecorder.stopRecording() }
            recorder.stopPlayback()
            speakRecorder.stopPlayback()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                LevelBadge(level: unit.level)
                Text("الوحدة \(unit.order) من \(Content.units(for: unit.level, language: unit.language).count) • \(unit.language.titleNative)")
                    .font(.caption).foregroundStyle(Theme.muted)
                Spacer()
                if store.progress(for: unit).isMastered {
                    Label("متقنة", systemImage: "checkmark.circle.fill")
                        .font(.caption.bold()).foregroundStyle(Theme.success)
                } else if store.progress(for: unit).isComplete {
                    Label("مكتملة", systemImage: "checkmark.circle.fill")
                        .font(.caption.bold()).foregroundStyle(Theme.primary)
                }
            }
            EnglishText(text: unit.titleEN, font: .title2.bold(), color: Theme.primary)
            Text("\(unit.titleAR) • \(unit.wordCount) كلمة • \(unit.vocabulary.count) كلمات نشطة")
                .font(.subheadline).foregroundStyle(Theme.muted)
            Text("اضغط أي كلمة في جمل الدرس لتعرف معناها وتُحفظ في «كلماتي» \(unit.language.titleAR) بسياقها، وتحت كل جملة معناها بالعربي.")
                .font(.caption).foregroundStyle(Theme.muted)
            AddUnknownWordButton(context: WordContext.make(
                sentenceEN: "", unit: unit))
        }
    }

    private var sceneCard: some View {
        let scene = SceneCatalog.scene(for: unit)
        return Card {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeader(title: "مشهد حوار الوحدة", symbol: "person.2.wave.2.fill")
                Text("مشهد أصلي بشخصيتين مرسومتين (\(scene.speakerNames[0]) و\(scene.speakerNames[1])) في سياق «\(scene.context.titleAR)»: \(scene.lines.count) أسطر، كل كلمة قابلة للضغط ومعناها تحتها، وترجمة كاملة وسرعات وتكرار، ثم دورك في التسجيل والتحليل.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                NavigationLink {
                    ScenePlayerView(unit: unit)
                } label: {
                    PrimaryLinkLabel(title: "افتح مشهد الحوار",
                                     symbol: "play.rectangle.fill")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var canDoCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeader(title: "هدف الوحدة (Can-do)", symbol: "target")
                Text(unit.syllabus.canDoAR).font(.subheadline)
                Text(unit.language == .english
                     ? unit.level.equivalentsAR
                     : "CEFR \(unit.level.rawValue) • DELE \(unit.level.rawValue) (مقابلات استرشادية لا شهادة رسمية)")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    private var stepBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(UnitStep.allCases, id: \.rawValue) { item in
                    Button { step = item } label: {
                        VStack(spacing: 4) {
                            Image(systemName: store.progress(for: unit).completedSteps.contains(item.rawValue)
                                  ? "checkmark.circle.fill" : item.symbol)
                            Text(item.titleAR).font(.caption.bold())
                        }
                        .frame(width: 74)
                        .padding(.vertical, 8)
                        .foregroundStyle(step == item ? Theme.onPrimary : Theme.primary)
                        .background(step == item ? Theme.primary : Theme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Theme.line.opacity(0.4), lineWidth: 1))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .listen: listenStep
        case .shadow: shadowStep
        case .readAloud: readAloudStep
        case .vocabulary: vocabularyStep
        case .speak: speakStep
        case .review: reviewStep
        }
    }

    private var navigationButtons: some View {
        HStack(spacing: 12) {
            if step.rawValue > 0 {
                SecondaryButton(title: "السابق", symbol: "chevron.right") {
                    if let previous = UnitStep(rawValue: step.rawValue - 1) { step = previous }
                }
            }
            PrimaryButton(title: step == .review ? "إنهاء الوحدة" : "أتممت الخطوة — التالي",
                          symbol: "checkmark") {
                store.completeStep(step.rawValue, unit: unit)
                if let next = UnitStep(rawValue: step.rawValue + 1) {
                    step = next
                }
            }
        }
    }

    private func taskBox(title: String, symbol: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol)
                .font(.subheadline.bold()).foregroundStyle(Theme.primary)
            Text(text).font(.subheadline).foregroundStyle(Theme.ink)
        }
        .padding(Theme.Space.inner)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.background)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
    }

    // MARK: Listen

    private var listenStep: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "1) استمع أولًا دون قراءة، ثم استمع وأنت تتابع النص", symbol: "ear.fill")
                taskBox(title: "مهمة الاستماع", symbol: "ear.badge.waveform",
                        text: unit.syllabus.listeningTaskAR)
                MeaningsToggle(visible: $meaningsVisible)
                ForEach(Array(unit.sentences.enumerated()), id: \.offset) { index, sentence in
                    SentenceBlock(
                        sentence: sentence,
                        meaningAR: unit.sentenceMeaning(at: index),
                        context: WordContext.make(
                            sentenceEN: sentence,
                            sentenceAR: unit.sentenceMeaning(at: index) ?? "",
                            unit: unit),
                        meaningsVisible: meaningsVisible)
                }
                HStack(spacing: 8) {
                    SecondaryButton(title: "بطيء", symbol: "tortoise.fill") { speech.speakSlowly(unit.textEN, language: unit.language) }
                    SecondaryButton(title: "طبيعي", symbol: "speaker.wave.2.fill") { speech.speakNaturally(unit.textEN, language: unit.language) }
                    SecondaryButton(title: "سريع", symbol: "hare.fill") { speech.speakFast(unit.textEN, language: unit.language) }
                }
                if speech.isSpeaking {
                    HStack(spacing: 8) {
                        SecondaryButton(title: speech.isPaused ? "متابعة الصوت" : "إيقاف مؤقت",
                                        symbol: speech.isPaused ? "play.fill" : "pause.fill") {
                            if speech.isPaused { speech.resume() } else { speech.pause() }
                        }
                        SecondaryButton(title: "إيقاف الصوت", symbol: "stop.fill") { speech.stop() }
                    }
                }
                taskBox(title: "مهمة القراءة", symbol: "book.fill",
                        text: unit.syllabus.readingTaskAR)
            }
        }
    }

    // MARK: Shadow

    private var shadowStep: some View {
        let sentences = unit.sentences
        let index = min(shadowIndex, max(sentences.count - 1, 0))
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "2) قلّد كالظل: استمع للجملة وكرّرها فورًا بنفس الإيقاع", symbol: "person.wave.2.fill")
                taskBox(title: "تركيز النطق في هذه الوحدة", symbol: "waveform",
                        text: unit.syllabus.pronunciationAR)
                Text("الجملة \(index + 1) من \(sentences.count)")
                    .font(.caption).foregroundStyle(Theme.muted)
                if sentences.indices.contains(index) {
                    SentenceBlock(
                        sentence: sentences[index],
                        meaningAR: unit.sentenceMeaning(at: index),
                        context: WordContext.make(
                            sentenceEN: sentences[index],
                            sentenceAR: unit.sentenceMeaning(at: index) ?? "",
                            unit: unit),
                        font: .title3.weight(.semibold), color: Theme.primary,
                        meaningsVisible: meaningsVisible)
                    MeaningsToggle(visible: $meaningsVisible)
                    HStack(spacing: 8) {
                        SecondaryButton(title: "بطيء", symbol: "tortoise.fill") { speech.speakSlowly(sentences[index], language: unit.language) }
                        SecondaryButton(title: "طبيعي", symbol: "speaker.wave.2.fill") { speech.speakNaturally(sentences[index], language: unit.language) }
                    }
                }
                HStack(spacing: 8) {
                    SecondaryButton(title: "الجملة السابقة", symbol: "chevron.right") {
                        shadowIndex = max(0, index - 1)
                    }
                    SecondaryButton(title: "الجملة التالية", symbol: "chevron.left") {
                        shadowIndex = min(sentences.count - 1, index + 1)
                    }
                }
                Text("نصيحة: لا تنتظر انتهاء الجملة كاملة؛ ابدأ التكرار بعد كلمتين أو ثلاث وطابِق النبر والتنغيم.")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    // MARK: Read aloud + analysis

    private var readAloudStep: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "3) اقرأ النص كاملًا بصوت عالٍ وسجّل صوتك", symbol: "mic.fill")
                MeaningsToggle(visible: $meaningsVisible)
                ForEach(Array(unit.sentences.enumerated()), id: \.offset) { index, sentence in
                    SentenceBlock(
                        sentence: sentence,
                        meaningAR: unit.sentenceMeaning(at: index),
                        context: WordContext.make(
                            sentenceEN: sentence,
                            sentenceAR: unit.sentenceMeaning(at: index) ?? "",
                            unit: unit),
                        meaningsVisible: meaningsVisible)
                }
                RecordingPanel(recorder: recorder, targetText: unit.textEN,
                               analyze: true, language: unit.language) { result in
                    store.recordAnalysis(result, unit: unit)
                }
                Text("يُطلب إذن الميكروفون ثم إذن التعرف على الكلام قبل التسجيل. رفض إذن التعرف لا يمنعك من التسجيل والاستماع والمقارنة بنفسك.")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    // MARK: Vocabulary + grammar

    private var vocabularyStep: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "4) فعّل الكلمات: انطقها، واصنع جملة من عندك لكل كلمة", symbol: "text.book.closed.fill")
                taskBox(title: "تركيز القواعد في هذه الوحدة", symbol: "textformat.abc",
                        text: unit.syllabus.grammarAR)
                ForEach(unit.vocabulary) { item in
                    HStack(alignment: .top, spacing: 12) {
                        IconButton(symbol: "speaker.wave.2.fill",
                                   label: "انطق \(item.word)") {
                            speech.speakNaturally("\(item.word). \(item.phrase).", language: unit.language)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            TappableSentence(
                                sentence: item.word,
                                context: WordContext.make(
                                    sentenceEN: item.phrase, unit: unit),
                                font: .headline, color: Theme.primary)
                            Text(item.meaningAR).font(.subheadline)
                            TappableSentence(
                                sentence: item.phrase,
                                context: WordContext.make(
                                    sentenceEN: item.phrase, unit: unit),
                                font: .caption, color: Theme.muted)
                            if !item.exampleAR.isEmpty {
                                Text(item.exampleAR)
                                    .font(.caption).foregroundStyle(Theme.muted)
                            }
                            if let mastery = store.vocabMastery[item.word], mastery > 0 {
                                Text("إتقان: \(mastery)/5"
                                     + (store.reviewDue[item.word].map { " • مراجعة: \($0)" } ?? ""))
                                    .font(.caption).foregroundStyle(Theme.primary)
                            }
                        }
                        Spacer()
                        Button {
                            store.toggleKnown(word: item.word)
                        } label: {
                            Image(systemName: store.knownWords.contains(item.word)
                                  ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(store.knownWords.contains(item.word) ? Theme.success : Theme.muted)
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("أتقنت هذه الكلمة")
                    }
                    .padding(Theme.Space.inner)
                    .background(Theme.background)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
                }
                Text("علّم ✓ فقط عندما تستطيع استخدام الكلمة في جملة من عندك دون النظر إلى معناها. الإتقان يُبنى بالاستخدام المتكرر عبر مراجعات متباعدة.")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    // MARK: Speak + writing

    private var speakStep: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "5) تحدّث واكتب: أجب بصوت عالٍ، ثم اكتب خلاصة إجابتك", symbol: "bubble.left.fill")
                taskBox(title: "مهمة المحادثة", symbol: "bubble.left.and.bubble.right.fill",
                        text: unit.syllabus.speakingTaskAR)
                MeaningsToggle(visible: $meaningsVisible)
                ForEach(Array(unit.conversationQuestions.enumerated()),
                        id: \.offset) { qIndex, question in
                    VStack(alignment: .leading, spacing: 8) {
                        SentenceBlock(
                            sentence: question,
                            meaningAR: unit.questionMeaning(at: qIndex),
                            context: WordContext.make(
                                sentenceEN: question,
                                sentenceAR: unit.questionMeaning(at: qIndex) ?? "",
                                unit: unit),
                            font: .body.weight(.semibold),
                            meaningsVisible: meaningsVisible)
                        TextField("اكتب إجابتك هنا بعد قولها بصوت عالٍ… (تُحفظ تلقائيًا)",
                                  text: Binding(
                                    get: { store.speakAnswer(for: unit, question: question) },
                                    set: { store.setSpeakAnswer($0, for: unit, question: question) }
                                  ), axis: .vertical)
                            .lineLimit(2...4)
                            .padding(12)
                            .background(Theme.background)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    .padding(12)
                    .background(Theme.card)
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Theme.line.opacity(0.35), lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                RecordingPanel(recorder: speakRecorder, targetText: unit.textEN,
                               analyze: false, language: unit.language)
                Text("سجّل إجابتك واسمعها: هل الجمل كاملة؟ هل استخدمت كلمة نشطة واحدة على الأقل؟")
                    .font(.caption).foregroundStyle(Theme.muted)
                Divider()
                taskBox(title: "مهمة الكتابة", symbol: "pencil.line",
                        text: unit.syllabus.writingTaskAR)
                TextField(unit.language == .english
                          ? "اكتب هنا بالإنجليزية… (يُحفظ تلقائيًا ويُصدَّر مع تقدمك)"
                          : "اكتب هنا بالإسبانية… (يُحفظ تلقائيًا ويُصدَّر مع تقدمك)",
                          text: Binding(
                            get: { store.writingAnswer(for: unit) },
                            set: { store.setWritingAnswer($0, for: unit) }
                          ), axis: .vertical)
                    .lineLimit(4...10)
                    .padding(12)
                    .background(Theme.background)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .environment(\.layoutDirection, .leftToRight)
                Text("عدد كلمات كتابتك: \(store.writingAnswer(for: unit).split(separator: " ").count)")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    // MARK: Review

    private var reviewStep: some View {
        let progress = store.progress(for: unit)
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "6) راجع واختم بصوت عالٍ", symbol: "arrow.triangle.2.circlepath")
                Text(unit.reviewPromptAR).font(.body)
                taskBox(title: "خطة المراجعة المتباعدة", symbol: "calendar.badge.clock",
                        text: unit.syllabus.reviewPlanAR)
                Divider()
                Text("تذكّر الكلمات النشطة دون النظر إلى معانيها:")
                    .font(.subheadline.bold()).foregroundStyle(Theme.primary)
                ForEach(unit.vocabulary) { item in
                    HStack {
                        TappableSentence(
                            sentence: item.word,
                            context: WordContext.make(
                                sentenceEN: item.phrase, unit: unit),
                            font: .subheadline.weight(.semibold))
                        Spacer()
                        Text(store.knownWords.contains(item.word)
                             ? "متقنة ✓ (\(store.vocabMastery[item.word] ?? 0)/5)"
                             : "تحتاج تدريبًا")
                            .font(.caption)
                            .foregroundStyle(store.knownWords.contains(item.word) ? Theme.success : Theme.danger)
                    }
                }
                if progress.attempts > 0 {
                    Text("أفضل دقة قراءة في هذه الوحدة: \(Int(progress.bestAccuracy * 100))٪ من \(progress.attempts) محاولة.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                }
                taskBox(title: "معايير إتقان المستوى", symbol: "checkmark.circle.fill",
                        text: unit.syllabus.masteryAR)
                Toggle("أعدت قراءة النص كاملًا بصوت عالٍ اليوم", isOn: $reviewDone)
                    .font(.subheadline)
                SecondaryButton(title: "استمع للنص مرة أخيرة", symbol: "speaker.wave.2.fill") {
                    speech.speakNaturally(unit.textEN, language: unit.language)
                }
            }
        }
    }
}
