# SmartBrief Roadmap

SmartBrief turns lectures, meetings, and other audio or video into summaries, quizzes, and flashcards. v1 runs all AI on the device, behind protocols that let other engines plug in later.

Drafted 2026-12-03. Assumes about 10 hours a week, so one "week" below is about 10 hours of work.

## Product decisions

| Topic | Decision |
|---|---|
| Goal | Free App Store release, built to learn Apple's on-device AI |
| Content sources (v1) | Record in the app; import audio/video files (m4a, mp3, wav, mp4, mov) |
| Content sources (later) | YouTube/web links (captions only), Share extension |
| AI | Behind two protocols, `SpeechTranscribing` and `LanguageModelProviding`, so engines can be swapped. v1 ships WhisperKit (speech-to-text) and Apple Foundation Models (text generation). |
| AI (later) | Apple `SpeechAnalyzer` as a second speech engine; possibly cloud models for inference |
| Devices | iPhone with Apple Intelligence only (iPhone 15 Pro and newer), iOS 26+, while Foundation Models is the only inference engine |
| Learning features (v1) | Summary, quiz, flashcards with spaced repetition |
| Languages | English and Vietnamese (Vietnamese to be confirmed in Phase 0) |
| Architecture | MVVM-C with Combine |
| Design system | [MoonUI](https://github.com/anhhuy-ton/MoonUI) 1.0.0 via SPM |
| Storage | SwiftData, on the device only (iCloud sync later) |

## Timeline at a glance

| Phase | Focus | Weeks | Ends around |
|---|---|---|---|
| 0 | Foundations and spikes | 1–3 | late Dec 2026 |
| 1 | Capture and transcribe | 4–7 | late Jan 2027 |
| 2 | Summaries | 8–11 | late Feb 2027 |
| 3 | Quizzes | 12–14 | mid Mar 2027 |
| 4 | Flashcards and review | 15–18 | mid Apr 2027 |
| 5 | Polish and App Store launch | 19–23 | late May 2027 |
| 6+ | After launch | — | — |

Leave about 20% slack: a phase that runs long pushes the launch, not the scope.

---

## Phase 0 — Foundations and spikes (weeks 1–3)

Goal: answer the risky questions before building on them.

### Spikes (throwaway code, write down the results)
- **Vietnamese check.** Does `SystemLanguageModel.default.supportsLocale(_:)` say yes for Vietnamese? How accurate is Whisper on a 10-minute Vietnamese recording? Try both. **If either fails, Vietnamese moves to Phase 6 and v1 ships in English only.**
- **Whisper model choice.** Compare `base`, `small` and the device's recommended model (usually `large-v3-v20240930_626MB`) for download size, first-load time, speed and Vietnamese accuracy.
- **Long content.** Transcribe a 60-minute English lecture. Measure how long it takes, the transcript length in tokens, and battery use.
- **Chunked summary.** The model's context window is about 4K tokens, so a long transcript needs a map-reduce pattern: split it into chunks of about 2,500 tokens on sentence boundaries, summarize each chunk, then summarize the chunk summaries. Measure total time and judge quality on 3 real transcripts.
- **Typed output.** Generate a `@Generable` quiz from one chunk and check that it is valid and sensible.

### AI protocols
- Define `SpeechTranscribing` and `LanguageModelProviding` and the provider-neutral types they use (see "AI providers" under Architecture).
- Write the Apple adapters only far enough to run the spikes through the protocols, so the spikes also test the protocol shape.
- Add fake providers that return fixed results, for tests and SwiftUI previews.

### Project setup
- Swift 6 language mode, strict concurrency (to match MoonUI).
- Add MoonUI as an SPM dependency pinned to `1.0.0`. The repo is private, so add your GitHub account in Xcode → Settings → Accounts.
- Apply `.moonTheme(...)` at the root with a SmartBrief tint in the `AccentColor` asset.
- Folder structure (see Architecture below), SwiftLint optional, and a GitHub Actions workflow that builds and tests.
- **Coordinator in MoonUI.** MoonUI's `CLAUDE.md` names a `Coordinator/` folder, but 1.0.0 does not include it. Following MoonUI's own growth policy, build `Coordinator`, `CoordinatorView`, and the presentation types there (generic, with tests and a Gallery screen), tag `1.1.0`, then use it in SmartBrief.

Step-by-step guide with code: [Docs/Phase0-Guide.md](Docs/Phase0-Guide.md).

**Done when:** the spike results are written in `Docs/spikes.md`, the language scope is decided, and the app launches into an empty MoonUI-themed library screen through the app coordinator.

## Phase 1 — Capture and transcribe (weeks 4–7)

Goal: get content into the app and turn it into text.

- **Availability gate:** check `SystemLanguageModel.default.availability`. If Apple Intelligence is off or unsupported, show a MoonUI empty state that explains why, with a link to Settings.
- **`WhisperKitTranscriber`:** the first `SpeechTranscribing` implementation (written in Phase 0). Features only see the protocol.
- **Record:** `AVAudioEngine` → `SpeechTranscribing` (WhisperKit's `AudioStreamTranscriber` underneath) for a live transcript while recording; save the audio file too. Handle microphone permission, interruptions (calls), and background recording (audio background mode).
- **Import:** pick files with `fileImporter` or `PhotosPicker`, pull the audio track out of video with `AVAssetReader`, then transcribe offline with a progress bar.
- **Whisper model download:** a first-run screen that downloads the chosen Whisper model on Wi-Fi with progress, plus a Settings option to delete or change it.
- **Data model (SwiftData):** `Brief` (title, created date, source type, duration, locale, audio file path), `TranscriptSegment` (text, start and end time).
- **Library screen:** inset grouped `List` with `MoonListRow`, search by title, swipe to delete.
- **Transcript screen:** segments with timestamps; tap one to play the audio from there.

**Done when:** you can record a 30-minute talk or import a 60-minute video and get a saved transcript you can scroll and play back.

## Phase 2 — Summaries (weeks 8–11)

Goal: the core value. A clear, structured summary of any length of content.

- **`FoundationModelsProvider`:** the first `LanguageModelProviding` implementation, built on `LanguageModelSession`.
- `SummarizationService` depends only on `LanguageModelProviding`, and uses the map-reduce pipeline from the Phase 0 spike. Chunk size comes from the provider's `contextWindowTokens`, not a hard-coded number.
- A plain `Codable` summary type in `Models/`, for example: `title`, `oneLineSummary`, `keyPoints: [String]`, `sections: [Section(heading, bullets, startTime)]`, `keyTerms: [Term(word, definition)]`. The Apple adapter has a matching `@Generable` type and maps it to this one.
- Stream partial results through the protocol so the summary fills in as it is written. The Apple adapter uses `streamResponse` and its `PartiallyGenerated` types underneath.
- Summary length options: short, standard, or detailed.
- Handle errors: `exceededContextWindowSize` (split into smaller chunks and retry), guardrail violations, model not ready, and app sent to the background.
- Cache the summary in SwiftData and only regenerate it when the user asks.
- Summary screen: MoonUI cards for the one-line summary, key points, and sections; tap a section to jump to its time in the audio.
- Export or share the summary as text or Markdown.
- Write a small set of test transcripts and check summaries by hand after each prompt change.

**Done when:** a 60-minute lecture gives a useful summary in under about 2 minutes on an iPhone 15 Pro.

## Phase 3 — Quizzes (weeks 12–14)

- A `Codable` `Quiz` (with a `@Generable` twin in the Apple adapter) with questions: multiple choice (4 options, one correct, an explanation) and true/false. Use `@Guide` to limit counts and lengths.
- Generate questions from the summary's sections plus source chunks, so they cover the whole piece of content.
- Quiz flow: one question per screen, a progress bar, instant feedback with the explanation, and a results screen.
- Save each attempt and its score; show past scores on the Brief.
- Settings: number of questions and difficulty.

**Done when:** a quiz on any Brief has no repeated questions and no wrong answer keys in 10 test runs.

## Phase 4 — Flashcards and review (weeks 15–18)

- Generate cards from the summary's key terms and points (`Flashcard { front, back }`, generated through `LanguageModelProviding`); the user can edit, add, or delete them.
- Spaced repetition with the SM-2 algorithm (or FSRS if you want a stretch goal): `ReviewState` holds ease, interval, and due date.
- A daily review queue across all Briefs, with "Again / Hard / Good / Easy" buttons.
- Local notification for the daily review reminder.
- Simple stats: cards due, review streak.

**Done when:** you can study every day for a week and each card comes back on the schedule SM-2 says.

## Phase 5 — Polish and App Store launch (weeks 19–23)

- Onboarding (3 screens): what the app does, that everything stays on the device, and microphone permission.
- Vietnamese UI with String Catalogs (if Vietnamese is in scope after Phase 0).
- Accessibility: Dynamic Type, VoiceOver labels, and contrast checks on every screen.
- Performance: test a 2-hour file, low battery, and low storage.
- Privacy: `PrivacyInfo.xcprivacy`, App Store privacy label set to "Data Not Collected", and a simple privacy policy page.
- App icon, screenshots, App Store text in English (and Vietnamese).
- Note in App Review notes that the app needs Apple Intelligence; set the right device requirements.
- TestFlight with 5–10 friends for 2 weeks, fix what they find, then submit.

**Done when:** SmartBrief 1.0 is live on the App Store.

## Phase 6+ — After launch (ideas, not commitments)

- **`AppleSpeechTranscriber`:** a second `SpeechTranscribing` implementation on Apple's `SpeechAnalyzer`. No model download for supported languages, so it could be a lighter option in Settings.
- **Cloud inference:** a `LanguageModelProviding` implementation for a cloud model, using JSON Schema output. Needs an API-key strategy (your own backend proxy, not a key in the app), a privacy policy update, a new App Store privacy label, and asking the user before any content leaves the device. With a cloud or other non-Apple model, devices without Apple Intelligence could also be supported.
- YouTube/web links using existing captions only (no media download).
- Share extension (from Voice Memos, Files, Safari).
- iCloud sync with SwiftData + CloudKit.
- Chat with a Brief: ask questions answered from its transcript chunks.
- App Intents and Shortcuts ("Summarize my last recording"), a Live Activity while recording, widgets for cards due.
- iPad layout.
- Vietnamese, if it was cut from v1.

---

## Architecture

### Layers

```
SmartBrief/
├── App/                 SmartBriefApp, AppCoordinator, dependency container
├── Coordinators/        LibraryCoordinator, CaptureCoordinator, StudyCoordinator
├── Features/
│   ├── Library/         View + ViewModel
│   ├── Capture/         Record, Import
│   ├── Transcript/
│   ├── Summary/
│   ├── Quiz/
│   └── Flashcards/
├── AI/
│   ├── Speech/
│   │   ├── SpeechTranscribing.swift      protocol + neutral types
│   │   ├── WhisperKit/                   WhisperKitTranscriber
│   │   └── Apple/                        later (SpeechAnalyzer)
│   └── LLM/
│       ├── LanguageModelProviding.swift  protocol + neutral types
│       ├── Apple/                        FoundationModelsProvider, @Generable twins
│       └── Cloud/                        later
├── Services/
│   ├── Generation/      SummarizationService, QuizService, FlashcardService (use LanguageModelProviding)
│   ├── Chunking/        TranscriptChunker (sized from the provider's context window)
│   ├── Audio/           Recorder, Player, AudioExtractor
│   └── Review/          SpacedRepetitionScheduler
├── Models/              SwiftData models, Codable Summary/Quiz/Flashcard
└── Resources/
```

Only the `AI/*/Apple`, `AI/*/WhisperKit` and `AI/*/Cloud` folders may import `Speech`, `FoundationModels`, `WhisperKit` or a cloud SDK. Everything else sees only the protocols. Later this boundary can become its own local SPM package (`SmartBriefAI`) so the compiler enforces it.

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

Phase 1 adds `transcribeLive(...)` for the microphone. Full code is in [Docs/Phase0-Guide.md](Docs/Phase0-Guide.md).

- **Neutral types:** `TranscriptSegment` (text, start, end, confidence), `TranscriptUpdate` (volatile or final text), `ProviderAvailability` (`available`, `needsDownload`, `unsupportedDevice`, `unsupportedLocale`, `disabledByUser`), and `ModelCapabilities` (`contextWindowTokens`, `isOnDevice`).
- **Shared error type:** each adapter maps its own errors (Foundation Models guardrail and context-window errors, WhisperKit model errors, HTTP errors) to one `AIError` enum, so features handle errors once.
- **Structured output:** `@Generable` only exists in Foundation Models, so app models stay plain `Codable` (`StructuredOutput`). The Apple adapter keeps a `@Generable` twin with the same property names, generates with its schema, and decodes the JSON into the app model. A cloud adapter would add its own JSON Schema protocol the same way. Text streams; typed results come back whole. Partial typed streaming can come in Phase 2 if needed.
- **Prompts** live in one place (`Prompts/`), written in plain text, so they can be tuned per provider.
- **Keep the protocols small.** Check every method against "could another engine (Apple, a cloud API) do this?" before adding it.

- **Coordinators** own navigation (`NavigationStack` path, sheets), build view models, and inject services. Views never push screens themselves.
- **View models** are `@MainActor` `ObservableObject`s with `@Published` state, and talk to services through protocols so they can be tested with fakes.
- **Services** use `async`/`await`. The AI protocols return `AsyncThrowingStream`s, not Combine publishers.

### Combine and async/await

You chose Combine, and Apple's new APIs are async. Keep the boundary clear:

- Services expose `async` functions and `AsyncSequence` streams.
- View models start a `Task`, read the stream, and assign to `@Published` properties. Use Combine for what it is good at inside the view model: debounced search, combining several published values, and form validation.
- Write one small adapter (`AsyncSequence` → `AnyPublisher`) only if you really need a publisher, and cancel the `Task` when the view model goes away.

### Using MoonUI

| SmartBrief need | MoonUI part |
|---|---|
| Library list, settings | `List` + `MoonListRow`, `MoonIconTile` |
| Summary blocks | `MoonCard` (`grouped`, `tinted`) |
| Actions | `MoonButton` (`prominent`, `bordered`, `plain`) |
| Generation progress | `MoonProgressBar`, native `ProgressView` |
| Errors and notices | `MoonBanner`, `MoonToast`, `MoonDialog` |
| Empty library, AI unavailable | `MoonEmptyState` |
| Key terms, filters | `MoonChip`, `MoonFlowLayout` |
| Options sheets | `moonBottomSheet` |

Missing in MoonUI, to add there generically (per its growth policy), each with tests and a Gallery screen:

- `Coordinator` (Phase 0)
- A record button with a level meter (Phase 1)
- A selectable answer row with correct and wrong states (Phase 3)
- A flip card (Phase 4)
- A skeleton/placeholder for streaming text, if `.moonPlaceholder` is not enough (Phase 2)

### Testing

- Unit tests for view models with fake services, the chunking logic, and the SM-2 scheduler.
- Fake `SpeechTranscribing` and `LanguageModelProviding` implementations for tests and previews.
- A shared contract test suite that every provider adapter must pass (same inputs, checks on output shape and error mapping), run by hand against the real engines.
- Snapshot or preview checks for MoonUI-based screens.
- Test the real model only by hand, with the saved test transcripts, since its output changes between runs.

## Risks

| Risk | Impact | Plan |
|---|---|---|
| Vietnamese not supported well by speech or the model | Half the language scope | Check in Phase 0; ship English first if needed |
| Protocols shaped too closely to one engine | Painful second adapter later | Neutral types, `Codable` models, a contract test suite |
| Whisper models are large (up to ~626 MB) and the first load is slow | Bad first impression, storage complaints | Download on Wi-Fi with clear progress; pick the smallest model that is accurate enough |
| 4K-token context window | Long content gets cut or summarized badly | Map-reduce chunking, tested in Phase 0 |
| Slow generation on long content | Users give up | Stream results, keep work going in the background, cache results |
| Apple Intelligence-only devices | Smaller audience, review questions | Clear availability screen; explain in App Review notes |
| Model gives wrong quiz answers | Users learn wrong things | Base questions on source text, show explanations, let users report a bad question |
| MoonUI changes break SmartBrief | Rework | Pin to semver tags; bump on purpose |
| 10h/week pace | Momentum loss | Small "done when" goals per phase; cut scope before moving the launch date |
