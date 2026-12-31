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
    "ReadToSpeakAI/Content.swift", "ReadToSpeakAI/Services.swift",
    "ReadToSpeakAI/Store.swift", "ReadToSpeakAI/Theme.swift",
    "ReadToSpeakAI/Views.swift", "ReadToSpeakAI/UnitView.swift",
    "ReadToSpeakAI/PracticeViews.swift", "ReadToSpeakAI/PrivacyInfo.xcprivacy",
    "ReadToSpeakAI/Assets.xcassets/AppIcon.appiconset/icon-1024.png",
    "ReadToSpeakAI/Assets.xcassets/AppIcon.appiconset/Contents.json",
]:
    check((ROOT / rel).exists(), f"exists {rel}")

# project.yml: هوية وإصدار وأذونات
yml = (ROOT / "project.yml").read_text(encoding="utf-8")
check("com.ahmed.readtospeakai" in yml, "bundle id com.ahmed.readtospeakai")
check('MARKETING_VERSION: "1.0"' in yml, "marketing version 1.0")
check('CURRENT_PROJECT_VERSION: "1"' in yml, "build 1")
check("NSMicrophoneUsageDescription" in yml, "microphone usage description")
check("NSSpeechRecognitionUsageDescription" in yml, "speech recognition usage description")

# workflow
wf = (ROOT / ".github/workflows/build-unsigned-ipa.yml").read_text(encoding="utf-8")
check("macos-" in wf, "workflow runs on macOS")
check("ReadToSpeakAI-v1.0-build1-unsigned.ipa" in wf, "IPA name ReadToSpeakAI-v1.0-build1-unsigned.ipa")
check("upload-artifact" in wf, "workflow uploads artifact")
check("CODE_SIGNING_ALLOWED=NO" in wf, "unsigned build")

# المحتوى: 42 وحدة، 6 لكل مستوى، حقول كاملة
content = (ROOT / "ReadToSpeakAI/Content.swift").read_text(encoding="utf-8")
units = re.findall(r'LearningUnit\(id: "([^"]+)", level: \.(\w+)', content)
check(len(units) == 42, f"42 units (found {len(units)})")
from collections import Counter
counts = Counter(level for _, level in units)
for level in ["a2", "b1", "b1Plus", "b2", "b2Plus", "c1", "c2"]:
    check(counts.get(level, 0) == 6, f"6 units for {level} (found {counts.get(level, 0)})")
check(len(set(uid for uid, _ in units)) == 42, "unit ids unique")
check(content.count("VocabItem(") == 42 * 5, f"5 vocab per unit (found {content.count('VocabItem(')})")
check(content.count("conversationQuestions:") == 42, "conversation questions per unit")
check(content.count("reviewPromptAR:") == 42, "review prompt per unit")
check(content.count("translationAR:") == 42, "Arabic translation per unit")
drills = re.findall(r'PronunciationDrill\(id: "(\w+)", kind: \.(\w+)', content)
check(len(drills) >= 12, f"pronunciation drills >= 12 (found {len(drills)})")
kinds = Counter(k for _, k in drills)
for kind in ["minimalPairs", "stress", "connectedSpeech", "intonation"]:
    check(kinds.get(kind, 0) >= 3, f"drills for {kind} (found {kinds.get(kind, 0)})")

# خطوات الوحدة الست والتبويبات الخمسة
views = (ROOT / "ReadToSpeakAI/Views.swift").read_text(encoding="utf-8")
for tab in ["اليوم", "المسار", "النطق", "المحادثة", "تقدمي"]:
    check(tab in views, f"tab {tab}")
for step in ["Listen", "Shadow", "Read aloud", "Active Vocabulary", "Speak", "Review"]:
    check(step in views, f"unit step {step}")

# خدمات مطلوبة
services = (ROOT / "ReadToSpeakAI/Services.swift").read_text(encoding="utf-8")
for token in ["AVSpeechSynthesizer", "AVAudioRecorder", "SFSpeechRecognizer",
              "ReadingAnalyzer", "LocalTutorService", "RemoteConversationService"]:
    check(token in services, f"service {token}")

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
            "ReadToSpeakAI/Assets.xcassets/AccentColor.colorset/Contents.json"]:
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
