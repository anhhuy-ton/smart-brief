# Phase 0 Guide — Foundations and Spikes

The per-file reference code was removed once the real code replaced it; it is in git history up to commit `5913931`.

This guide is a record of Phase 0. MoonUI is now [Atlas Design](https://github.com/anhhuy-ton/atlas-design), with the module `AtlasDesign` and the prefix `AD`.

This guide walks through Phase 0 of [ROADMAP.md](../ROADMAP.md): project setup, adding MoonUI and WhisperKit, the AI protocols, the adapters (WhisperKit for speech, Apple Foundation Models for text), and the spikes that answer the risky questions. UI is left out on purpose.

All the code below was typechecked against the iOS 26.5 SDK (Xcode 26.6, Swift 6.3) and WhisperKit 1.1.1, with this project's settings: Swift 6, default actor isolation `MainActor`, approachable concurrency. It has not run on a device yet; that is what the spikes are for.

Budget: about 30 hours over 3 weeks.

| Week | Work |
|---|---|
| 1 | Steps 1–3: project settings, MoonUI and WhisperKit, folders |
| 2 | Steps 4–7: protocols, adapters, chunking, summarization |
| 3 | Steps 8–9: run the spikes on a device and write down the results |

---

## Step 1 — Fix the project settings

Select the **SmartBrief** project in Xcode, then each target.

1. **Swift Language Version → Swift 6** on all three targets (they are on Swift 5 now). MoonUI is Swift 6 with strict concurrency, so match it.
2. **iOS Deployment Target → 26.0** on the test targets too (they are on 26.5; the app is on 26.0).
3. Keep **Default Actor Isolation = MainActor** and **Approachable Concurrency = Yes** on the app target. They are good defaults for UI code. The AI code opts out with `nonisolated` (see "Concurrency rules" below).

### Your new folders are not all in the target

You created `AI/`, `App/`, `Coordinators/`, `Features/`, `Models/`, `Services/` and `Resources/` next to `SmartBrief/`. The project file shows that **`AI/` and `App/` are not in the SmartBrief target**, so code in them will not compile into the app.

Fix: select the `AI` folder in the Project navigator → File inspector (right panel) → **Target Membership** → tick **SmartBrief**. Do the same for `App`. Check the others while you are there.

Then move `SmartBriefApp.swift` and `ContentView.swift` from `SmartBrief/` into `App/`.

## Step 2 — Add MoonUI and WhisperKit

### MoonUI

MoonUI is a private repo, so Xcode needs your GitHub account first.

1. **Xcode → Settings → Accounts → + → GitHub.** Sign in with a personal access token that has the `repo` scope.
2. **File → Add Package Dependencies…**
3. Paste `https://github.com/anhhuy-ton/MoonUI`.
4. **Dependency Rule:** *Up to Next Major Version*, from `1.0.0`.
5. **Add to Target:** SmartBrief (not the test targets).
6. Build (⌘B). MoonUI needs Swift tools 6.3; your Xcode 26.6 ships Swift 6.3.3, so it resolves.

Check that it works by applying the theme at the root. This is the only UI line in Phase 0:

```swift
import MoonUI
import SwiftUI

@main
struct SmartBriefApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .moonTheme(.standard)
        }
    }
}
```

`MoonTheme.standard` uses `Color.accentColor`, so set your brand color in `Resources/Assets.xcassets/AccentColor` and every MoonUI component and native control picks it up.

### WhisperKit

WhisperKit's repo was renamed: it now lives in **argmax-oss-swift**, which ships WhisperKit, TTSKit and SpeakerKit as separate products.

1. **File → Add Package Dependencies…**
2. Paste `https://github.com/argmaxinc/argmax-oss-swift`.
3. **Dependency Rule:** *Up to Next Major Version*, from `1.1.1`.
4. **Choose products:** tick only **WhisperKit** for the SmartBrief target. Don't pick `ArgmaxOSS`; it also pulls in text-to-speech and speaker detection, which you don't need.
5. Build (⌘B).

WhisperKit doesn't ship the Whisper models in the app. It downloads them from Hugging Face (`argmaxinc/whisperkit-coreml`) the first time, so the app stays small and the user chooses when to download.

**Later, not now:** MoonUI's `CLAUDE.md` plans a `Coordinator/` folder, but `1.0.0` doesn't have it. Building the Coordinator in MoonUI (then tagging `1.1.0`) is the navigation/UI part we will do together when you ask.

## Step 3 — Folder layout for Phase 0

```
AI/
├── UnavailableReason.swift
├── ProviderAvailability.swift
├── AIError.swift
├── Speech/
│   ├── SpeechEngine.swift
│   ├── TranscriptSegment.swift
│   ├── SpeechTranscribing.swift
│   └── WhisperKit/WhisperKitTranscriber.swift
├── LLM/
│   ├── ModelCapabilities.swift
│   ├── GenerationRequest.swift
│   ├── StructuredOutput.swift
│   ├── LanguageModelProviding.swift
│   └── Apple/
│       ├── FoundationModelsSchemaProviding.swift
│       ├── FoundationModelsProvider.swift
│       ├── ChunkSummary+FoundationModels.swift
│       ├── BriefSummary+FoundationModels.swift
│       ├── Quiz+FoundationModels.swift
│       └── Generated/   GeneratedChunkSummary, GeneratedBriefSummary, GeneratedQuiz, GeneratedQuizQuestion
└── Fakes/               FakeSpeechTranscriber, FakeLanguageModelProvider
Models/                  ChunkSummary, BriefSummary, Quiz, QuizQuestion
Services/
├── Chunking/            TranscriptChunk, TokenEstimating, CharacterTokenEstimator, ChunkBudget, TranscriptChunker
└── Generation/          Prompts, SummarizationService
App/                     SmartBriefApp, ContentView, AppDependencies
SmartBriefTests/         Phase0SpikeTests
```

**The one import rule:** only files under `AI/Speech/WhisperKit/` may `import WhisperKit`, and only files under `AI/LLM/Apple/` may `import FoundationModels`. Everything else uses the protocols. If you ever need one of those imports elsewhere, the protocol is missing something.

### Concurrency rules (because the target defaults to MainActor)

With **Default Actor Isolation = MainActor**, every type you write is `@MainActor` unless you say otherwise. AI code must not be tied to the main thread, so:

- Mark AI types, models and services `nonisolated` (`nonisolated struct`, `nonisolated protocol`, `nonisolated extension`). Without it, a `Codable` model's conformance becomes main-actor-only and the providers can't decode it.
- With approachable concurrency, a `nonisolated async` function runs on the **caller's** actor. If a view model calls it from the main actor, it runs on the main actor. Mark heavy work `@concurrent` to force it onto the background pool (see `SummarizationService.summarize`).
- `FoundationModelsProvider` is a `Sendable` struct with no mutable state. `WhisperKitTranscriber` is an `actor`, because the loaded `WhisperKit` pipeline is a mutable, non-`Sendable` class that must be kept in one place.

---

## Step 4 — Shared AI types

These are engine-neutral. WhisperKit or a cloud model must be able to fill them in too.

`AI/UnavailableReason.swift`

```swift
import Foundation

nonisolated enum UnavailableReason: Sendable, Equatable {
    case unsupportedDevice
    case unsupportedLocale
    case disabledByUser
    case modelNotReady
}
```

`AI/ProviderAvailability.swift`

```swift
import Foundation

nonisolated enum ProviderAvailability: Sendable, Equatable {
    case available
    case needsDownload
    case unavailable(UnavailableReason)
}
```

`AI/AIError.swift`

```swift
import Foundation

nonisolated enum AIError: Error, Sendable, Equatable {
    case unavailable(UnavailableReason)
    case unsupportedLocale
    case contextWindowExceeded
    case contentBlocked
    case invalidOutput
    case unsupportedOutputType
    case engineFailure(String)
}
```

## Step 5 — Speech: protocol and WhisperKit adapter

`AI/Speech/SpeechEngine.swift`

```swift
import Foundation

nonisolated enum SpeechEngine: String, Sendable, Codable {
    case apple
    case whisperKit
}
```

`AI/Speech/TranscriptSegment.swift`

```swift
import Foundation

nonisolated struct TranscriptSegment: Sendable, Codable, Hashable {
    let text: String
    let start: TimeInterval
    let end: TimeInterval
}
```

`AI/Speech/SpeechTranscribing.swift`

```swift
import Foundation

nonisolated protocol SpeechTranscribing: Sendable {
    var engine: SpeechEngine { get }
    func availability(for locale: Locale) async -> ProviderAvailability
    func prepareAsset(for locale: Locale) -> AsyncThrowingStream<Double, Error>
    func transcribe(fileAt url: URL, locale: Locale) -> AsyncThrowingStream<TranscriptSegment, Error>
}
```

The protocol is the same one an Apple `SpeechAnalyzer` adapter would use, so you can add one later as a second engine without touching any feature code.

### The WhisperKit adapter

`AI/Speech/WhisperKit/WhisperKitTranscriber.swift`

```swift
import Foundation
@preconcurrency import WhisperKit

actor WhisperKitTranscriber: SpeechTranscribing {
    nonisolated let engine = SpeechEngine.whisperKit

    private let modelName: String
    private let modelsDirectory: URL
    private let defaults: UserDefaults
    private var pipeline: WhisperKit?

    init(
        modelName: String,
        modelsDirectory: URL = .applicationSupportDirectory.appending(path: "WhisperModels", directoryHint: .isDirectory),
        defaults: UserDefaults = .standard
    ) {
        self.modelName = modelName
        self.modelsDirectory = modelsDirectory
        self.defaults = defaults
    }

    static var recommendedModelName: String {
        WhisperKit.recommendedModels().default
    }

    func availability(for locale: Locale) async -> ProviderAvailability {
        guard languageCode(for: locale) != nil else { return .unavailable(.unsupportedLocale) }
        return downloadedModelFolder() == nil ? .needsDownload : .available
    }

    nonisolated func prepareAsset(for locale: Locale) -> AsyncThrowingStream<Double, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.downloadAndLoad { continuation.yield($0) }
                    continuation.yield(1)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    nonisolated func transcribe(fileAt url: URL, locale: Locale) -> AsyncThrowingStream<TranscriptSegment, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    for segment in try await self.transcribeFile(at: url, locale: locale) {
                        continuation.yield(segment)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func transcribeFile(at url: URL, locale: Locale) async throws -> [TranscriptSegment] {
        guard let language = languageCode(for: locale) else { throw AIError.unsupportedLocale }
        guard let folder = downloadedModelFolder() else { throw AIError.unavailable(.modelNotReady) }
        let pipeline = try await loadedPipeline(from: folder)
        let decodeOptions = DecodingOptions(
            task: .transcribe,
            language: language,
            detectLanguage: false,
            skipSpecialTokens: true,
            chunkingStrategy: .vad
        )
        let results = try await pipeline.transcribe(
            audioPath: url.path,
            audioInputOptions: AudioInputOptions(audioLoadingMode: .incremental),
            decodeOptions: decodeOptions
        )
        return results
            .flatMap(\.segments)
            .map(TranscriptSegment.init)
            .filter { !$0.text.isEmpty }
            .sorted { $0.start < $1.start }
    }

    private func downloadAndLoad(reportProgress: @escaping @Sendable (Double) -> Void) async throws {
        let folder: URL
        if let downloaded = downloadedModelFolder() {
            folder = downloaded
        } else {
            folder = try await WhisperKit.download(variant: modelName, downloadBase: modelsDirectory) { progress in
                reportProgress(progress.fractionCompleted * 0.9)
            }
            defaults.set(folder, forKey: storageKey)
        }
        _ = try await loadedPipeline(from: folder)
    }

    private func loadedPipeline(from folder: URL) async throws -> WhisperKit {
        if let pipeline { return pipeline }
        let config = WhisperKitConfig(
            model: modelName,
            modelFolder: folder.path,
            verbose: false,
            prewarm: true,
            load: true,
            download: false
        )
        let loaded = try await WhisperKit(config)
        pipeline = loaded
        return loaded
    }

    private func downloadedModelFolder() -> URL? {
        guard let folder = defaults.url(forKey: storageKey),
              FileManager.default.fileExists(atPath: folder.path) else { return nil }
        return folder
    }

    private func languageCode(for locale: Locale) -> String? {
        guard let code = locale.language.languageCode?.identifier,
              Constants.languageCodes.contains(code) else { return nil }
        let isEnglishOnlyModel = modelName.hasSuffix(".en")
        return isEnglishOnlyModel && code != "en" ? nil : code
    }

    private var storageKey: String {
        "whisperkit.modelFolder.\(modelName)"
    }
}

private nonisolated extension TranscriptSegment {
    init(_ segment: TranscriptionSegment) {
        self.init(
            text: segment.text.trimmingCharacters(in: .whitespacesAndNewlines),
            start: TimeInterval(segment.start),
            end: TimeInterval(segment.end)
        )
    }
}
```

How it works:

- **Download and load (`prepareAsset`).** `WhisperKit.download(variant:downloadBase:progressCallback:)` fetches the model into Application Support, and the folder is saved in `UserDefaults` so the next launch skips the download. Then `WhisperKit(WhisperKitConfig(...))` loads it with `prewarm: true`. Download progress is reported as 0–90%; the last 10% is loading.
- **The first load is slow.** Core ML compiles the model for the phone's Neural Engine the first time, which can take a few minutes for large models. Later loads are much faster. The spike measures both.
- **Transcribing a file.** `.incremental` audio loading reads the file from disk in pieces instead of loading a 60-minute file into memory, and `chunkingStrategy: .vad` splits the audio at silences. `skipSpecialTokens: true` removes Whisper's `<|...|>` markers from the text.
- **Language.** Whisper takes a 2-letter code (`en`, `vi`). It is set explicitly, so Whisper doesn't waste time guessing it. English-only models (names ending in `.en`) report Vietnamese as unsupported.
- **Segments arrive at the end.** The adapter yields all segments when the file is done. That's fine for the spike. In Phase 1 you can use WhisperKit's `segmentDiscoveryCallback` to show text while it works.
- **Audio formats.** WhisperKit reads `m4a`, `mp3`, `wav` and `flac`. For video (`mp4`, `mov`), pull the audio track out first with `AVAssetReader` in Phase 1. For the spikes, export your test lectures as `m4a`.
- **Live microphone transcription** is Phase 1. WhisperKit has an `AudioStreamTranscriber` for it, and the protocol will gain `transcribeLive(...)` taking raw 16 kHz audio samples.
- **`@preconcurrency import WhisperKit`.** WhisperKit is built in Swift 5 mode, and its `WhisperKit` class is not `Sendable`. `@preconcurrency` stops Swift 6 from flagging that, and the `actor` makes it safe in practice: only the actor touches the pipeline.

### Which Whisper model

`WhisperKit.recommendedModels().default` picks a model for the device it runs on; on recent iPhones that is usually `large-v3-v20240930_626MB` (about 626 MB, best accuracy across languages). Smaller choices are `small` and `base` (multilingual) and `tiny` for quick debugging. Vietnamese needs a multilingual model, never `.en`. The spike compares them on your Vietnamese recording so you can trade size and speed against accuracy.

## Step 6 — LLM: protocol, models and Apple adapter

### The protocol

`AI/LLM/ModelCapabilities.swift`

```swift
import Foundation

nonisolated struct ModelCapabilities: Sendable {
    let contextWindowTokens: Int
    let isOnDevice: Bool
}
```

`AI/LLM/GenerationRequest.swift`

```swift
import Foundation

nonisolated struct GenerationRequest: Sendable {
    var instructions: String
    var prompt: String
    var temperature: Double?
    var maximumResponseTokens: Int?

    init(instructions: String, prompt: String, temperature: Double? = nil, maximumResponseTokens: Int? = nil) {
        self.instructions = instructions
        self.prompt = prompt
        self.temperature = temperature
        self.maximumResponseTokens = maximumResponseTokens
    }
}
```

`AI/LLM/StructuredOutput.swift`

```swift
import Foundation

nonisolated protocol StructuredOutput: Codable, Sendable {}
```

`AI/LLM/LanguageModelProviding.swift`

```swift
import Foundation

nonisolated protocol LanguageModelProviding: Sendable {
    var capabilities: ModelCapabilities { get }
    func availability(for locale: Locale) async -> ProviderAvailability
    func streamText(_ request: GenerationRequest) -> AsyncThrowingStream<String, Error>
    func generate<Output: StructuredOutput>(_ request: GenerationRequest, as type: Output.Type) async throws -> Output
}
```

Two kinds of output:

- `streamText` yields the **whole text so far** each time (not just the new piece), because that is what Foundation Models gives and it is easy to show in a view.
- `generate(_:as:)` returns one typed value at the end. Streaming partly-filled typed values is left for Phase 2, if you want it.

### App models (plain `Codable`)

`Models/ChunkSummary.swift`

```swift
import Foundation

nonisolated struct ChunkSummary: StructuredOutput, Hashable {
    let keyPoints: [String]
    let keyTerms: [String]
}
```

`Models/BriefSummary.swift`

```swift
import Foundation

nonisolated struct BriefSummary: StructuredOutput, Hashable {
    let title: String
    let oneLineSummary: String
    let keyPoints: [String]
}
```

`Models/Quiz.swift`

```swift
import Foundation

nonisolated struct Quiz: StructuredOutput, Hashable {
    let questions: [QuizQuestion]
}
```

`Models/QuizQuestion.swift`

```swift
import Foundation

nonisolated struct QuizQuestion: Codable, Sendable, Hashable {
    let prompt: String
    let options: [String]
    let correctOptionIndex: Int
    let explanation: String
}
```

### How typed output works without `@Generable` in the app models

`@Generable` only exists in Foundation Models, and a cloud model would need a JSON Schema instead. So:

1. App models stay plain `Codable` (above).
2. The Apple adapter has a `@Generable` **twin** for each model, with the **same property names**.
3. Each app model says which twin to use through `FoundationModelsSchemaProviding`, declared in the Apple folder.
4. `FoundationModelsProvider` generates with the twin's schema, gets back `GeneratedContent`, and decodes its `jsonString` into the app model with `JSONDecoder`.

A future cloud adapter would add its own `JSONSchemaProviding` protocol in `AI/LLM/Cloud/` the same way. App models never change.

**Keep the twin's property names identical to the app model's.** If they drift, decoding fails with `AIError.invalidOutput`. A unit test that decodes each twin's sample JSON into its app model catches this early.

`AI/LLM/Apple/Generated/GeneratedChunkSummary.swift`

```swift
import FoundationModels

@Generable
nonisolated struct GeneratedChunkSummary {
    @Guide(description: "The most important ideas in this part, each as one short sentence", .count(3...6))
    var keyPoints: [String]

    @Guide(description: "Terms, names or concepts a learner should remember", .maximumCount(5))
    var keyTerms: [String]
}
```

`AI/LLM/Apple/Generated/GeneratedBriefSummary.swift`

```swift
import FoundationModels

@Generable
nonisolated struct GeneratedBriefSummary {
    @Guide(description: "A short, specific title, at most 8 words")
    var title: String

    @Guide(description: "One sentence that says what the whole content is about")
    var oneLineSummary: String

    @Guide(description: "The most important ideas of the whole content, in order", .count(5...8))
    var keyPoints: [String]
}
```

`AI/LLM/Apple/Generated/GeneratedQuiz.swift`

```swift
import FoundationModels

@Generable
nonisolated struct GeneratedQuiz {
    @Guide(description: "Questions that test understanding, not trivia", .count(5))
    var questions: [GeneratedQuizQuestion]
}
```

`AI/LLM/Apple/Generated/GeneratedQuizQuestion.swift`

```swift
import FoundationModels

@Generable
nonisolated struct GeneratedQuizQuestion {
    var prompt: String

    @Guide(description: "Four answer options, exactly one correct", .count(4))
    var options: [String]

    @Guide(description: "Index of the correct option", .range(0...3))
    var correctOptionIndex: Int

    @Guide(description: "Why the correct option is right, in one or two sentences")
    var explanation: String
}
```

`AI/LLM/Apple/ChunkSummary+FoundationModels.swift`

```swift
import FoundationModels

nonisolated extension ChunkSummary: FoundationModelsSchemaProviding {
    static var foundationModelsSchema: GenerationSchema { GeneratedChunkSummary.generationSchema }
}
```

`AI/LLM/Apple/BriefSummary+FoundationModels.swift`

```swift
import FoundationModels

nonisolated extension BriefSummary: FoundationModelsSchemaProviding {
    static var foundationModelsSchema: GenerationSchema { GeneratedBriefSummary.generationSchema }
}
```

`AI/LLM/Apple/Quiz+FoundationModels.swift`

```swift
import FoundationModels

nonisolated extension Quiz: FoundationModelsSchemaProviding {
    static var foundationModelsSchema: GenerationSchema { GeneratedQuiz.generationSchema }
}
```

### The Apple adapter

`AI/LLM/Apple/FoundationModelsSchemaProviding.swift`

```swift
import FoundationModels

nonisolated protocol FoundationModelsSchemaProviding {
    static var foundationModelsSchema: GenerationSchema { get }
}
```

`AI/LLM/Apple/FoundationModelsProvider.swift`

```swift
import Foundation
import FoundationModels

nonisolated struct FoundationModelsProvider: LanguageModelProviding {
    private let model: SystemLanguageModel

    init(model: SystemLanguageModel = .default) {
        self.model = model
    }

    var capabilities: ModelCapabilities {
        ModelCapabilities(contextWindowTokens: model.contextSize, isOnDevice: true)
    }

    func availability(for locale: Locale) async -> ProviderAvailability {
        switch model.availability {
        case .available:
            return model.supportsLocale(locale) ? .available : .unavailable(.unsupportedLocale)
        case .unavailable(.appleIntelligenceNotEnabled):
            return .unavailable(.disabledByUser)
        case .unavailable(.modelNotReady):
            return .unavailable(.modelNotReady)
        case .unavailable:
            return .unavailable(.unsupportedDevice)
        }
    }

    func streamText(_ request: GenerationRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                let session = LanguageModelSession(model: model, instructions: request.instructions)
                do {
                    for try await snapshot in session.streamResponse(to: request.prompt, options: options(for: request)) {
                        continuation.yield(snapshot.content)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: Self.mapError(error))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func generate<Output: StructuredOutput>(_ request: GenerationRequest, as type: Output.Type) async throws -> Output {
        guard let schemaType = Output.self as? any FoundationModelsSchemaProviding.Type else {
            throw AIError.unsupportedOutputType
        }
        let session = LanguageModelSession(model: model, instructions: request.instructions)
        let response: LanguageModelSession.Response<GeneratedContent>
        do {
            response = try await session.respond(
                to: request.prompt,
                schema: schemaType.foundationModelsSchema,
                options: options(for: request)
            )
        } catch {
            throw Self.mapError(error)
        }
        do {
            return try JSONDecoder().decode(Output.self, from: Data(response.content.jsonString.utf8))
        } catch {
            throw AIError.invalidOutput
        }
    }

    private func options(for request: GenerationRequest) -> GenerationOptions {
        GenerationOptions(temperature: request.temperature, maximumResponseTokens: request.maximumResponseTokens)
    }

    private static func mapError(_ error: Error) -> Error {
        guard let generationError = error as? LanguageModelSession.GenerationError else { return error }
        switch generationError {
        case .exceededContextWindowSize:
            return AIError.contextWindowExceeded
        case .guardrailViolation, .refusal:
            return AIError.contentBlocked
        case .unsupportedLanguageOrLocale:
            return AIError.unsupportedLocale
        case .decodingFailure:
            return AIError.invalidOutput
        case .assetsUnavailable:
            return AIError.unavailable(.modelNotReady)
        default:
            return AIError.engineFailure(generationError.localizedDescription)
        }
    }
}
```

Notes:

- `model.contextSize` gives the real context window (about 4K tokens today), so nothing is hard-coded.
- Each call creates a **new `LanguageModelSession`**. Sessions remember the conversation, and every chunk in map-reduce must start fresh or the context fills up.
- One session can't run two requests at once (`concurrentRequests` error). The summarizer runs chunks one after another on purpose.
- `mapError` turns every Foundation Models error into one `AIError`, so features handle errors once, whichever engine is underneath.

## Step 7 — Chunking and summarization

### Chunking

The chunker groups transcript segments until it reaches the token budget, and keeps each chunk's start and end times so a summary section can link back to the audio. A segment that is too big on its own is split into sentences with `NLTokenizer` (works for English and Vietnamese).

`CharacterTokenEstimator` guesses tokens from character count. Its default of 3 characters per token is a placeholder: the spike measures the real number for English and Vietnamese with `SystemLanguageModel.tokenCount(for:)` (iOS 26.4+). Vietnamese usually needs more tokens per character because of the diacritics, so expect a lower number for it.

`Services/Chunking/TranscriptChunk.swift`

```swift
import Foundation

nonisolated struct TranscriptChunk: Sendable, Hashable {
    let index: Int
    let text: String
    let start: TimeInterval
    let end: TimeInterval
}
```

`Services/Chunking/TokenEstimating.swift`

```swift
import Foundation

nonisolated protocol TokenEstimating: Sendable {
    func estimatedTokens(in text: String) -> Int
}
```

`Services/Chunking/CharacterTokenEstimator.swift`

```swift
import Foundation

nonisolated struct CharacterTokenEstimator: TokenEstimating {
    let charactersPerToken: Double

    init(charactersPerToken: Double = 3) {
        self.charactersPerToken = charactersPerToken
    }

    func estimatedTokens(in text: String) -> Int {
        Int((Double(text.count) / charactersPerToken).rounded(.up))
    }
}
```

`Services/Chunking/ChunkBudget.swift`

```swift
import Foundation

nonisolated enum ChunkBudget {
    static func tokens(for capabilities: ModelCapabilities, instructionTokens: Int = 300, responseTokens: Int = 800, safetyMargin: Int = 300) -> Int {
        capabilities.contextWindowTokens - instructionTokens - responseTokens - safetyMargin
    }
}
```

`Services/Chunking/TranscriptChunker.swift`

```swift
import Foundation
import NaturalLanguage

nonisolated struct TranscriptChunker: Sendable {
    let tokenBudget: Int
    let estimator: any TokenEstimating

    func chunks(from segments: [TranscriptSegment]) -> [TranscriptChunk] {
        var chunks: [TranscriptChunk] = []
        var pending: [TranscriptSegment] = []
        var pendingTokens = 0

        for segment in segments.flatMap(splitIfTooLarge) {
            let tokens = estimator.estimatedTokens(in: segment.text)
            if pendingTokens + tokens > tokenBudget, !pending.isEmpty {
                chunks.append(makeChunk(from: pending, index: chunks.count))
                pending.removeAll()
                pendingTokens = 0
            }
            pending.append(segment)
            pendingTokens += tokens
        }
        if !pending.isEmpty {
            chunks.append(makeChunk(from: pending, index: chunks.count))
        }
        return chunks
    }

    private func splitIfTooLarge(_ segment: TranscriptSegment) -> [TranscriptSegment] {
        guard estimator.estimatedTokens(in: segment.text) > tokenBudget else { return [segment] }
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = segment.text
        let sentences = tokenizer
            .tokens(for: segment.text.startIndex..<segment.text.endIndex)
            .map { String(segment.text[$0]) }
        let step = (segment.end - segment.start) / Double(max(sentences.count, 1))
        return sentences.enumerated().map { offset, sentence in
            TranscriptSegment(
                text: sentence,
                start: segment.start + step * Double(offset),
                end: segment.start + step * Double(offset + 1)
            )
        }
    }

    private func makeChunk(from segments: [TranscriptSegment], index: Int) -> TranscriptChunk {
        TranscriptChunk(
            index: index,
            text: segments.map(\.text).joined(separator: " "),
            start: segments.first?.start ?? 0,
            end: segments.last?.end ?? 0
        )
    }
}
```

The budget is the context window minus room for the instructions, the response, and a safety margin. With a 4,096-token window that leaves about 2,700 tokens of transcript per chunk.

### Summarization (map-reduce)

1. **Map:** summarize each chunk into `ChunkSummary` (key points and terms).
2. **Reduce:** combine all chunk summaries into one `BriefSummary`.

For very long content (2 hours or more) the reduce input may itself be too long. If the spike hits `contextWindowExceeded` there, reduce in groups (for example, every 5 chunk summaries into one), then reduce those.

`Services/Generation/Prompts.swift`

```swift
import Foundation

nonisolated enum Prompts {
    static func chunkSummary(_ chunk: TranscriptChunk, locale: Locale) -> GenerationRequest {
        GenerationRequest(
            instructions: """
            You help a student review a lecture. You read one part of a transcript and pull out what matters.
            Use only information from the transcript. \(languageRule(for: locale))
            """,
            prompt: "Transcript part \(chunk.index + 1):\n\(chunk.text)",
            temperature: 0.3
        )
    }

    static func finalSummary(_ parts: [ChunkSummary], locale: Locale) -> GenerationRequest {
        let notes = parts.enumerated().map { offset, part in
            "Part \(offset + 1):\n" + part.keyPoints.map { "- \($0)" }.joined(separator: "\n")
        }
        return GenerationRequest(
            instructions: """
            You combine notes from consecutive parts of one lecture into a single summary for a student.
            Merge repeated ideas. Keep the original order. \(languageRule(for: locale))
            """,
            prompt: notes.joined(separator: "\n\n"),
            temperature: 0.3
        )
    }

    private static func languageRule(for locale: Locale) -> String {
        locale.language.languageCode == .vietnamese ? "Write in Vietnamese." : "Write in English."
    }
}
```

`Services/Generation/SummarizationService.swift`

```swift
import Foundation

nonisolated struct SummarizationService: Sendable {
    let provider: any LanguageModelProviding
    let estimator: any TokenEstimating

    @concurrent
    func summarize(_ segments: [TranscriptSegment], locale: Locale) async throws -> BriefSummary {
        let chunker = TranscriptChunker(
            tokenBudget: ChunkBudget.tokens(for: provider.capabilities),
            estimator: estimator
        )
        var parts: [ChunkSummary] = []
        for chunk in chunker.chunks(from: segments) {
            try Task.checkCancellation()
            parts.append(try await provider.generate(Prompts.chunkSummary(chunk, locale: locale), as: ChunkSummary.self))
        }
        return try await provider.generate(Prompts.finalSummary(parts, locale: locale), as: BriefSummary.self)
    }
}
```

The prompts live in one place so you can tune them, and so a cloud model can get its own versions later.

## Step 8 — Fakes and dependencies

Fakes let unit tests and SwiftUI previews run without a device, a model download or Apple Intelligence.

`AI/Fakes/FakeSpeechTranscriber.swift`

```swift
import Foundation

nonisolated struct FakeSpeechTranscriber: SpeechTranscribing {
    let engine = SpeechEngine.whisperKit
    var segments: [TranscriptSegment] = [
        TranscriptSegment(text: "Welcome to the lecture on photosynthesis.", start: 0, end: 3),
        TranscriptSegment(text: "Plants turn light into chemical energy.", start: 3, end: 7),
    ]

    func availability(for locale: Locale) async -> ProviderAvailability { .available }

    func prepareAsset(for locale: Locale) -> AsyncThrowingStream<Double, Error> {
        AsyncThrowingStream { continuation in
            continuation.yield(1)
            continuation.finish()
        }
    }

    func transcribe(fileAt url: URL, locale: Locale) -> AsyncThrowingStream<TranscriptSegment, Error> {
        AsyncThrowingStream { [segments] continuation in
            segments.forEach { continuation.yield($0) }
            continuation.finish()
        }
    }
}
```

`AI/Fakes/FakeLanguageModelProvider.swift`

```swift
import Foundation

nonisolated struct FakeLanguageModelProvider: LanguageModelProviding {
    var capabilities = ModelCapabilities(contextWindowTokens: 4096, isOnDevice: true)
    var outputs: [String: any StructuredOutput] = [
        String(describing: ChunkSummary.self): ChunkSummary(keyPoints: ["Plants use light"], keyTerms: ["Photosynthesis"]),
        String(describing: BriefSummary.self): BriefSummary(title: "Photosynthesis", oneLineSummary: "How plants make energy.", keyPoints: ["Plants use light"]),
    ]

    func availability(for locale: Locale) async -> ProviderAvailability { .available }

    func streamText(_ request: GenerationRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            continuation.yield("Plants")
            continuation.yield("Plants use light.")
            continuation.finish()
        }
    }

    func generate<Output: StructuredOutput>(_ request: GenerationRequest, as type: Output.Type) async throws -> Output {
        guard let output = outputs[String(describing: Output.self)] as? Output else {
            throw AIError.unsupportedOutputType
        }
        return output
    }
}
```

One place picks the real or fake engines. Later, Settings can choose another speech engine (Apple's `SpeechAnalyzer`) or a cloud language model here, and nothing else changes.

`App/AppDependencies.swift`

```swift
import Foundation

nonisolated struct AppDependencies: Sendable {
    let speech: any SpeechTranscribing
    let languageModel: any LanguageModelProviding

    var summarization: SummarizationService {
        SummarizationService(provider: languageModel, estimator: CharacterTokenEstimator())
    }

    static let live = AppDependencies(
        speech: WhisperKitTranscriber(modelName: WhisperKitTranscriber.recommendedModelName),
        languageModel: FoundationModelsProvider()
    )

    static let preview = AppDependencies(
        speech: FakeSpeechTranscriber(),
        languageModel: FakeLanguageModelProvider()
    )
}
```

Coordinators will receive `AppDependencies` and pass the services each view model needs. View models will read the `AsyncThrowingStream`s inside a `Task` and assign to `@Published` properties; we will write that together with the UI.

## Step 9 — Run the spikes

### What you need

- A **physical iPhone 15 Pro or newer** with Apple Intelligence turned on. The simulator uses your Mac's hardware and is not a fair speed test.
- Wi-Fi and a few GB of free space: the spike downloads three Whisper models.
- Test audio in the test target (tick **SmartBriefTests** in Target Membership):
  - `lecture-en-60min.m4a`: about 60 minutes of English lecture.
  - `lecture-vi-10min.m4a`: about 10 minutes of Vietnamese speech.
  - Use recordings you have the rights to (your own, or Creative Commons lectures).

### The spike tests

These are measurements, not real tests: they print `[spike]` lines to read in the test log. Keep them out of CI; they need a device and take minutes.

`SmartBriefTests/Phase0SpikeTests.swift`

```swift
import Foundation
import FoundationModels
import Testing
@testable import SmartBrief

private final class BundleToken {}

@Suite(.serialized)
struct Phase0SpikeTests {
    private let english = Locale(identifier: "en-US")
    private let vietnamese = Locale(identifier: "vi-VN")
    private let clock = ContinuousClock()

    @Test func languageSupport() async {
        let speech = WhisperKitTranscriber(modelName: WhisperKitTranscriber.recommendedModelName)
        for locale in [english, vietnamese] {
            let speechAvailability = await speech.availability(for: locale)
            let modelAvailability = await FoundationModelsProvider().availability(for: locale)
            print("[spike] \(locale.identifier) speech=\(speechAvailability) model=\(modelAvailability)")
        }
        print("[spike] recommended Whisper model: \(WhisperKitTranscriber.recommendedModelName)")
    }

    @Test(arguments: ["base", "small", WhisperKitTranscriber.recommendedModelName])
    func whisperModelComparison(modelName: String) async throws {
        let segments = try await transcribe("lecture-vi-10min", locale: vietnamese, modelName: modelName)
        print("[spike] \(modelName) first lines:\n" + segments.prefix(5).map(\.text).joined(separator: "\n"))
    }

    @Test(arguments: ["lecture-en-60min", "lecture-vi-10min"])
    func transcribeAndSummarize(fileName: String) async throws {
        let locale = fileName.contains("-vi-") ? vietnamese : english
        let segments = try await transcribe(fileName, locale: locale, modelName: WhisperKitTranscriber.recommendedModelName)
        let transcript = segments.map(\.text).joined(separator: " ")

        if #available(iOS 26.4, *) {
            let sample = String(transcript.prefix(4000))
            let realTokens = try await SystemLanguageModel.default.tokenCount(for: Prompt(sample))
            print("[spike] \(locale.identifier) characters per token: \(Double(sample.count) / Double(realTokens))")
        }

        let service = SummarizationService(provider: FoundationModelsProvider(), estimator: CharacterTokenEstimator())
        let start = clock.now
        let summary = try await service.summarize(segments, locale: locale)
        print("[spike] summary in \(clock.now - start)")
        print("[spike] \(summary.title)\n\(summary.oneLineSummary)\n" + summary.keyPoints.map { "- \($0)" }.joined(separator: "\n"))
        #expect(!summary.keyPoints.isEmpty)
    }

    @Test func quizFromText() async throws {
        let request = GenerationRequest(
            instructions: "You write multiple-choice questions that test understanding of the text.",
            prompt: "Photosynthesis turns light, water and carbon dioxide into glucose and oxygen inside chloroplasts."
        )
        let quiz = try await FoundationModelsProvider().generate(request, as: Quiz.self)
        for question in quiz.questions {
            print("[spike] \(question.prompt) -> \(question.options[question.correctOptionIndex])")
            #expect(question.options.indices.contains(question.correctOptionIndex))
        }
    }

    private func transcribe(_ fileName: String, locale: Locale, modelName: String) async throws -> [TranscriptSegment] {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: fileName, withExtension: "m4a"))
        let speech = WhisperKitTranscriber(modelName: modelName)

        let prepareStart = clock.now
        for try await progress in speech.prepareAsset(for: locale) {
            print("[spike] \(modelName) download/load \(Int(progress * 100))%")
        }
        print("[spike] \(modelName) ready in \(clock.now - prepareStart)")

        let start = clock.now
        var segments: [TranscriptSegment] = []
        for try await segment in speech.transcribe(fileAt: url, locale: locale) {
            segments.append(segment)
        }
        let characters = segments.reduce(0) { $0 + $1.text.count }
        print("[spike] \(fileName) with \(modelName): \(segments.count) segments, \(characters) characters, in \(clock.now - start)")
        return segments
    }
}
```

Run them: choose your iPhone as the run destination, open the Test navigator (⌘6), and run `Phase0SpikeTests`. Read the output in the Report navigator (⌘9), filtering for `[spike]`.

### Faster prompt tuning with `#Playground`

For trying prompts, Xcode 26's `#Playground` macro is faster than re-running tests. Put this at the bottom of any Swift file in the app target and the canvas shows the result live:

```swift
import FoundationModels
import Playgrounds

#Playground {
    let session = LanguageModelSession(instructions: "You help a student review a lecture.")
    let response = try await session.respond(to: "Summarize: Photosynthesis turns light into chemical energy.")
}
```

Remove it before committing; it is a scratch tool, not app code.

### Write the results down

Create `Docs/spikes.md` and fill in:

| Question | English | Vietnamese |
|---|---|---|
| Whisper supports the language? | | |
| Foundation Models supports the locale? | | |
| Recommended Whisper model on this iPhone | | |
| Download size and time (recommended model) | | |
| First load (prewarm) time / later load time | | |
| Transcription time for the test file | | |
| Transcript accuracy: `base` / `small` / recommended (1–5) | — | |
| Characters per token (measured) | | |
| Number of chunks | | |
| Summary time (map + reduce) | | |
| Summary quality (1–5, with notes) | | |
| Quiz: correct answer keys out of 5 | | |
| Battery used for the 60-minute run | | |

## Phase 0 is done when

- [ ] Project is on Swift 6, all folders are in the SmartBrief target, and it builds.
- [ ] MoonUI `1.0.0` and WhisperKit `1.1.1` are added, and `.moonTheme(.standard)` is applied.
- [ ] Both protocols, the WhisperKit and Foundation Models adapters, the fakes, the chunker and the summarizer are in place.
- [ ] Unit tests cover the chunker (budget respected, timestamps kept, oversized segments split) and the twin-to-model decoding.
- [ ] Spikes have run on a device and `Docs/spikes.md` is filled in.
- [ ] The Whisper model is chosen, and the language scope is decided: English + Vietnamese, or English first.

Next, when you're ready: the Coordinator in MoonUI and the first screens.
