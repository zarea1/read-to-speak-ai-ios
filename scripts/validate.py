#!/usr/bin/env python3
"""تحقق محلي من مشروع Read to Speak AI iOS دون مترجم Swift."""
import json
import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
errors = []
notes = []


def check(cond, msg):
    if cond:
        notes.append(f"OK   {msg}")
    else:
        errors.append(msg)
        notes.append(f"FAIL {msg}")


# ملفات أساسية
for rel in [
    "project.yml", "README.md", "docs/AI-SERVER.md",
    ".github/workflows/build-unsigned-ipa.yml",
    "ReadToSpeakAI/ReadToSpeakAIApp.swift", "ReadToSpeakAI/Models.swift",
    "ReadToSpeakAI/Content.swift", "ReadToSpeakAI/ContentExpansion.swift",
    "ReadToSpeakAI/Curriculum.swift", "ReadToSpeakAI/Services.swift",
    "ReadToSpeakAI/AudioServices.swift", "ReadToSpeakAI/Transcriber.swift",
    "ReadToSpeakAI/Analyzer.swift", "ReadToSpeakAI/SyncCoding.swift",
    "ReadToSpeakAI/Store.swift", "ReadToSpeakAI/Theme.swift",
    "ReadToSpeakAI/Views.swift", "ReadToSpeakAI/UnitView.swift",
    "ReadToSpeakAI/PracticeViews.swift", "ReadToSpeakAI/RecordingViews.swift",
    "ReadToSpeakAI/LevelTestView.swift", "ReadToSpeakAI/PrivacyInfo.xcprivacy",
    "ReadToSpeakAI/SentenceMeanings.swift", "ReadToSpeakAI/SentenceViews.swift",
    "ReadToSpeakAI/WordBank.swift", "ReadToSpeakAI/WordBankViews.swift",
    "ReadToSpeakAI/SpanishContent.swift", "ReadToSpeakAI/Scenes.swift",
    "ReadToSpeakAI/ScenePlayerView.swift", "ReadToSpeakAI/LessonModels.swift",
    "ReadToSpeakAI/MarketLessonView.swift",
    "ReadToSpeakAI/Resources/Lessons/market.json", "docs/MARKET-PILOT.md",
    "scripts/test_market_pilot.py",
    "scripts/test_wordbank.py", "scripts/test_languages.py",
    "scripts/test_analyzer.py", "scripts/test_sync.py", "docs/SYNC.md",
    "CHANGELOG.md",
    "ReadToSpeakAI/Assets.xcassets/AppIcon.appiconset/icon-1024.png",
    "ReadToSpeakAI/Assets.xcassets/HeroReading.imageset/HeroReading.jpg",
    "ReadToSpeakAI/Assets.xcassets/HeroReading.imageset/Contents.json",
    "ReadToSpeakAI/Assets.xcassets/ConversationPhoto.imageset/ConversationPhoto.jpg",
    "ReadToSpeakAI/Assets.xcassets/ConversationPhoto.imageset/Contents.json",
    "ReadToSpeakAI/Assets.xcassets/AppIcon.appiconset/Contents.json",
    "ReadToSpeakAI/Assets.xcassets/LogoMark.imageset/LogoMark.png",
    "ReadToSpeakAI/Assets.xcassets/LogoMark.imageset/Contents.json",
    "ReadToSpeakAI/Assets.xcassets/LaunchBackground.colorset/Contents.json",
]:
    check((ROOT / rel).exists(), f"exists {rel}")

# project.yml: هوية وإصدار وأذونات
yml = (ROOT / "project.yml").read_text(encoding="utf-8")
check("com.ahmed.readtospeakai" in yml, "bundle id com.ahmed.readtospeakai")
check('MARKETING_VERSION: "1.5.0"' in yml, "marketing version 1.5.0")
check('CURRENT_PROJECT_VERSION: "6"' in yml, "build 6")
check("NSMicrophoneUsageDescription" in yml, "microphone usage description")
check("NSSpeechRecognitionUsageDescription" in yml, "speech recognition usage description")

# workflow
wf = (ROOT / ".github/workflows/build-unsigned-ipa.yml").read_text(encoding="utf-8")
check("macos-" in wf, "workflow runs on macOS")
check("ReadToSpeakAI-v1.5.0-build6-unsigned.ipa" in wf, "IPA name ReadToSpeakAI-v1.5.0-build6-unsigned.ipa")
check("test_market_pilot.py" in wf and "market.json" in wf, "workflow runs pilot tests and checks market.json in IPA")
check("test_wordbank.py" in wf and "test_languages.py" in wf, "workflow runs word-bank + language tests")
check("upload-artifact" in wf, "workflow uploads artifact")
check("CODE_SIGNING_ALLOWED=NO" in wf, "unsigned build")

# المحتوى: 84 وحدة، 12 لكل مستوى، حقول كاملة
content = (ROOT / "ReadToSpeakAI/Content.swift").read_text(encoding="utf-8")
expansion = (ROOT / "ReadToSpeakAI/ContentExpansion.swift").read_text(encoding="utf-8")
all_content = content + expansion
units = re.findall(r'LearningUnit\(id: "([^"]+)", level: \.(\w+), order: (\d+)', all_content)
check(len(units) == 84, f"84 units (found {len(units)})")
from collections import Counter
counts = Counter(level for _, level, _ in units)
for level in ["a2", "b1", "b1Plus", "b2", "b2Plus", "c1", "c2"]:
    check(counts.get(level, 0) == 12, f"12 units for {level} (found {counts.get(level, 0)})")
    orders = sorted(int(o) for _, lv, o in units if lv == level)
    check(orders == list(range(1, 13)), f"orders 1-12 for {level} (found {orders})")
check(len(set(uid for uid, _, _ in units)) == 84, "unit ids unique")
# كل وحدة: 5 مفردات على الأقل و3 أسئلة على الأقل وترجمة ومراجعة
unit_chunks = re.split(r'LearningUnit\(id: "', all_content)[1:]
thin = []
for chunk in unit_chunks:
    uid = chunk.split('"', 1)[0]
    vocab = chunk.count("VocabItem(")
    questions = chunk.split("conversationQuestions: [", 1)[1].split("]", 1)[0].count('", "') + 1
    if vocab < 5 or questions < 3 or "translationAR:" not in chunk or "reviewPromptAR:" not in chunk:
        thin.append((uid, vocab, questions))
check(not thin, f"every unit has >=5 vocab, >=3 questions, translation, review (thin: {thin})")
check(all_content.count("VocabItem(") >= 84 * 5,
      f"vocab total >= 420 (found {all_content.count('VocabItem(')})")
drills = re.findall(r'PronunciationDrill\(id: "(\w+)", kind: \.(\w+)', content)
check(len(drills) >= 20, f"pronunciation drills >= 20 (found {len(drills)})")
kinds = Counter(k for _, k in drills)
for kind in ["minimalPairs", "stress", "connectedSpeech", "intonation"]:
    check(kinds.get(kind, 0) >= 4, f"drills for {kind} (found {kinds.get(kind, 0)})")

# طبقة المنهج: 7 مستويات × (can-do/قواعد/نطق/كتابة) + اختبارات انتقال
curriculum = (ROOT / "ReadToSpeakAI/Curriculum.swift").read_text(encoding="utf-8")
check(curriculum.count("LevelSyllabus(") >= 7, "7 level syllabi")
check(curriculum.count("TestQuestion(") == 35, f"35 test questions (found {curriculum.count('TestQuestion(')})")
for token in ["canDosAR", "grammarAR", "pronunciationAR", "writingAR",
              "listeningFocusAR", "readingFocusAR", "speakingFocusAR", "masteryAR"]:
    check(curriculum.count(token) >= 7, f"curriculum {token} per level")

# خطوات الوحدة الست القديمة والتبويبات الأربعة (v1.5.0)
views = (ROOT / "ReadToSpeakAI/Views.swift").read_text(encoding="utf-8")
check(views.count(".tabItem") == 4, "exactly 4 tabs")
for tab in ["اليوم", "المسار", "كلماتي", "تقدمي"]:
    check(tab in views, f"tab {tab}")
check("PronunciationView()" in views and "ConversationView()" in views,
      "pronunciation/conversation kept inside Progress")
for step in ["Listen", "Shadow", "Read aloud", "Active Vocabulary", "Speak", "Review"]:
    check(step in views, f"unit step {step}")

# خدمات مطلوبة وإصلاحات الصوت/التعرف/المطابقة/المزامنة
def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")

services = read("ReadToSpeakAI/Services.swift")
for token in ["LocalTutorService", "RemoteConversationService"]:
    check(token in services, f"service {token}")
audio = read("ReadToSpeakAI/AudioServices.swift")
for token in ["AVSpeechSynthesizer", "AVAudioRecorder", "spokenAudio",
              "allowBluetoothA2DP", "interruptionNotification",
              "routeChangeNotification", "pauseRecording", "resumeRecording",
              "cancelRecording", "waveform", "averagePower",
              "requestMicrophone", "notifyOthersOnDeactivation"]:
    check(token in audio, f"audio fix {token}")
check(".allowBluetooth]" not in audio and "allowBluetooth)" not in audio,
      "no HFP bluetooth mic routing")
transcriber = read("ReadToSpeakAI/Transcriber.swift")
for token in ["SFSpeechRecognizer", "en-GB", "en-US", "contextualStrings",
              "shouldReportPartialResults = true", "requiresOnDeviceRecognition",
              "partialFallback", "timedOut", "taskHint"]:
    check(token in transcriber, f"transcriber fix {token}")
analyzer = read("ReadToSpeakAI/Analyzer.swift")
for token in ["align(", "similarityCost", "contractionMap", "numberToWords",
              "canonicalSpelling", "homophones", "substitutions", "nearWords",
              "feedbackAR", "practiceSentences"]:
    check(token in analyzer, f"analyzer fix {token}")
sync = read("ReadToSpeakAI/SyncCoding.swift") + read("ReadToSpeakAI/Store.swift")
for token in ["flexibleData", "completed_steps", "normalizedScore",
              "vocabMastery", "reviewDue", "assessments", "writingAnswers",
              "personalWords", "personal_words"]:
    check(token in sync, f"sync v2 {token}")
views_all = read("ReadToSpeakAI/Views.swift") + read("ReadToSpeakAI/UnitView.swift")
check("/ 42" not in views_all and "42 وحدة" not in views_all,
      "no hardcoded 42-unit counts in views")
check("1.5.0 (بناء 6)" in views_all, "about shows 1.5.0 build 6")


# معاني الجمل: كل جملة تدريب لها معنى عربي بعدد مطابق
meanings_src = read("ReadToSpeakAI/SentenceMeanings.swift")
def _split_en(text):
    parts = re.findall(r"[^.!?]+[.!?]", text)
    rest = text[len("".join(parts)):].strip()
    if rest:
        parts.append(rest)
    return [p.strip() for p in parts if p.strip()]
def _dict_lists(source, name):
    section = source.split(f"static let {name}", 1)[1].split("\n    ]", 1)[0]
    result = {}
    for line in section.splitlines():
        m = re.match(r'\s*"([^"]+)": \[(.*)\],?$', line)
        if m:
            result[m.group(1)] = re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(2))
    return result
_unit_meanings = _dict_lists(meanings_src, "unitSentences")
_question_meanings = _dict_lists(meanings_src, "conversationQuestions")
_units_full = re.findall(
    r'LearningUnit\(id: "([^"]+)".*?textEN: "((?:[^"\\]|\\.)*)", '
    r'translationAR: "(?:[^"\\]|\\.)*".*?conversationQuestions: \[([^\]]*)\]',
    all_content)
_bad = []
_sentence_total = 0
for _uid, _text, _questions in _units_full:
    _sentences = _split_en(_text)
    _sentence_total += len(_sentences)
    if len(_unit_meanings.get(_uid, [])) != len(_sentences):
        _bad.append(_uid)
    if len(_question_meanings.get(_uid, [])) != len(
            re.findall(r'"((?:[^"\\]|\\.)*)"', _questions)):
        _bad.append(_uid + ":questions")
check(not _bad, f"every unit sentence/question has Arabic meaning "
      f"({_sentence_total} sentences, bad: {_bad})")
check("SentenceBlock" in read("ReadToSpeakAI/UnitView.swift")
      and "SentenceBlock" in read("ReadToSpeakAI/PracticeViews.swift")
      and "SentenceBlock" in read("ReadToSpeakAI/LevelTestView.swift")
      and "SentenceBlock" in read("ReadToSpeakAI/RecordingViews.swift"),
      "sentence meanings shown in unit/drill/test/analysis views")
check("إخفاء المعنى" in read("ReadToSpeakAI/SentenceViews.swift")
      and "إظهار المعنى" in read("ReadToSpeakAI/SentenceViews.swift"),
      "hide/show meaning for self-testing")

# قاعدة الكلمات الشخصية
wordbank = read("ReadToSpeakAI/WordBank.swift") + read("ReadToSpeakAI/WordBankViews.swift")
for token in ["PersonalWord", "WordLookupService", "dictionaryapi.dev",
              "mymemory", "offlineVocabularyMatch", "pendingMeaning",
              "WordSRS", "FlashcardsView", "WordQuizView",
              "الكلمة دي معناها إيه؟", "أضف كلمة لا أعرفها",
              "exportWordsData", "mergePersonalWord"]:
    check(token in wordbank or token in sync or token in ui,
          f"word bank {token}")
check("api_key" not in wordbank.lower() and "sk-" not in wordbank,
      "word bank has no embedded API key")

# قواعد التصميم الصارمة: لون أساسي واحد + رمادي، بلا تدرّج/مائل/شارات تسويقية
ui_files = ["Theme.swift", "Views.swift", "UnitView.swift", "PracticeViews.swift",
            "RecordingViews.swift", "LevelTestView.swift", "ReadToSpeakAIApp.swift",
            "SentenceViews.swift", "WordBankViews.swift", "ScenePlayerView.swift",
            "LessonModels.swift", "MarketLessonView.swift"]
ui = "".join(read(f"ReadToSpeakAI/{name}") for name in ui_files)
for banned in ["Gradient", ".italic", "smallCaps", "sparkles", "star.fill",
               "AI-powered", "Theme.turquoise", "Theme.gold", "navySoft", "Theme.navy",
               "#0B3556", "#F4F6F8", "#E9EEF2", "#D7DEE6", "#546575", "#16222E",
               "Color.purple", "Color.orange", ".shadow("]:
    check(banned not in ui, f"design: no {banned}")
check(ui.count("withAnimation") <= 1,
      f"design: at most one explicit animation (found {ui.count('withAnimation')})")
check("HeroReading" in ui and "ConversationPhoto" in ui,
      "design: real photos used (HeroReading + ConversationPhoto)")
check("للبالغين الذين يتعلمون الإنجليزية من مستوى A2 إلى C2" in ui,
      "design: first sentence says what the app does and for whom")
spacing_values = sorted(set(re.findall(r"spacing: (\d+)", ui)))
check(set(spacing_values) <= {"0", "2", "4", "8", "12", "16"},
      f"design: spacing scale 2/4/8/12/16 only (found {spacing_values})")
padding_values = sorted(set(re.findall(r"\.padding\((?:\.\w+, )?(\d+)\)", ui)))
check(set(padding_values) <= {"4", "8", "12", "16"},
      f"design: padding scale 4/8/12/16 only (found {padding_values})")

# هوية v1.4.0 الموحدة مع الموقع: بترولي/عاجي/دافئ، ذهبي في اللوجو فقط
for token in ["#0B4F5C", "#07333D", "#0E6B7A", "#E1EEF0", "#FAF7F0",
              "#F0EBE0", "#E2DCCF", "#5F6E75", "#17262D", "#C9A227",
              "Theme.primary", "primaryDark", "primarySurface", "logoGold",
              "من القراءة إلى التحدث"]:
    check(token in ui, f"identity: {token}")
check(ui.count("logoGold") >= 2 and all(
    "logoGold" not in read(f"ReadToSpeakAI/{name}")
    for name in ui_files if name != "Theme.swift"),
    "identity: gold only inside the logo (Theme.swift)")
_accent = read("ReadToSpeakAI/Assets.xcassets/AccentColor.colorset/Contents.json")
_launch = read("ReadToSpeakAI/Assets.xcassets/LaunchBackground.colorset/Contents.json")
check('"0.310"' in _accent and '"0.361"' in _accent,
      "identity: AccentColor is petrol #0B4F5C")
check('"0.980"' in _launch and '"0.969"' in _launch and '"0.941"' in _launch,
      "identity: LaunchBackground is warm ivory #FAF7F0")
# هوية v1.4.0: شعار واحد في الأيقونة والبداية والترويسة ومكونات موحدة
for token in ["LogoMark", "LogoTile", "BrandTitle", "SplashView",
              "SectionHeader", "ChoiceChip", "IconButton", "EmptyStateView",
              "ErrorBanner", "MetricRow", "ProgressTrack", "appField"]:
    check(token in ui, f"design system: {token}")
check(ui.count("brandToolbar(") >= 4,
      f"design: brand header on main tabs (found {ui.count('brandToolbar(')})")
check("UILaunchScreen" in yml and "LogoMark" in yml and "LaunchBackground" in yml,
      "design: launch screen carries the logo")
check("preferredColorScheme(.light)" not in ui, "design: dark mode supported")
check("userInterfaceStyle == .dark" in ui, "design: adaptive dark colours")
check("askContext" not in ui, "no undefined askContext (conversation word button)")
check(".caption2" not in ui, "design: no 11pt caption2 essential text")
check("suffix(56)" in ui, "recording waveform fits screen width")
import hashlib as _hashlib
_icon_hash = _hashlib.sha256(
    (ROOT / "ReadToSpeakAI/Assets.xcassets/AppIcon.appiconset/icon-1024.png").read_bytes()
).hexdigest()
check(_icon_hash == "ccbc226f553e30fed0d8a1786315633d4c040d1b0b087afaa659475ff02c5bed",
      f"design: unified petrol/ivory/gold v1.4.0 icon hash (found {_icon_hash[:12]}…)")
check(_icon_hash in wf, "workflow verifies the same icon hash")

# v1.4.0: لغتان منفصلتان + مشاهد + مزامنة v4
spanish = read("ReadToSpeakAI/SpanishContent.swift")
es_units = re.findall(r'LearningUnit\(id: "(es-[^"]+)", level: \.(\w+), order: (\d+)', spanish)
check(len(es_units) == 48, f"48 Spanish units (found {len(es_units)})")
es_counts = Counter(level for _, level, _ in es_units)
for level in ["a1", "a2", "b1", "b2", "c1", "c2"]:
    check(es_counts.get(level, 0) == 8, f"8 Spanish units for {level} (found {es_counts.get(level, 0)})")
check(spanish.count("SceneLineData(") == 288,
      f"288 Spanish scene lines (found {spanish.count('SceneLineData(')})")
check(spanish.count("VocabItem(") == 288,
      f"288 Spanish vocab items (found {spanish.count('VocabItem(')})")
models = read("ReadToSpeakAI/Models.swift")
for token in ["enum LearningLanguage", "case english", "case spanish",
              "es-ES", "es-MX", "en-US", "en-GB", "struct LanguageProgress",
              "selectedLanguage", "totalUnitsByLanguage"]:
    check(token in models, f"language model {token}")
check("var version: Int = 4" in models and '"1.5.0"' in models,
      "sync export version 4 / appVersion 1.5.0")
scenes = read("ReadToSpeakAI/Scenes.swift")
for token in ["SceneCatalog", "DialogueScene", "wordMeaning", "estimatedSeconds", "Lucía", "Diego",
              "Nora", "Karim"]:
    check(token in scenes, f"scene catalog {token}")
player = read("ReadToSpeakAI/ScenePlayerView.swift")
for token in ["TimelineView", "SceneCharacter", "SceneBackground",
              "0.75", "1.25", "repeatMode", "showTranslation",
              "RecordingPanel", "highlightedWord"]:
    check(token in player, f"scene player {token}")
store_src = read("ReadToSpeakAI/Store.swift")
for token in ["switchLanguage", "inactiveStates", "rts.progressExport.v1",
              "rts.selectedLanguage", "mergedLanguage"]:
    check(token in store_src, f"store separation {token}")
check("LanguagePickerView" in views and "48 وحدة" in views and "84 وحدة" in views,
      "language picker declares 48 Spanish vs 84 English")

# لا أسرار
secret_re = re.compile(
    r"(sk-[A-Za-z0-9]{16,}|api[_-]?key\s*[:=]\s*\"[^\"]+\"|Bearer\s+[A-Za-z0-9._-]{16,}|"
    r"ghp_[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY-----)",
    re.IGNORECASE,
)
secret_hits = []
for path in ROOT.rglob("*"):
    if path.is_file() and path.suffix in {".swift", ".yml", ".yaml", ".md", ".json", ".py"}:
        if secret_re.search(path.read_text(encoding="utf-8", errors="ignore")):
            secret_hits.append(str(path.relative_to(ROOT)))
check(not secret_hits, f"no secrets/API keys (hits: {secret_hits})")

# JSON وplist سليمة
for rel in ["ReadToSpeakAI/Assets.xcassets/Contents.json",
            "ReadToSpeakAI/Assets.xcassets/AppIcon.appiconset/Contents.json",
            "ReadToSpeakAI/Assets.xcassets/AccentColor.colorset/Contents.json",
            "ReadToSpeakAI/Assets.xcassets/HeroReading.imageset/Contents.json",
            "ReadToSpeakAI/Assets.xcassets/ConversationPhoto.imageset/Contents.json",
            "ReadToSpeakAI/Assets.xcassets/LogoMark.imageset/Contents.json",
            "ReadToSpeakAI/Assets.xcassets/LaunchBackground.colorset/Contents.json"]:
    try:
        json.loads((ROOT / rel).read_text(encoding="utf-8"))
        check(True, f"valid JSON {rel}")
    except Exception as exc:  # noqa: BLE001
        check(False, f"valid JSON {rel}: {exc}")
try:
    with open(ROOT / "ReadToSpeakAI/PrivacyInfo.xcprivacy", "rb") as fh:
        plistlib.load(fh)
    check(True, "valid PrivacyInfo.xcprivacy")
except Exception as exc:  # noqa: BLE001
    check(False, f"valid PrivacyInfo.xcprivacy: {exc}")

# أيقونة 1024
icon = ROOT / "ReadToSpeakAI/Assets.xcassets/AppIcon.appiconset/icon-1024.png"
data = icon.read_bytes()
check(data[:8] == b"\x89PNG\r\n\x1a\n", "icon is PNG")
if len(data) > 24:
    w = int.from_bytes(data[16:20], "big")
    h = int.from_bytes(data[20:24], "big")
    check((w, h) == (1024, 1024), f"icon 1024x1024 (found {w}x{h})")

# توازن أقواس Swift (فحص تقريبي يتجاهل النصوص والتعليقات)
def swift_balance(path: Path) -> bool:
    src = path.read_text(encoding="utf-8")
    # النصوص أولًا حتى لا يُحذف ما بعد https:// داخل نص كأنه تعليق
    src = re.sub(r'"(?:\\.|[^"\\])*"', '""', src)
    src = re.sub(r"//[^\n]*", "", src)
    stack = []
    pairs = {")": "(", "]": "[", "}": "{"}
    for ch in src:
        if ch in "([{":
            stack.append(ch)
        elif ch in pairs:
            if not stack or stack.pop() != pairs[ch]:
                return False
    return not stack

for swift in sorted((ROOT / "ReadToSpeakAI").glob("*.swift")):
    check(swift_balance(swift), f"balanced delimiters {swift.name}")

print("\n".join(notes))
if errors:
    print(f"\n{len(errors)} FAILURE(S)")
    sys.exit(1)
print(f"\nAll {len(notes)} checks passed.")
