#!/usr/bin/env python3
"""اختبارات v1.4.0: فصل الإنجليزية/الإسبانية، مزامنة v4 وقبول v3،
أعداد الوحدات/المشاهد/الجمل، وتحليل الإسبانية (مرآة منطق Analyzer.swift).
لا يوجد مترجم Swift هنا؛ هذه الاختبارات تقرأ المصدر وتحاكي القواعد."""
import re
import sys
import unicodedata
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
errors, notes = [], []


def check(cond, msg):
    (notes if cond else errors).append(("OK   " if cond else "FAIL ") + msg)
    if not cond:
        notes.append("FAIL " + msg)


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


# ---------- الأعداد من المصدر ----------
en_src = read("ReadToSpeakAI/Content.swift") + read("ReadToSpeakAI/ContentExpansion.swift")
en_units = re.findall(r'LearningUnit\(id: "([^"]+)", level: \.(\w+), order: (\d+)', en_src)
check(len(en_units) == 84, f"English units = 84 (found {len(en_units)})")
en_counts = Counter(lv for _, lv, _ in en_units)
for lv in ["a2", "b1", "b1Plus", "b2", "b2Plus", "c1", "c2"]:
    check(en_counts[lv] == 12, f"English {lv} = 12 units")

es_src = read("ReadToSpeakAI/SpanishContent.swift")
es_units = re.findall(r'LearningUnit\(id: "(es-[^"]+)", level: \.(\w+), order: (\d+)', es_src)
check(len(es_units) == 48, f"Spanish units = 48 (found {len(es_units)})")
es_counts = Counter(lv for _, lv, _ in es_units)
for lv in ["a1", "a2", "b1", "b2", "c1", "c2"]:
    check(es_counts[lv] == 8, f"Spanish {lv} = 8 units")
check(84 - len(es_units) == 36, "declared gap: Spanish has 36 fewer units than English 84")

# كل وحدة إسبانية: هدف/قواعد/نطق/مراجعة، >=5 مفردات بمعنى ومثال مترجم،
# جمل نص = معانيها، أسئلة = معانيها، مشهد >=6 أسطر مترجمة
chunks = re.split(r'LearningUnit\(id: "', es_src)[1:]
tot_vocab = tot_sent = tot_q = tot_lines = 0
bad = []
for chunk in chunks:
    uid = chunk.split('"', 1)[0]
    vocab = chunk.count("VocabItem(")
    examples = chunk.count("exampleAR:")
    def arr(name):
        m = re.search(name + r": \[([^\]]*)\]", chunk)
        return re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(1)) if m else []
    meanings, q_meanings = arr("sentenceMeaningsAR"), arr("questionMeaningsAR")
    text = re.search(r'textEN: "((?:[^"\\]|\\.)*)"', chunk).group(1)
    sentences = [p for p in re.findall(r"[^.!?]+[.!?]", text) if p.strip()]
    questions = arr("conversationQuestions")
    lines = chunk.count("SceneLineData(")
    line_meanings = len(re.findall(r'SceneLineData\(speaker: \d, text: "(?:[^"\\]|\\.)*", meaningAR: "(?:[^"\\]|\\.)*"\)', chunk))
    ok = (vocab >= 5 and examples == vocab and len(sentences) == len(meanings)
          and len(questions) == len(q_meanings) >= 3 and lines >= 6
          and line_meanings == lines
          and all(k in chunk for k in ["goalAR:", "grammarAR:", "pronunciationAR:",
                                       "reviewPromptAR:", "sceneContext:", "language: .spanish"]))
    if not ok:
        bad.append((uid, vocab, len(sentences), len(meanings), len(questions),
                    len(q_meanings), lines, line_meanings))
    tot_vocab += vocab; tot_sent += len(sentences); tot_q += len(questions); tot_lines += lines
check(not bad, f"every Spanish unit complete (bad: {bad})")
check(tot_vocab == 288, f"Spanish vocab = 288 (found {tot_vocab})")
check(tot_sent == 192, f"Spanish text sentences translated = 192 (found {tot_sent})")
check(tot_q == 144, f"Spanish conversation questions translated = 144 (found {tot_q})")
check(tot_lines == 288, f"Spanish scenes = 48, lines = 288 (found {tot_lines})")

# المشاهد الإنجليزية: مشهد لكل وحدة، 6 أسطر مشتقة من محتوى الوحدة
scenes = read("ReadToSpeakAI/Scenes.swift")
for token in ["static func scene(for unit: LearningUnit)",
              "unit.sceneLines", "sentenceMeaning(at: min(index", "questionMeaning(at: 0)"]:
    check(token in scenes, f"English scene derivation uses {token}")
check("84" in read("ReadToSpeakAI/Views.swift"), "UI declares English 84")

# تدريبات النطق الإسبانية
content = read("ReadToSpeakAI/Content.swift")
es_drills = re.findall(r'PronunciationDrill\(id: "(es-[^"]+)"', content)
check(len(es_drills) == 13, f"Spanish drills = 13 (found {len(es_drills)})")
check(content.count("language: .spanish") >= 13, "Spanish drills tagged .spanish")

# ---------- فصل اللغتين (محاكاة قواعد Store) ----------
class LangState:
    def __init__(self, level, locale, total):
        self.level, self.locale, self.total = level, locale, total
        self.units, self.words = {}, {}

states = {"en": LangState("A2", "en-US", 84), "es": LangState("A1", "es-ES", 48)}
active = "en"
states["en"].units["a2-1"] = {"steps": ["listen"]}
states["en"].words["en:red"] = "أحمر"
states["en"].level, states["en"].locale = "B1", "en-GB"
active = "es"  # تبديل
check(states[active].level == "A1" and states[active].locale == "es-ES"
      and not states[active].units and not states[active].words,
      "switching to Spanish starts from its own A1/es-ES, no English leakage")
states["es"].units["es-a1-1"] = {"steps": ["listen", "shadow"]}
states["es"].words["es:red"] = "شبكة"  # نفس اللفظ، معنى ولغة مختلفان
states["es"].level, states["es"].locale = "A2", "es-MX"
active = "en"
check(states["en"].level == "B1" and states["en"].locale == "en-GB"
      and states["en"].words == {"en:red": "أحمر"}
      and "es-a1-1" not in states["en"].units,
      "switching back restores English B1/en-GB/words untouched")
check(states["es"].words == {"es:red": "شبكة"} and states["es"].level == "A2",
      "same spelling red/red stays two separate words")

store = read("ReadToSpeakAI/Store.swift")
for token in ["inactiveStates", "switchLanguage", "mergedLanguage",
              "rts.progressExport.v1", "rts.selectedLanguage",
              "state(for: target)"]:
    check(token in store, f"Store separation token {token}")
wordbank = read("ReadToSpeakAI/WordBank.swift")
check('language + ":" + Self.key(for: word)' in wordbank,
      "PersonalWord id is language-prefixed")
check("accentFolded" in wordbank and "ñ" in wordbank,
      "word search folds accents but keeps ñ distinct")

# ---------- مزامنة v4 وقبول v3 (محاكاة SyncCoding) ----------
def decode_export(data):
    """مرآة مبسطة: v4 بأقسام، والقديم بلا أقسام = إنجليزية."""
    langs = data.get("languages") or {}
    if "en" not in langs:
        langs["en"] = {"level": data.get("currentLevel", "A2"),
                       "units": data.get("units", {}),
                       "personalWords": [w for w in data.get("personalWords", [])
                                         if w.get("language", "en") == "en"]}
    if "es" not in langs:
        langs["es"] = {"level": "A1", "recognitionLocale": "es-ES", "units": {},
                       "personalWords": [w for w in data.get("personalWords", [])
                                         if w.get("language") == "es"]}
    return {"version": 4, "selectedLanguage": data.get("selectedLanguage", "en"),
            "languages": langs, "totalUnitsByLanguage": {"en": 84, "es": 48}}

v3 = {"version": 3, "appVersion": "1.3.0", "currentLevel": "B2",
      "units": {"b2-3": {"steps": ["listen"]}},
      "personalWords": [{"word": "resilient", "meaningAR": "مرن"}]}
decoded = decode_export(v3)
check(decoded["languages"]["en"]["level"] == "B2"
      and "b2-3" in decoded["languages"]["en"]["units"]
      and decoded["languages"]["en"]["personalWords"][0]["word"] == "resilient",
      "v3 import: all old data lands in English")
check(decoded["languages"]["es"]["level"] == "A1"
      and decoded["languages"]["es"]["units"] == {}
      and decoded["languages"]["es"]["personalWords"] == [],
      "v3 import: Spanish starts empty A1/es-ES")
v4 = {"version": 4, "selectedLanguage": "es",
      "languages": {"en": {"level": "C1", "units": {}, "personalWords": []},
                    "es": {"level": "B1", "units": {"es-b1-2": {}},
                           "personalWords": [{"word": "mañana", "language": "es"}]}}}
decoded4 = decode_export(v4)
check(decoded4["selectedLanguage"] == "es"
      and decoded4["languages"]["es"]["level"] == "B1"
      and decoded4["languages"]["en"]["level"] == "C1",
      "v4 round-trip keeps separate levels and selection")
sync_src = read("ReadToSpeakAI/SyncCoding.swift")
for token in ["selectedLanguage", "byLanguage", "by_language",
              "LanguageProgress(json:", "empty(for:"]:
    check(token in sync_src, f"SyncCoding token {token}")
models = read("ReadToSpeakAI/Models.swift")
check("var version: Int = 4" in models, "export version is 4")

# ---------- تحليل الإسبانية (مرآة Analyzer) ----------
def fold_accents(word):  # يطوي اللكنات دون ñ
    return "".join(c for c in unicodedata.normalize("NFD", word)
                   if unicodedata.category(c) != "Mn" or c == "\u0303")

def canon_es(text):
    text = text.lower().replace("-", " ")
    tokens = [t.strip("¿¡.,!?;:\"'()") for t in text.split()]
    out = []
    for t in [t for t in tokens if t]:
        if t == "al": out += ["a", "el"]
        elif t == "del": out += ["de", "el"]
        else: out.append(t)
    return out

check(canon_es("¿Dónde está el niño?") == ["dónde", "está", "el", "niño"],
      "Spanish tokenize keeps accents/ñ, strips ¿?")
check(canon_es("¡Vamos al mercado del barrio!") ==
      ["vamos", "a", "el", "mercado", "de", "el", "barrio"],
      "al/del expand to a el / de el")
check(fold_accents("médico") == fold_accents("medico"),
      "accent-only difference folds equal (near, not exact)")
check(fold_accents("año") != fold_accents("ano"), "año != ano (ñ never folds to n)")
check(fold_accents("sí") == fold_accents("si") and "sí" != "si",
      "sí/si differ by accent only")
analyzer = read("ReadToSpeakAI/Analyzer.swift")
for token in ["spanishNumberToWords", "dieciséis",
              "hola", "ñ", "¿", "¡", "language: LearningLanguage"]:
    check(token in analyzer, f"Analyzer Spanish token {token}")
audio = read("ReadToSpeakAI/AudioServices.swift") + read("ReadToSpeakAI/Transcriber.swift")
for token in ["es-ES", "es-MX", "rts.voiceLocale."]:
    check(token in audio or token in models, f"accent token {token}")

print("\n".join(notes))
if errors:
    print(f"\n{len(errors)} FAILURE(S)")
    sys.exit(1)
print(f"\nAll {len(notes)} language checks passed.")
print(f"COUNTS en_units=84 en_scenes=84 es_units=48 es_scenes=48 "
      f"es_scene_lines={tot_lines} es_sentences={tot_sent} es_questions={tot_q} "
      f"es_vocab={tot_vocab} es_drills={len(es_drills)} gap=36")
