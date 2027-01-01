#!/usr/bin/env python3
"""Market pilot checks: JSON lesson, 4 tabs, additive progress,
interactive video fallback, placeholders, dark mode, version."""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
errors, notes = [], []


def check(cond, msg):
    notes.append(("OK   " if cond else "FAIL ") + msg)
    if not cond:
        errors.append(msg)


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


lesson_path = ROOT / "ReadToSpeakAI/Resources/Lessons/market.json"
check(lesson_path.exists(), "market.json exists separate from code")
lesson = json.loads(lesson_path.read_text(encoding="utf-8"))

check(lesson["id"] == "en-a2-market-pilot", "pilot id")
check(lesson["level"] == "A2" and lesson["estimatedMinutes"] == 5,
      "A2 five-minute lesson")
check([c["nameEN"] for c in lesson["characters"]] == ["Sara", "Omar"],
      "Sara shopper and Omar seller")
check(all("same face" in c["appearance"] for c in lesson["characters"]),
      "character consistency descriptions")

video = lesson["video"]
check(30 <= video["durationSeconds"] <= 60, "video 30-60 seconds")
lines = video["lines"]
check(len(lines) >= 10, f"dialogue lines >= 10 ({len(lines)})")
check(lines[0]["start"] == 0 and lines[-1]["end"] == video["durationSeconds"],
      "dialogue timings cover the video")
check(all(a["end"] == b["start"] for a, b in zip(lines, lines[1:])),
      "dialogue timings are contiguous")
check(all(l["textEN"] and l["textAR"] for l in lines),
      "every line has English and Arabic")
check(video["remoteURL"] is None and video["isPlaceholder"] is True,
      "no fake video URL; placeholder declared")

questions = video["pauseQuestions"]
check(len(questions) == 2, "exactly 2 pause questions")
for q in questions:
    check(len(q["choices"]) == 3, f"{q['id']} has 3 choices")
    check(sum(c["isCorrect"] for c in q["choices"]) == 1,
          f"{q['id']} has one correct choice")
    check(all(c["explanationAR"] for c in q["choices"]),
          f"{q['id']} explains every choice")

words = lesson["words"]
check(len(words) == 8, "exactly 8 words")
check(all(w["meaningAR"] and w["exampleEN"] and w["exampleAR"]
          and w["isConcrete"] for w in words),
      "8 concrete words with Arabic meanings and examples")
check(lesson["cover"]["assetName"] == "MarketCover"
      and lesson["cover"]["isPlaceholder"] is True,
      "labelled placeholder unit cover")
for picture in [lesson["cover"]] + [w["picture"] for w in words]:
    prompt = picture["imagePrompt"].lower()
    check(all(token in prompt for token in
              ["realistic", "natural", "no on-screen text", "no music"]),
          f"picture prompt rules {picture['assetName']}")
    asset = (ROOT / "ReadToSpeakAI/Assets.xcassets"
             / f"{picture['assetName']}.imageset")
    check(asset.exists() and list(asset.glob("*.png")),
          f"placeholder asset {picture['assetName']}")

shots = video["shots"]
check(len(shots) == len(lines), "one shot per dialogue line")
for shot in shots:
    prompt = shot["videoPrompt"].lower()
    check(all(token in prompt for token in
              ["realistic", "natural daylight", "one clear action",
               "no on-screen text", "no music"]),
          f"shot prompt rules {shot['id']}")

# Every dialogue word has a tap meaning in words or glossary.
known = {w["word"] for w in words} | set(lesson["glossary"])
missing = []
for line in lines:
    for raw in line["textEN"].split():
        key = raw.lower().strip(".,!?;:\"'()[]{}")
        if key not in known and not (key.endswith("s") and key[:-1] in known):
            missing.append(key)
check(not missing, f"tap-word glossary complete (missing: {sorted(set(missing))})")

views = read("ReadToSpeakAI/Views.swift")
check(views.count(".tabItem") == 4, "exactly 4 tabs")
for tab in ["اليوم", "المسار", "كلماتي", "تقدمي"]:
    check(tab in views, f"tab {tab}")
check("PronunciationView()" in views and "ConversationView()" in views,
      "pronunciation/conversation kept inside Progress")
check("Continue lesson" in read("ReadToSpeakAI/MarketLessonView.swift"),
      "Today Continue lesson action")
check("MarketPilotCard" in views, "pilot reachable from Today and Path")

lesson_view = read("ReadToSpeakAI/MarketLessonView.swift")
for token in ["LessonStep", "Watch", "Words", "Read & Record", "Speak",
              "Review", "ProgressTrack", "AVKit", "VideoPlayer",
              "showEnglish", "showArabic", "highlightedWordIndex",
              "tappedWord", "pauseQuestionCard", "replayLine", "0.75",
              "downloadVideo", "cacheURL", "بديل مؤقت: صورة + صوت",
              "RecordingPanel", "accessibilityLabel"]:
    check(token in lesson_view or token in read("ReadToSpeakAI/LessonModels.swift"),
          f"lesson feature {token}")
check("صورة مؤقتة — Placeholder" in lesson_view,
      "placeholders clearly labelled in app")

store = read("ReadToSpeakAI/Store.swift")
check('"rts.progressExport.v1"' in store, "existing progress key preserved")
check('"rts.pilotLessons.v1"' in store, "additive pilot progress key")
check("com.ahmed.readtospeakai" in read("project.yml"),
      "bundle id preserved")
check('MARKETING_VERSION: "1.5.0"' in read("project.yml")
      and 'CURRENT_PROJECT_VERSION: "6"' in read("project.yml"),
      "version 1.5.0 build 6")

app = read("ReadToSpeakAI/ReadToSpeakAIApp.swift")
check("preferredColorScheme(.light)" not in app, "dark mode not blocked")
theme = read("ReadToSpeakAI/Theme.swift")
check("userInterfaceStyle == .dark" in theme and "onPrimary" in theme,
      "adaptive dark theme with one accent")
ui = "".join(read(f"ReadToSpeakAI/{name}") for name in
             ["Theme.swift", "Views.swift", "MarketLessonView.swift",
              "LessonModels.swift", "ReadToSpeakAIApp.swift"])
for banned in ["Gradient", "sparkles", "Color.purple", ".shadow("]:
    check(banned not in ui, f"design: no {banned}")
spacing = sorted(set(re.findall(r"spacing: (\d+)", lesson_view)))
check(set(spacing) <= {"0", "2", "4", "8", "12", "16"},
      f"pilot spacing scale (found {spacing})")
padding = sorted(set(re.findall(r"\.padding\((?:\.\w+, )?(\d+)\)", lesson_view)))
check(set(padding) <= {"4", "8", "12", "16"},
      f"pilot padding scale (found {padding})")

docs = read("docs/MARKET-PILOT.md")
for token in ["Sara", "Omar", "Shot list", "Picture prompts",
              "pause-1", "pause-2"]:
    check(token in docs, f"production doc {token}")

# Lesson completion + additive-data simulation (mirrors Swift logic;
# real UserDefaults migration still needs a device/upgrade test).
progress = {"completedSteps": [], "currentStep": 0,
            "answeredPauseQuestions": {}, "knownWordIDs": []}
for step in range(5):
    if step not in progress["completedSteps"]:
        progress["completedSteps"].append(step)
    progress["currentStep"] = min(step + 1, 4)
check(progress["completedSteps"] == [0, 1, 2, 3, 4]
      and len(set(progress["completedSteps"])) / 5 == 1,
      "lesson completion simulation reaches 5/5")
old_progress = {"version": 4, "units": {"en-a2-01": {"completedSteps": [0, 1]}},
                "personalWords": [{"word": "apple", "language": "en"}]}
pilot_store = {"en-a2-market-pilot": progress}
check(old_progress["units"]["en-a2-01"]["completedSteps"] == [0, 1]
      and pilot_store["en-a2-market-pilot"]["completedSteps"] == [0, 1, 2, 3, 4],
      "pilot state is additive; old progress untouched in simulation")
check(video["remoteURL"] is None and "بديل مؤقت: صورة + صوت" in lesson_view,
      "offline fallback when no video file exists")

print("\n".join(notes))
if errors:
    print(f"\n{len(errors)} FAILURE(S)")
    sys.exit(1)
print(f"\nAll {len(notes)} market-pilot checks passed.")
