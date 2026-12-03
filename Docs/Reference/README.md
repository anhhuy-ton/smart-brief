# Phase 0 Reference Implementation

Complete reference code for Phase 0 (no UI). The folders mirror the project, one type per file, so `Docs/Reference/AI/Speech/SpeechEngine.swift` belongs at `AI/Speech/SpeechEngine.swift`.

These files sit in `Docs/`, which is not part of any target, so they never compile into the app. Read them, then type your own version in the real folders.

Checked on 2026-12-03: every file typechecks with Xcode 26.6, the iOS 26.5 SDK, WhisperKit 1.1.1 (`argmax-oss-swift`) and this project's settings (Swift 6, default actor isolation MainActor, approachable concurrency). Nothing has run on a device yet.

It uses `prepareAsset(for:)` to match your `SpeechTranscribing.swift`.

## Build order

Build after each step; each one compiles on its own once the steps before it are done.

| Step | Files | Needs |
|---|---|---|
| 1. Shared types | `AI/UnavailableReason`, `AI/ProviderAvailability`, `AI/AIError` | — |
| 2. Speech contract | `AI/Speech/SpeechEngine`, `AI/Speech/TranscriptSegment`, `AI/Speech/SpeechTranscribing` | 1 |
| 3. WhisperKit adapter | `AI/Speech/WhisperKit/WhisperKitTranscriber` | 2, WhisperKit package |
| 4. LLM contract | `AI/LLM/ModelCapabilities`, `AI/LLM/GenerationRequest`, `AI/LLM/StructuredOutput`, `AI/LLM/LanguageModelProviding` | 1 |
| 5. App models | `Models/ChunkSummary`, `Models/BriefSummary`, `Models/Quiz`, `Models/QuizQuestion` | 4 |
| 6. Foundation Models adapter | `AI/LLM/Apple/Generated/*`, `AI/LLM/Apple/FoundationModelsSchemaProviding`, `AI/LLM/Apple/*+FoundationModels`, `AI/LLM/Apple/FoundationModelsProvider` | 5 |
| 7. Chunking | `Services/Chunking/*` | 2, 4 |
| 8. Summarization | `Services/Generation/Prompts`, `Services/Generation/SummarizationService` | 5, 7 |
| 9. Fakes | `AI/Fakes/*` | 2, 5 |
| 10. Dependencies | `App/AppDependencies` | 3, 6, 8, 9 |
| 11. Tests | `SmartBriefTests/*` | all |

## Tests

| File | What it does | Where it runs |
|---|---|---|
| `TranscriptChunkerTests` | Budget respected, timestamps kept, oversized segments split | Anywhere, fast |
| `GeneratedTwinDecodingTests` | Each `@Generable` copy decodes into its app model, which catches renamed properties | Anywhere, fast |
| `WhisperSmokeTests` | Downloads `tiny` and transcribes a 1-minute clip (`clip-en-1min.m4a`) | Device or simulator, needs network |
| `Phase0SpikeTests` | The Phase 0 measurements: languages, Whisper model comparison, 60-minute summary, quiz | iPhone 15 Pro or newer only, slow |

Audio files the tests expect, added to the **SmartBriefTests** target: `clip-en-1min.m4a`, `lecture-en-60min.m4a`, `lecture-vi-10min.m4a`.

## Things that are easy to get wrong

- **`nonisolated` on every AI type.** The app target makes types `@MainActor` by default. Leave `nonisolated` off a `Codable` model and the providers can't decode it off the main thread.
- **The `@Generable` copies must use the same property names as the app models.** `GeneratedTwinDecodingTests` fails if they drift.
- **`WhisperKitTranscriber` is an `actor`,** because the WhisperKit pipeline is a class that changes state and isn't thread-safe. Its stream-returning methods are `nonisolated` and call into the actor from a `Task`.
- **`SummarizationService.summarize` is `@concurrent`,** so it runs off the main thread even when a view model on the main thread calls it.
- **A new `LanguageModelSession` per request.** Sessions keep conversation history, and each chunk must start empty.

See [../Phase0-Guide.md](../Phase0-Guide.md) for the explanations behind each file.
