# Kind Tasks

## Make starting easier. Keep the rest out of your way.

Kind Tasks is a calmer place to catch what is on your mind, see one useful next
step, and work at a pace that feels right. Tasks, notes, voice capture, focus
tools and reading comfort live together without making you choose a system
before you can begin. It grew out of the original Flutter todo app; existing
tasks are preserved automatically.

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
- **Quick reading profiles** for Comfort, More space and Low glare, with every
  setting still available for fine tuning.
- **Four backgrounds**: Cream, Soft gray, Dark and System.
- **Comfortable reader** for tasks and notes, with adjustable read-aloud speed,
  spoken-word highlighting and a movable reading ruler.
- **Colorized syllables** highlight alternating syllable groups while you read.
- **High contrast text** follows the selected light or dark reading background.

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
- **Scan a page** from the camera or photo library, correct recognized text,
  read it in the comfortable reader, or save it as a note.
- **One next step** gets the most relevant open task out of the pile, with a
  gentle prompt to split it into smaller steps.
- **At-a-glance progress** shows how many actionable tasks are still open.
- **Distraction-free Focus screen** — one text box, a read-aloud button and a
  timer. Nothing else.
- **Focus timer** with 5 / 15 / 25 minute presets, pause and reset.
- **Progressive disclosure** — search and filter controls hide until asked;
  "Distraction-free by default" hides extra controls entirely.
- **Formatting tools stay hidden** unless you switch them on in Settings.

### 6. Todoist-style structure
- **Natural-language capture** — "Call mum tomorrow #family urgent" becomes a
  task with a due date, tag and priority as you type.
- **Due dates** with Today/Tomorrow labels and gentle overdue highlighting.
- **Recurring tasks** — daily, weekly, monthly or yearly. Completing one adds
  the next automatically.
- **Subtasks / steps** — break a big task into small checkboxes (progress shown
  on the card).
- The detail screen keeps all of this behind a "More" switch so it never
  overwhelms the simple capture flow.

### 7. Obsidian-style notes
- **Markdown notes** with a plain preview (headings, bullets, checkboxes, bold,
  `[[wikilinks]]`) that keeps your dyslexia-friendly font and spacing.
- **Backlinks** — see which notes point to the one you are reading.
- **Connections view** — a calm, list-based alternative to a busy graph view.
- **Daily notes view** — notes and tasks grouped by the day they were created.
- **Copy notes for Obsidian** — exports Markdown with wikilinks intact, ready
  to drop into a vault.

### 8. Local AI (Ollama)
- Runs on **your own machine** through `http://127.0.0.1:11434` with
  `qwen3.8:27b` by default (change both in Settings).
- **AI capture** — a sentence becomes structured title, tags, priority and due
  date.
- **What did I mean?** — gently expands a short note without inventing facts.
- **Shorten** and **suggest tags** for long or messy notes.
- **Split with AI** — turns a task into small steps.
- **Ask AI** — questions answered against your own tasks, in short kind
  sentences.
- If Ollama is off, busy or slow, every feature falls back to simple offline
  rules; the app never blocks.

### 9. Export & sharing
- Copy as Markdown, copy notes for Obsidian, share as text, or export a clean
  PDF (now including dates, steps and tags).
- Everything exports in the same readable structure, so notes stay usable in
  other tools.

## Project layout

```
lib/
  main.dart                         App entry / theme
  models/
    task.dart                       Tasks/notes + dates, recurrence, steps
    subtask.dart                    Checklist items
    accessibility_settings.dart     Reading, focus and AI preferences
  services/
    storage.dart                    SharedPreferences storage
    speech_service.dart             Speech-to-text + text-to-speech
    text_utils.dart                 Cleanup, tags, search, summaries
    markdown_service.dart           [[links]], backlinks, quick parsing
    ai_service.dart                 Local Ollama client with offline fallback
    export_service.dart             Markdown / Obsidian / PDF / share
  screens/
    reading_screen.dart             Adjustable read aloud + movable reading ruler
    scan_screen.dart                Camera/photo OCR with editable text capture
    todo_screen.dart                Home: capture, list, timeline, topics, notes,
                                    connections, daily, dump
    task_detail_screen.dart         Dates, steps, tags, Markdown, AI actions
    settings_screen.dart            Reading, voice, focus and AI settings
    focus_screen.dart               Distraction-free writing + timer
  widgets/
    readable_text.dart              Preference-aware text + word highlighting
assets/fonts/                       OpenDyslexic (OFL licensed)
test/                               Unit + widget tests
```

## Verification

- `flutter analyze` — clean.
- `flutter test` — 8 tests pass (including new fields, natural-language
  capture, wikilinks/backlinks and recurrence).
- `flutter build web` and `flutter build apk --debug` — pass.
- macOS build requires Xcode command-line tools (`xcodebuild`), which were not
  available in the environment where these changes were made.

## Notes on permissions

Microphone and speech-recognition usage descriptions were added to the macOS
and iOS `Info.plist`, and `RECORD_AUDIO` / `INTERNET` to the Android manifest,
so voice capture works on all three platforms.
