import Foundation

// MARK: - مشاهد حوار أصلية لكل وحدة
//
// كل وحدة لها مشهد حوار واحد أصلي بشخصيتين مرسومتين برمجيًا:
// - الإنجليزية (84 مشهدًا): حوار قصير مشتق آليًا وبشفافية من محتوى
//   الوحدة نفسها — عنوانها وجمل نصها بمعانيها وسؤال محادثتها وكلمة
//   نشطة منها — بصيغ افتتاح/ختام متنوعة بحسب الوحدة.
// - الإسبانية (48 مشهدًا): أسطر مؤلّفة داخل بيانات كل وحدة في
//   SpanishContent، ستة أسطر على الأقل، بترجمة عربية لكل سطر.
// لا نسخ لأي ريل أو شخصياته؛ الشخصيتان والخلفيات أصلية لهذا التطبيق.

struct DialogueScene: Identifiable {
    let unitID: String
    let language: LearningLanguage
    let context: SceneContext
    let titleTarget: String
    let titleAR: String
    let lines: [SceneLineData]
    var id: String { unitID }
    var speakerNames: [String] {
        language == .english ? ["Nora", "Karim"] : ["Lucía", "Diego"]
    }
    /// زمن تقديري بالثواني عند سرعة طبيعية (نحو 140 كلمة/دقيقة).
    var estimatedSeconds: Double {
        let words = lines.reduce(0) { $0 + $1.text.split(separator: " ").count }
        return max(6, Double(words) / 140.0 * 60.0)
    }
}

enum SceneCatalog {
    static func scene(for unit: LearningUnit) -> DialogueScene {
        if unit.language == .spanish {
            return DialogueScene(
                unitID: unit.id, language: .spanish,
                context: unit.sceneContext,
                titleTarget: unit.titleTarget, titleAR: unit.titleAR,
                lines: unit.sceneLines)
        }
        return englishScene(for: unit)
    }

    static var englishScenes: [DialogueScene] {
        Content.units.map { scene(for: $0) }
    }
    static var spanishScenes: [DialogueScene] {
        Content.spanishUnits.map { scene(for: $0) }
    }

    // MARK: اشتقاق المشهد الإنجليزي من محتوى الوحدة

    private static func englishScene(for unit: LearningUnit) -> DialogueScene {
        let sentences = unit.sentences
        func sentence(_ index: Int) -> String {
            guard !sentences.isEmpty else { return unit.textTarget }
            return sentences[min(index, sentences.count - 1)]
        }
        func meaning(_ index: Int) -> String {
            unit.sentenceMeaning(at: min(index, max(sentences.count - 1, 0)))
                ?? unit.translationAR
        }
        let question = unit.conversationQuestions.first
            ?? "What do you think about this topic?"
        let questionMeaning = unit.questionMeaning(at: 0)
            ?? "ما رأيك في هذا الموضوع؟"
        let vocab = unit.vocabulary.first
        let variant = (unit.level.index + unit.order) % 4
        let intros: [(String, String)] = [
            ("Let's talk about \(unit.titleTarget) today.",
             "لنتحدث عن «\(unit.titleAR)» اليوم."),
            ("I read a short text about \(unit.titleTarget). Can we discuss it?",
             "قرأت نصًا قصيرًا عن «\(unit.titleAR)». هل نناقشه؟"),
            ("Today's topic is \(unit.titleTarget). Where shall we start?",
             "موضوع اليوم «\(unit.titleAR)». من أين نبدأ؟"),
            ("Tell me what you learned from \(unit.titleTarget).",
             "أخبرني بما تعلّمته من «\(unit.titleAR)»."),
        ]
        let closers: [(String, String)] = [
            ("That makes sense now. Let's practise it once more.",
             "أصبح المعنى واضحًا الآن. لنتدرّب عليه مرة أخرى."),
            ("Good. Now I can use it in my own sentence.",
             "جيد. الآن أستطيع استخدامه في جملة من عندي."),
            ("Thank you. The example made it clear.",
             "شكرًا. المثال جعله واضحًا."),
            ("Great. Let's repeat the dialogue together.",
             "رائع. لنكرّر الحوار معًا."),
        ]
        var lines: [SceneLineData] = [
            SceneLineData(speaker: 0, text: intros[variant].0,
                          meaningAR: intros[variant].1),
            SceneLineData(speaker: 1, text: sentence(0), meaningAR: meaning(0)),
            SceneLineData(speaker: 0, text: question, meaningAR: questionMeaning),
            SceneLineData(speaker: 1, text: sentence(1), meaningAR: meaning(1)),
        ]
        if let vocab {
            lines.append(SceneLineData(
                speaker: 0,
                text: "What does the word \(vocab.word) mean here?",
                meaningAR: "ما معنى كلمة «\(vocab.word)» هنا؟"))
            lines.append(SceneLineData(
                speaker: 1,
                text: "In this context, think of this example: \(vocab.phrase).",
                meaningAR: "في هذا السياق تعني «\(vocab.meaningAR)»، مثل: \(vocab.phrase)."))
        } else {
            lines.append(SceneLineData(
                speaker: 0, text: sentence(2), meaningAR: meaning(2)))
            lines.append(SceneLineData(
                speaker: 1, text: closers[variant].0,
                meaningAR: closers[variant].1))
        }
        return DialogueScene(
            unitID: unit.id, language: .english,
            context: englishContext(for: unit),
            titleTarget: unit.titleTarget, titleAR: unit.titleAR,
            lines: lines)
    }

    /// خلفية المشهد من سياق الوحدة: كلمات مفتاحية في العنوان والنص.
    static func englishContext(for unit: LearningUnit) -> SceneContext {
        let haystack = (unit.titleTarget + " " + unit.textTarget).lowercased()
        let rules: [(SceneContext, [String])] = [
            (.market, ["market", "shopping", "shop", "price", "money",
                       "saving", "salary", "buy"]),
            (.health, ["health", "doctor", "sleep", "food", "exercise",
                       "vaccine", "hospital"]),
            (.travel, ["travel", "trip", "bus", "train", "airport",
                       "journey", "mountain", "river"]),
            (.technology, ["technology", "online", "digital", "algorithm",
                           "artificial intelligence", "data", "phone",
                           "media", "privacy"]),
            (.nature, ["climate", "weather", "environment", "nature",
                       "food waste", "planet"]),
            (.city, ["city", "urban", "transport", "neighbourhood",
                     "neighborhood", "housing", "street"]),
            (.culture, ["culture", "art", "language", "diplomatic",
                        "persuasion", "memory", "history"]),
            (.work, ["work", "job", "interview", "team", "leadership",
                     "negotiation", "professional", "office"]),
            (.home, ["morning", "home", "family", "weekend", "habit",
                     "house", "breakfast"]),
        ]
        for (context, keywords) in rules
        where keywords.contains(where: { haystack.contains($0) }) {
            return context
        }
        return .school
    }

    // MARK: معنى كلمة/عبارة داخل المشهد

    /// معنى عربي من مفردات الوحدة أولًا ثم قاموس المشهد الشائع،
    /// وnil عند غيابه حتى تعرض الواجهة fallback واضحًا لا معنى مختلقًا.
    static func wordMeaning(_ rawWord: String, unit: LearningUnit) -> String? {
        let key = normalizedKey(rawWord)
        guard !key.isEmpty else { return nil }
        for item in unit.vocabulary {
            if normalizedKey(item.word) == key { return item.meaningAR }
        }
        for item in unit.vocabulary {
            let phraseKey = normalizedKey(item.phrase)
            if phraseKey == key || phraseKey.split(separator: " ")
                .map(String.init).contains(key) && key.count > 3
                && normalizedKey(item.word).contains(key) {
                return item.meaningAR
            }
        }
        let dictionary = unit.language == .english
            ? englishCommonWords : spanishCommonWords
        if let meaning = dictionary[key] { return meaning }
        // صيغ جمع/تصريف بسيطة تردّ للمفرد في القاموس
        for suffix in ["es", "s"] where key.hasSuffix(suffix) {
            if let meaning = dictionary[String(key.dropLast(suffix.count))] {
                return meaning
            }
        }
        return nil
    }

    static func normalizedKey(_ raw: String) -> String {
        raw.lowercased()
            .trimmingCharacters(in: CharacterSet(
                charactersIn: ".,!?;:\"'()[]{}«»“”‘’¿¡—–-"))
            .split(separator: " ").joined(separator: " ")
    }

    /// عبارات الوحدة النشطة الظاهرة حرفيًا في سطر المشهد (قابلة للضغط).
    static func phrases(in line: String, unit: LearningUnit) -> [VocabItem] {
        let lowered = line.lowercased()
        return unit.vocabulary.filter {
            $0.word.contains(" ") && lowered.contains($0.word.lowercased())
        }
    }

    private static let englishCommonWords: [String: String] = [
        "the": "أداة التعريف (الـ)", "a": "أداة نكرة", "an": "أداة نكرة",
        "i": "أنا", "you": "أنت/أنتم", "he": "هو", "she": "هي",
        "we": "نحن", "they": "هم", "it": "هو/هي لغير العاقل",
        "is": "يكون", "are": "يكونون/تكون", "was": "كان", "were": "كانوا",
        "be": "يكون", "have": "يملك/لديه", "has": "يملك/لديه",
        "do": "يفعل", "does": "يفعل", "did": "فعل", "can": "يستطيع",
        "could": "استطاع/يمكن", "will": "سوف", "would": "كان سيـ/يود",
        "should": "ينبغي", "must": "يجب", "may": "قد/يمكن",
        "and": "و", "or": "أو", "but": "لكن", "because": "لأن",
        "so": "لذلك/جدًا", "if": "إذا", "when": "عندما/متى",
        "where": "أين/حيث", "what": "ماذا/ما", "why": "لماذا",
        "how": "كيف", "who": "من", "which": "أيّ/الذي",
        "in": "في", "on": "على", "at": "في/عند", "to": "إلى/لـ",
        "for": "لأجل/لـ", "with": "مع", "without": "دون",
        "from": "من", "of": "من/لـ (إضافة)", "about": "عن/حول",
        "after": "بعد", "before": "قبل", "during": "أثناء",
        "today": "اليوم", "now": "الآن", "then": "ثم/حينها",
        "here": "هنا", "there": "هناك", "this": "هذا", "that": "ذلك/أنّ",
        "these": "هذه/هؤلاء", "those": "تلك/أولئك",
        "my": "لي/خاصتي", "your": "لك/خاصتك", "his": "له", "her": "لها",
        "our": "لنا", "their": "لهم", "me": "ني (مفعول)", "him": "ه (مفعول)",
        "them": "هم (مفعول)", "us": "نا (مفعول)",
        "not": "لا/ليس", "no": "لا", "yes": "نعم", "very": "جدًا",
        "more": "أكثر", "most": "الأكثر/معظم", "many": "كثير",
        "much": "كثير", "some": "بعض", "any": "أيّ", "all": "كل",
        "every": "كل (واحد)", "each": "كل واحد", "other": "آخر",
        "first": "أول/أولًا", "new": "جديد", "good": "جيد",
        "let": "دع/لنـ", "lets": "لنـ (دعنا)", "let's": "لنـ (دعنا)",
        "talk": "يتحدث", "read": "يقرأ", "learn": "يتعلم",
        "learned": "تعلّم", "mean": "يعني", "word": "كلمة",
        "example": "مثال", "context": "سياق", "topic": "موضوع",
        "think": "يعتقد/يفكر", "know": "يعرف", "make": "يصنع/يجعل",
        "take": "يأخذ", "get": "يحصل/يصبح", "go": "يذهب",
        "come": "يأتي", "see": "يرى", "say": "يقول", "tell": "يخبر",
        "ask": "يسأل", "help": "يساعد", "work": "عمل/يعمل",
        "people": "ناس", "time": "وقت", "day": "يوم", "way": "طريقة",
        "life": "حياة", "world": "عالم", "thank": "يشكر",
        "thanks": "شكرًا", "please": "من فضلك", "hello": "مرحبًا",
        "great": "رائع", "clear": "واضح", "sense": "معنى/إحساس",
        "practise": "يتدرّب", "practice": "تدريب/يتدرّب",
        "repeat": "يكرر", "together": "معًا", "once": "مرة واحدة",
        "again": "مجددًا", "own": "خاص/من عنده", "sentence": "جملة",
    ]

    private static let spanishCommonWords: [String: String] = [
        "el": "أداة تعريف للمذكر", "la": "أداة تعريف للمؤنث",
        "los": "أداة تعريف لجمع المذكر", "las": "أداة تعريف لجمع المؤنث",
        "un": "أداة نكرة للمذكر", "una": "أداة نكرة للمؤنث",
        "yo": "أنا", "tú": "أنت", "él": "هو", "ella": "هي",
        "nosotros": "نحن", "vosotros": "أنتم (إسبانيا)",
        "ellos": "هم", "ellas": "هنّ", "usted": "حضرتك (رسمي)",
        "soy": "أكون (هوية)", "eres": "تكون", "es": "يكون/هي",
        "somos": "نكون", "son": "يكونون", "estoy": "أنا (حالة/مكان)",
        "está": "هو/هي (حالة/مكان)", "están": "هم (حالة/مكان)",
        "tengo": "لديّ", "tienes": "لديك", "tiene": "لديه/لديها",
        "hay": "يوجد", "y": "و", "o": "أو", "pero": "لكن",
        "porque": "لأن", "si": "إذا", "sí": "نعم", "no": "لا",
        "cuando": "عندما", "donde": "حيث", "dónde": "أين",
        "qué": "ماذا/ما", "cómo": "كيف", "cuándo": "متى",
        "cuánto": "كم", "quién": "من", "por": "بسبب/عبر/لأجل",
        "para": "لأجل/لـ", "con": "مع", "sin": "دون", "de": "من/لـ",
        "en": "في", "a": "إلى", "al": "إلى الـ (a+el)",
        "del": "من الـ (de+el)", "muy": "جدًا", "más": "أكثر",
        "menos": "أقل", "mucho": "كثير", "poco": "قليل",
        "hoy": "اليوم", "ahora": "الآن", "mañana": "غدًا/صباح",
        "ayer": "أمس", "siempre": "دائمًا", "nunca": "أبدًا",
        "también": "أيضًا", "ya": "بالفعل/الآن", "todavía": "ما زال/بعد",
        "aquí": "هنا", "allí": "هناك", "esto": "هذا", "eso": "ذلك",
        "mi": "لي/خاصتي", "tu": "لك/خاصتك", "su": "له/لها/لهم",
        "me": "ني/لي", "te": "ك/لك", "se": "نفسه (انعكاسي)",
        "gracias": "شكرًا", "hola": "مرحبًا", "bien": "جيد/بخير",
        "bueno": "جيد", "buenos": "طيبة (تحية)", "buenas": "طيبة (تحية)",
        "quiero": "أريد", "quieres": "تريد", "puedo": "أستطيع",
        "puede": "يستطيع", "voy": "أذهب/سأـ", "va": "يذهب",
        "vamos": "نذهب/هيا", "hacer": "يفعل/يصنع", "hace": "يفعل",
        "decir": "يقول", "dice": "يقول", "ver": "يرى", "saber": "يعرف",
        "conocer": "يعرف (شخصًا/مكانًا)", "pensar": "يعتقد/يفكر",
        "creo": "أعتقد", "claro": "طبعًا/واضح", "perfecto": "ممتاز",
        "favor": "فضل (por favor: من فضلك)", "perdone": "عفوًا",
        "día": "يوم", "días": "أيام", "noche": "ليل", "casa": "بيت",
        "tiempo": "وقت/طقس", "año": "سنة", "vida": "حياة",
        "gente": "ناس", "persona": "شخص", "cosa": "شيء",
        "ejemplo": "مثال", "palabra": "كلمة", "frase": "جملة/عبارة",
    ]
}
