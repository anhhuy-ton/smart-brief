# SmartBrief Roadmap

SmartBrief lets a student press one button, put the phone away, and get a one-minute summary when the lecture ends. All AI runs on the device, behind protocols that let other engines plug in later.

Drafted 2026-12-03, refocused 2026-12-26. Assumes about 10 hours a week, coding with AI, so one "week" below is about 10 hours of work.

## Product decisions

| Topic | Decision |
|---|---|
| Main user | Students in lectures |
| Goal | An impressive portfolio app; a demo-ready build by the end of January 2027, then a free App Store release |
| What sets it apart | A beautiful, fast experience that feels native to iOS |
| Core flow | Big record button in the app → phone away, hands off → one-minute summary is the first thing shown afterwards |
| Moment to remember | Lively recording: waveform, live text while the screen is open, Live Activity and Dynamic Island |
| Must not go wrong | Losing a recording; draining the battery or overheating |
| Content sources | Record in the app; import audio/video files (import is built) |
| Content sources (later) | YouTube/web links (captions only), Share extension |
| AI | Behind two protocols, `SpeechTranscribing` and `LanguageModelProviding`, so engines can be swapped. Ships WhisperKit (speech-to-text) and Apple Foundation Models (text generation). |
| AI (later) | Apple `SpeechAnalyzer` as a second speech engine; possibly cloud models for inference |
| Devices | iPhone with Apple Intelligence only (iPhone 15 Pro and newer), iOS 26+, while Foundation Models is the only inference engine |
| Learning features | None in the January build. Then quiz, lecture Q&A, and flashcards, in that order |
| Languages | English and Vietnamese |
| Architecture | MVVM-C with Combine |
| Design system | [Atlas Design](https://github.com/anhhuy-ton/atlas-design) 3.1.0, theme `midnight` in light and dark via SPM (type prefix `AD`) |
| Storage | SwiftData, on the device only (iCloud sync later) |

## Timeline at a glance

| Phase | Focus | When |
|---|---|---|
| 0 | Foundations, spikes, file import | Done, except the leftovers below |
| 1 | January build: record → one-minute summary | 28 Dec 2026 – 31 Jan 2027 |
| 2 | Quick quiz, Action button and Siri | 1 – 21 Feb 2027 |
| 3 | App Store launch | 22 Feb – 28 Mar 2027 |
| 4+ | Q&A, slide photos, flashcards, more | After launch |

Phase 1 has a fixed date: if it runs late, cut scope using the list at the end of the phase. Phases 2 and 3 are estimates: if they run late, move the launch.

---

## Phase 0 — Foundations (done)

Built: the AI protocols with WhisperKit and Foundation Models adapters, transcript chunking, `SummarizationService` (tested, not yet connected to the app), SwiftData models, file and Photos import with Whisper model download, the library, processing and transcript screens, and the Atlas Design coordinator.

The English and Vietnamese spikes were reported as passing on 2026-12-06. Background and code: [Docs/Phase0-Guide.md](Docs/Phase0-Guide.md).

Leftovers:
- Write the spike results in `Docs/spikes.md`.
- Done on 2026-12-27: GitHub Actions builds the app and runs the unit tests (`.github/workflows/test.yml`).

## Phase 1 — January build (28 Dec – 31 Jan)

Goal: press one button, put the phone away, and read a one-minute summary after class.

### Week 1 (28 Dec – 3 Jan) — A recording that cannot be lost

Built on 2026-12-26 and tried in the simulator with the Mac's microphone:
- `RecordingController`, `MicrophoneCapture` (`AVAudioEngine`, microphone permission, audio background mode) and a plain record screen.
- Audio is saved in 5-second files, joined into one m4a after stopping. The files are deleted only once the Brief is saved.
- A recording becomes a Brief when it is saved. Until then it lives in `Application Support/Recordings`, so recovery does not depend on the database. The Library shows recordings the app left behind: transcribe, keep recording, or discard.
- Pauses for calls and other apps, and resumes when iOS allows it.
- Checks free space before starting, warns below about two hours, and stops while there is still room to save.
- Imports cut off when the app closed are marked as failed on launch, so they can be tried again.

Still to test on a real iPhone (planned for later; development happens on the Mac for now):
- **90 minutes locked.** The recording is saved whole. Write the battery used in `Docs/spikes.md`.
- **Interruptions.** Answer a call, use Siri, plug in a headset. The recording resumes, or the screen says it is paused. A paused recording is only visible in the app until the Live Activity in week 2.
- **Locked phone processing.** Can transcription and the summary run while the phone is locked? iOS limits AI and GPU work in the background. Try `BGContinuedProcessingTask`. Until this is known, assume processing needs the app open. This decides part of week 3.
- **Pocket audio.** Record the same real lecture from a pocket and from the desk, and compare the transcripts.

**Done when:** a 90-minute recording with the phone locked is saved whole, and force-quitting the app halfway keeps everything up to the last few seconds.

### Week 2 (4 – 10 Jan) — Lively recording

Built on 2026-12-26 and tried in the simulator:
- Record screen, always dark: bars that stay in place and follow the voice, elapsed time, haptics on start and stop.
- Live text only while the record screen is open. It stops when the phone locks, never downloads a model, skips silence, and rests at least as long as it works. The final transcript is always made from the saved audio.
- Live Activity and Dynamic Island (`RecordingWidget` target, code shared with the app in `Shared/`): time, state and a stop button. If the app dies, the clock stops within a minute and the card then asks the student to open the app.
- Stopping from the Lock Screen saves at once. Transcription starts when the app is opened, until week 1's locked-phone test says otherwise.
- Settings tab with storage: delete audio but keep the transcript, see and delete each speech model, clear temporary files. Audio is only offered for deletion once its transcript is ready.

Still to test on a real iPhone: haptics, live text speed and heat, the stop button behind Face ID, and how fast temporary files grow. In the simulator Core ML kept an old 1.5 GB copy of the model after app reinstalls, 8.4 GB in all; clearing them left one 1.5 GB copy. If app updates do the same on iPhone, clear old copies automatically.

**Done when:** you can start, lock the phone, follow the recording on the Lock Screen, and stop it from there.

### Week 3 (11 – 17 Jan) — From recording to summary

- After stopping: join audio → transcribe → summarize, reusing the import pipeline. Files from import go through the same summary step.
- Save the summary in SwiftData; regenerate only when the user asks.
- Link each key point to its start time. `BriefSummary.keyPoints` holds plain text today, so carry the chunk's time range through `SummarizationService`; do not let the model invent times.
- Limit the summary to one sentence and 3–5 key points.
- Check Apple Intelligence availability. If it is off, explain why and link to Settings; recording and transcripts still work.
- Handle near-silent audio. Whisper makes up lines such as "Thank you." when nobody speaks (seen on 2026-12-26), and they would end up in the summary.
- Handle errors: context window exceeded (smaller chunks, then retry), guardrail refusals, model not ready, app sent to the background. A failed summary never loses the audio or transcript.

**Done when:** a real lecture goes from the stop button to a saved summary, and a failed step can be retried on its own.

**Status (2026-12-27):** built. A 10-minute Vietnamese lecture went from file to saved summary in the iOS 27.3 simulator. Not tried yet: a real iPhone, and leaving the app while it summarizes.

- `KeyPointLocator` finds the time of a point by comparing its words with the transcript. No clear match means no time.
- On a Mac (M4 Pro) the model needs 15–20 s for a 10-minute lecture and about 40 s for a 60-minute one.
- Whisper reports full confidence for the lines it makes up, so `MadeUpSpeech` drops known phrases that are spread over a long silence.
- The model does not work in the iOS 26.5 simulator on macOS 27.3. Use the iOS 27.3 simulator to test summaries, and expect errors in the first minute after it starts.

### Week 4 (18 – 24 Jan) — One-minute summary screen

- Done in week 3: Summary is the first screen of a finished Brief: the one-sentence summary, then key point cards that appear one by one. The transcript is one tap away, and tapping a point opens it there.
- Done on 2026-12-27: `AudioPlayer`. Tap a transcript line to play it; a key point opens the transcript with the player waiting at that time. If the audio was deleted, the player says so. It also has controls for the Lock Screen, Control Center and headphones; the simulator does not show them, so try them on a real iPhone.
- Done in week 3: share the summary as text or Markdown.
- Read the summaries of at least 3 real lectures (English and Vietnamese) and tune the prompts. Done on 2026-12-27 for the two test lectures: the lecture is split into up to 8 even parts, so the points cover all of it, and a refused part is tried again in halves. Still needed: real lectures of the student's own.

**Done when:** a summary can be read in about a minute and every key point plays the matching part of the lecture.

### Week 5 (25 – 31 Jan) — Demo polish

- Include a sample lecture with its transcript and summary, so the app shows its value on first launch without a wait.
- Rehearse the demo in airplane mode, with the Whisper model downloaded beforehand.
- Polish motion, dark mode, Dynamic Type and VoiceOver on the record and summary screens.
- Record a 30-second demo video and write a README for the portfolio.
- Put the build on TestFlight if there is time.

**Done when:** you can show the whole flow in 30 seconds, in airplane mode, without explaining anything.

**If time runs short, cut in this order:** TestFlight, Markdown sharing, live text, key points appearing one by one. Never cut recording recovery or tap-to-play.

## Phase 2 — Quick quiz and faster start (1 – 21 Feb)

- **Quick quiz:** 3–5 questions per lecture with instant feedback. A wrong answer plays the part of the lecture that explains it. Builds on the existing `Quiz` models.
- Save each attempt and its score.
- **Quiz status (2026-12-27):** built early and tried in the iOS 27.3 simulator. The student starts it from the summary; it takes about 25–50 s to write 3–5 questions.
  - Each question comes from its own two-minute passage near a key point. Never list earlier questions in the prompt: the model copies them.
  - The model must solve its own question without the key, or the question is dropped. A few doubtful ones still get through, so read 10 quizzes by hand.
  - Not tried yet: a real iPhone.
- **Start faster:** one App Intent that starts recording from the Action button, Siri and Shortcuts.

**Done when:** 10 test quizzes have no repeated questions and no wrong answer keys, and recording starts from the Action button.

## Phase 3 — App Store launch (22 Feb – 28 Mar)

- Onboarding (3 screens): what the app does, that everything stays on the device, and microphone permission.
- A reminder to follow the school's rules and get permission before recording a lecture.
- Settings: choose the Whisper model (deleting it is done).
- Vietnamese UI with String Catalogs.
- Accessibility: Dynamic Type, VoiceOver labels, and contrast checks on every screen.
- Performance: test a 2-hour recording, low battery, and low storage.
- Privacy: `PrivacyInfo.xcprivacy`, App Store privacy label set to "Data Not Collected", and a simple privacy policy page.
- Screenshots and App Store text in English and Vietnamese.
- Note in App Review notes that the app needs Apple Intelligence; set the right device requirements.
- TestFlight with 5–10 students for 2 weeks, fix what they find, then submit.

**Done when:** SmartBrief 1.0 is live on the App Store.

## Phase 4+ — After launch (in priority order, not commitments)

1. **Lecture Q&A:** ask a question and get an answer from the transcript, with timestamps that play the source.
2. **Slide photos:** take a photo during a lecture, pinned to its time; text in the photo feeds the summary.
3. **Flashcards and review:** cards from the lecture's key terms, editable, scheduled with SM-2 (or FSRS), with a daily queue, a reminder, and a widget for cards due.

Unranked ideas:
- **`AppleSpeechTranscriber`:** a second `SpeechTranscribing` implementation on Apple's `SpeechAnalyzer`. No Whisper download for supported languages.
- **Cloud inference:** a `LanguageModelProviding` implementation for a cloud model, using JSON Schema output. Needs an API-key strategy (your own backend proxy, not a key in the app), a privacy policy update, a new App Store privacy label, and asking the user before any content leaves the device. It could also support devices without Apple Intelligence.
- YouTube/web links using existing captions only (no media download).
- Share extension (from Voice Memos, Files, Safari).
- iCloud sync with SwiftData + CloudKit.
- iPad layout.

---

## Architecture

### Layers

```
SmartBrief/
├── SmartBrief/          SmartBriefApp (entry point)
├── App/                 coordinators, tabs, dependency container, theme
├── Features/            SwiftUI screens and their view models
│   ├── Library/         list, record button, unfinished recordings
│   ├── Import/          source picker, processing
│   ├── Recording/
│   ├── Transcript/
│   ├── Settings/        storage, about
│   ├── Summary/         week 3
│   ├── Quiz/
│   └── Shared/          display names and pickers used by several screens
├── Services/            no UI
│   ├── Import/          ImportJob, ImportService
│   ├── Recording/       RecordingController, RecordingStore, LiveTranscript, RecordingActivity
│   ├── Generation/      SummarizationService, QuizGenerator, Prompts
│   │   └── Apple/       @Generable twins of the app's models
│   ├── Chunking/        TranscriptChunker (sized from the provider's context window)
│   ├── Audio/           AudioExtractor, Player (later)
│   └── Storage/         StorageService
├── Models/              SwiftData models, Codable summary and quiz types
├── AI/                  engines behind protocols; knows nothing about SmartBrief's models
│   ├── Speech/          SpeechTranscribing, WhisperKit/, Apple/ (later)
│   └── LLM/             LanguageModelProviding, Apple/, Cloud/ (later)
├── Shared/              code in both the app and the widget
├── RecordingWidget/     Live Activity (widget extension target)
└── Resources/
```

Dependencies point down: `App` → `Features` → `Services` → `Models` → `AI`. `AI` uses nothing from the other folders.

Only the `AI/*/Apple`, `AI/*/WhisperKit` and `AI/*/Cloud` folders may import `Speech`, `FoundationModels`, `WhisperKit` or a cloud SDK. The one exception is `Services/Generation/Apple`, whose `@Generable` twins need `FoundationModels`. Everything else sees only the protocols.

No local packages yet. `AI` becomes one (`SmartBriefAI`) when a second provider arrives, another target needs it, or builds get too slow.

### AI providers

Two protocols, picked at app start by the dependency container (later from a Settings choice):

```swift
nonisolated protocol SpeechTranscribing: Sendable {
    var engine: SpeechEngine { get }
    func availability(for locale: Locale) async -> ProviderAvailability
    func prepareAsset(for locale: Locale) -> AsyncThrowingStream<Double, Error>
    func transcribe(fileAt url: URL, locale: Locale) -> AsyncThrowingStream<TranscriptSegment, Error>
}

nonisolated protocol LanguageModelProviding: Sendable {
    var capabilities: ModelCapabilities { get }
    func availability(for locale: Locale) async -> ProviderAvailability
    func streamText(_ request: GenerationRequest) -> AsyncThrowingStream<String, Error>
    func generate<Output: StructuredOutput>(_ request: GenerationRequest, as type: Output.Type) async throws -> Output
}
```

Phase 1 adds `transcribeLive(...)`, fed by the recorder's audio. Full code is in [Docs/Phase0-Guide.md](Docs/Phase0-Guide.md).

- **Neutral types:** `TranscriptSegment` (text, start, end, confidence), `TranscriptUpdate` (volatile or final text), `ProviderAvailability` (`available`, `needsDownload`, `unsupportedDevice`, `unsupportedLocale`, `disabledByUser`), and `ModelCapabilities` (`contextWindowTokens`, `isOnDevice`).
- **Shared error type:** each adapter maps its own errors (Foundation Models guardrail and context-window errors, WhisperKit model errors, HTTP errors) to one `AIError` enum, so features handle errors once.
- **Structured output:** `@Generable` only exists in Foundation Models, so app models stay plain `Codable` (`StructuredOutput`). Each app model has a `@Generable` twin with the same property names in `Services/Generation/Apple`. The Apple adapter generates with its schema and decodes the JSON into the app model. A cloud adapter would add its own JSON Schema protocol the same way. Text streams; typed results come back whole. The January build animates the finished summary in; partial typed streaming can come later if needed.
- **Prompts** live in one place (`Services/Generation/Prompts.swift`), written in plain text, so they can be tuned per provider.
- **Keep the protocols small.** Check every method against "could another engine (Apple, a cloud API) do this?" before adding it.

- **Coordinators** own navigation (`NavigationStack` path, sheets), build view models, and inject services. Views never push screens themselves.
- **View models** are `@MainActor` `ObservableObject`s with `@Published` state, and talk to services through protocols so they can be tested with fakes.
- **Services** use `async`/`await`. The AI protocols return `AsyncThrowingStream`s, not Combine publishers.

### Combine and async/await

You chose Combine, and Apple's new APIs are async. Keep the boundary clear:

- Services expose `async` functions and `AsyncSequence` streams.
- View models start a `Task`, read the stream, and assign to `@Published` properties. Use Combine for what it is good at inside the view model: debounced search, combining several published values, and form validation.
- Write one small adapter (`AsyncSequence` → `AnyPublisher`) only if you really need a publisher, and cancel the `Task` when the view model goes away.

### Using Atlas Design

| SmartBrief need | Atlas Design part |
|---|---|
| Library list, settings | `List` + `ADListRow`, `ADIconTile` |
| Summary blocks | `ADCard` (`grouped`, `tinted`) |
| Actions | `ADButton` (`prominent`, `bordered`, `plain`) |
| Generation progress | `ADProgressBar`, native `ProgressView` |
| Errors and notices | `ADBanner`, `ADToast`, `ADDialog` |
| Empty library, AI unavailable | `ADEmptyState` |
| Key terms, filters | `ADChip`, `ADFlowLayout` |
| Options sheets | `adBottomSheet` |

Missing in Atlas Design, to add there generically (per its growth policy), each with tests and a Gallery screen:

- A record button and a waveform (Phase 1, week 2)
- A skeleton/placeholder while the summary is generated, if `.adPlaceholder` is not enough (Phase 1, week 4)
- A flip card (with flashcards, after launch)

### Testing

- Unit tests for view models with fake services, the chunking logic, recording recovery, and later the SM-2 scheduler.
- Fake `SpeechTranscribing` and `LanguageModelProviding` implementations for tests and previews.
- A shared contract test suite that every provider adapter must pass (same inputs, checks on output shape and error mapping), run by hand against the real engines.
- Snapshot or preview checks for Atlas Design-based screens.
- Test the real model only by hand, with the saved test transcripts, since its output changes between runs.

## Risks

| Risk | Impact | Plan |
|---|---|---|
| A recording is lost (crash, call, full storage) | The user never trusts the app again | Save in short finished files, recover on launch, warn about low storage |
| Battery drain or heat in a 90-minute lecture | Users stop recording | Only record while the phone is locked; transcribe afterwards; measure in week 1 |
| iOS stops AI work while the phone is locked | No summary waiting after class | Test in week 1; fall back to processing when the app opens, with clear progress |
| Quiet or noisy audio from a pocket or back row | Poor transcript and summary | Compare pocket and desk in week 1; suggest where to put the phone |
| January date is tight at 10h/week | No demo to show | Follow the cut list in Phase 1; week 5 is polish and can absorb delays |
| Vietnamese summaries weaker than English | Half the language scope | Judge real lectures in week 4; ship English first if needed |
| Protocols shaped too closely to one engine | Painful second adapter later | Neutral types, `Codable` models, a contract test suite |
| Whisper models are large (up to ~626 MB) and the first load is slow | Bad first impression, storage complaints | Download on Wi-Fi with clear progress; pick the smallest model that is accurate enough |
| 4K-token context window | Long content gets cut or summarized badly | Map-reduce chunking, already in `SummarizationService` |
| Slow generation on long content | Users give up | Show progress, keep work going in the background where iOS allows, save results |
| Apple Intelligence-only devices | Smaller audience, review questions | Clear availability screen; explain in App Review notes |
| Model gives wrong quiz answers | Users learn wrong things | Base questions on source text, show explanations, let users report a bad question |
| Atlas Design changes break SmartBrief | Rework | Pin to semver tags; bump on purpose |
| 10h/week pace | Momentum loss | Small "done when" goals per week |
