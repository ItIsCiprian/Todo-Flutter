# Kind Tasks

A todo and note app redesigned around dyslexia, ADHD and low-overwhelming
interfaces. It grew out of the original Flutter todo app; existing tasks are
preserved automatically.

## What changed

### 1. Voice-first capture
- **One-tap dictation** — the mic button in the capture bar turns speech into
  text using on-device speech recognition where available.
- **Live transcript** — words appear as you speak, so you can see what was heard.
- **Filler cleanup** — "um", "like", "you know" and repeated words are removed
  with one consistent rule (toggleable in Settings).
- **Adjustable playback** — a speed slider and a Play button read the
  transcript back at a comfortable pace.

On platforms without speech recognition (e.g. some desktop/web builds) the mic
button is simply hidden; typing still works everywhere.

### 2. Dyslexia-friendly reading & writing
- **OpenDyslexic is the default font**, bundled with the app (SIL Open Font
  License, see `assets/fonts/OFL.txt`).
- **Adjustable text size, letter spacing and line height** in Settings.
- **Four backgrounds** — Cream, Soft gray, Dark and System.
- **Word-level highlighting** — while a note is read aloud, the current word is
  highlighted in place.
- **Read-aloud button** on every note, at your chosen speed.

### 3. ADHD-friendly structure
- **Zero-decision capture** — type or dictate, hit Add. Tags are suggested for
  you; no folders to choose.
- **Colour-coded tags** replace folder hierarchies.
- **Brain dump view** — capture chaos first, then "Tidy up" splits it into
  separate tasks with suggested tags. Long-press a dump entry to expand it into
  a full note.
- **Gentle review prompts** — the brain dump view asks "What did you mean by
  these?" instead of nagging.

### 4. Smart organisation without friction
- **Auto-suggested tags** from note content (work, home, health, family, money,
  ideas, urgent).
- **Forgiving search** — ignores case, accents and punctuation, and matches the
  start of words, so messy notes are still findable.
- **Timeline view** groups tasks by day.
- **Topics view** groups tasks by tag.
- **Short summary** — a quick extractive summary of long notes (honest and
  offline; no cloud AI).

### 5. Focus & overwhelm reduction
- **Distraction-free Focus screen** — one text box, a read-aloud button and a
  timer. Nothing else.
- **Focus timer** with 5 / 15 / 25 minute presets, pause and reset.
- **Progressive disclosure** — search and filter controls hide until asked;
  "Distraction-free by default" hides extra controls entirely.
- **Formatting tools stay hidden** unless you switch them on in Settings.

### 6. Export & sharing
- Copy as Markdown, share as text, or export a clean PDF.
- Everything exports in the same readable structure, so notes stay usable in
  other tools.

## Project layout

```
lib/
  main.dart                         App entry / theme
  models/
    task.dart                       Task + tags, dates, notes (backward compatible)
    accessibility_settings.dart     All reading/focus preferences
  services/
    storage.dart                    SharedPreferences storage
    speech_service.dart             Speech-to-text + text-to-speech
    text_utils.dart                 Cleanup, tags, search, summaries
    export_service.dart             Markdown / plain text / PDF / share
  screens/
    todo_screen.dart                Home: capture, list, timeline, topics, dump
    settings_screen.dart            Reading, voice and focus settings
    focus_screen.dart               Distraction-free writing + timer
  widgets/
    readable_text.dart              Preference-aware text + word highlighting
assets/fonts/                       OpenDyslexic (OFL licensed)
test/                               Unit + widget tests
```

## Verification

- `flutter analyze` — clean.
- `flutter test` — 5 tests pass.
- `flutter build web` and `flutter build apk --debug` — pass.
- macOS build requires Xcode command-line tools (`xcodebuild`), which were not
  available in the environment where these changes were made.

## Notes on permissions

Microphone and speech-recognition usage descriptions were added to the macOS
and iOS `Info.plist`, and `RECORD_AUDIO` / `INTERNET` to the Android manifest,
so voice capture works on all three platforms.
