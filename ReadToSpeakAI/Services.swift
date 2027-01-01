import Foundation

// طبقة المحادثة والتصحيح AI فقط. الصوت في AudioServices.swift،
// والتعرف على الكلام في Transcriber.swift، والتحليل في Analyzer.swift.

// MARK: - طبقة المحادثة والتصحيح AI
//
// حدّ صريح وصادق: لا يوجد أي مفتاح API داخل التطبيق، ولا يمكن وضعه بأمان في
// تطبيق يُوزَّع على الهواتف (أي مفتاح مضمّن يمكن استخراجه). المحادثة الذكية
// الحقيقية تحتاج خادمًا وسيطًا (خادم موقع Read to Speak AI) يحتفظ بالمفتاح
// ويتحقق من المستخدم ويحدّ من الاستخدام. التطبيق يرسل نص المحادثة فقط إلى
// عنوان الخادم الذي يضبطه أحمد في الإعدادات. عند غياب الخادم أو فشل الاتصال
// يعمل مدرّب محلي شفاف بقواعد تصحيح محدودة وأسئلة متابعة جاهزة، ويُعلن ذلك
// في الواجهة ولا يدّعي أنه ذكاء اصطناعي سحابي.

struct AIReply {
    let reply: String
    let correction: String?
    let isLocalFallback: Bool
}

protocol ConversationService {
    func reply(history: [ChatMessage], level: CEFRLevel,
               language: LearningLanguage) async -> AIReply
}

/// خادم الموقع: POST {messages:[{role,content}], level} ← {reply, correction?, better?}
struct RemoteConversationService: ConversationService {
    let endpoint: URL

    func reply(history: [ChatMessage], level: CEFRLevel,
               language: LearningLanguage) async -> AIReply {
        do {
            var request = URLRequest(url: endpoint, timeoutInterval: 25)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let messages = history.suffix(12).map {
                ["role": $0.role == .user ? "user" : "assistant", "content": $0.text]
            }
            let body: [String: Any] = ["messages": Array(messages),
                                       "level": level.rawValue,
                                       "language": language.rawValue,
                                       "app": "ReadToSpeakAI-iOS",
                                       "version": "1.4.0"]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let reply = json["reply"] as? String, !reply.isEmpty else {
                throw URLError(.badServerResponse)
            }
            let correction = (json["correction"] as? String) ?? (json["better"] as? String)
            return AIReply(reply: reply, correction: correction, isLocalFallback: false)
        } catch {
            return await LocalTutorService().reply(history: history, level: level,
                                                   language: language)
        }
    }
}

/// مدرّب محلي شفاف: تصحيحات قاعدية شائعة + أسئلة متابعة. ليس نموذج لغة.
struct LocalTutorService: ConversationService {
    private static let fixes: [(String, String, String)] = [
        ("i am agree", "I agree", "لا نستخدم am قبل agree؛ نقول I agree."),
        ("i am not agree", "I do not agree", "النفي هنا do not agree."),
        ("more better", "better", "better وحدها تكفي دون more."),
        ("discuss about", "discuss", "discuss يأتي بعدها المفعول مباشرة دون about."),
        ("depend of", "depend on", "التركيب الصحيح depend on."),
        ("married with", "married to", "التركيب الصحيح married to."),
        ("i have went", "I have gone", "بعد have نستخدم gone لا went."),
        ("yesterday i go", "yesterday I went", "مع yesterday نستخدم الماضي went."),
        ("he don't", "he doesn't", "مع he/she/it نستخدم doesn't."),
        ("she don't", "she doesn't", "مع he/she/it نستخدم doesn't."),
        ("i didn't went", "I didn't go", "بعد didn't نستخدم الفعل الأساسي go."),
        ("informations", "information", "information لا تُجمع بـ s."),
        ("advices", "advice", "advice لا تُجمع بـ s."),
        ("i am boring", "I am bored", "bored لشعورك، وboring لوصف الشيء الممل."),
        ("since two years", "for two years", "مع مدة زمنية نستخدم for، ومع نقطة بداية since.")
    ]

    func reply(history: [ChatMessage], level: CEFRLevel,
               language: LearningLanguage) async -> AIReply {
        if language == .spanish {
            return spanishReply(history: history)
        }
        let last = history.last(where: { $0.role == .user })?.text ?? ""
        let lower = last.lowercased()
        var correction: String? = nil
        for (wrong, right, why) in Self.fixes where lower.contains(wrong) {
            correction = "قل: “\(right)” — \(why)"
            break
        }
        if correction == nil, last.contains(" i ") || last.hasPrefix("i ") {
            correction = "تذكير: ضمير المتكلم يُكتب دائمًا بحرف كبير: I."
        }
        let followUp: String
        if lower.contains("work") || lower.contains("job") {
            followUp = "Interesting. What part of your work do you enjoy the most, and why?"
        } else if lower.contains("travel") || lower.contains("trip") {
            followUp = "That sounds memorable. What surprised you most during that trip?"
        } else if lower.contains("learn") || lower.contains("english") || lower.contains("study") {
            followUp = "Good. Which skill feels hardest for you right now: listening, speaking, reading, or writing?"
        } else if lower.contains("family") || lower.contains("friend") {
            followUp = "Tell me more about them. What do you usually do together?"
        } else if last.split(separator: " ").count < 6 {
            followUp = "Can you say that in a longer sentence? Try adding because, but, or so."
        } else {
            let bank = [
                "I see. Can you give me a real example of that?",
                "Why do you think so? Explain your reason.",
                "What happened next? Continue the story.",
                "How would your life change if that were different?",
                "That is a clear point. What is the opposite opinion?"
            ]
            let seed = last.unicodeScalars.reduce(0) { $0 + Int($1.value) }
            followUp = bank[seed % bank.count]
        }
        let prefix = correction == nil ? "Good sentence. " : "Almost there. "
        return AIReply(reply: prefix + followUp, correction: correction, isLocalFallback: true)
    }
}

    /// مدرّب إسباني محلي شفاف: تصحيحات قاعدية شائعة وأسئلة متابعة.
    private func spanishReply(history: [ChatMessage]) -> AIReply {
        let last = history.last(where: { $0.role == .user })?.text ?? ""
        let lower = last.lowercased()
        let fixes: [(String, String, String)] = [
            ("yo es", "yo soy", "مع yo نستخدم soy لا es."),
            ("yo tiene", "yo tengo", "مع yo نستخدم tengo."),
            ("me llamo es", "me llamo", "me llamo تكفي دون es بعدها."),
            ("soy de egipto y vivo en", "soy de Egipto y vivo en", "أسماء البلدان بحرف كبير: Egipto."),
            ("ayer voy", "ayer fui", "مع ayer نستخدم الماضي fui."),
            ("más mejor", "mejor", "mejor وحدها تكفي دون más."),
            ("depende de", "depende de", "التركيب الصحيح depende de."),
            ("estoy acuerdo", "estoy de acuerdo", "التركيب الكامل estoy de acuerdo."),
            ("tengo hambre mucho", "tengo mucha hambre", "mucha قبل الاسم المؤنث hambre."),
            ("la problema", "el problema", "problema مذكر رغم انتهائه بـa: el problema."),
        ]
        var correction: String? = nil
        for (wrong, right, why) in fixes where lower.contains(wrong) {
            if wrong != right {
                correction = "قل: «\(right)» — \(why)"
                break
            }
        }
        let followUp: String
        if lower.contains("trabajo") || lower.contains("empleo") {
            followUp = "Interesante. ¿Qué parte de tu trabajo disfrutas más y por qué?"
        } else if lower.contains("viaje") || lower.contains("viajé") {
            followUp = "Suena memorable. ¿Qué te sorprendió más en ese viaje?"
        } else if lower.contains("aprender") || lower.contains("español")
                    || lower.contains("estudiar") {
            followUp = "Bien. ¿Qué te cuesta más ahora: escuchar, hablar, leer o escribir?"
        } else if lower.contains("familia") || lower.contains("amigo") {
            followUp = "Cuéntame más de ellos. ¿Qué hacéis juntos normalmente?"
        } else if last.split(separator: " ").count < 6 {
            followUp = "¿Puedes decirlo en una frase más larga? Prueba con porque, pero o entonces."
        } else {
            let bank = [
                "Entiendo. ¿Puedes darme un ejemplo real?",
                "¿Por qué piensas eso? Explica tu razón.",
                "¿Qué pasó después? Continúa la historia.",
                "¿Cómo cambiaría tu vida si fuera distinto?",
                "Es un punto claro. ¿Cuál es la opinión contraria?",
            ]
            let seed = last.unicodeScalars.reduce(0) { $0 + Int($1.value) }
            followUp = bank[seed % bank.count]
        }
        let prefix = correction == nil ? "Buena frase. " : "Casi. "
        return AIReply(reply: prefix + followUp, correction: correction,
                       isLocalFallback: true)
    }

enum ConversationFactory {
    static func service(serverURLString: String) -> ConversationService {
        let trimmed = serverURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed), url.scheme == "https" {
            return RemoteConversationService(endpoint: url)
        }
        return LocalTutorService()
    }
}
