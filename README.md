# SmartBrief

[![Test](https://github.com/anhhuy-ton/smart-brief/actions/workflows/test.yml/badge.svg)](https://github.com/anhhuy-ton/smart-brief/actions/workflows/test.yml)

SmartBrief is an iPhone app for students: press one button, put the phone away, and read the lecture afterwards. Audio is recorded and turned into text on the device. A one-minute summary is the first thing you see after a lecture. The [roadmap](ROADMAP.md) has the plan.

**Working now:** recording with live text, Lock Screen and Dynamic Island controls, recovery after a crash, audio and video import, transcripts and summaries in English and Vietnamese, and storage management. Summaries need Apple Intelligence.

**Also:** every transcript has an audio player. Tap a line to hear it; a key point opens the transcript, ready to play from there.

## High-level design

Arrows mean "uses". Each layer may use any layer below it, and `Shared`.

```mermaid
flowchart TB
    subgraph APP["App: navigation and wiring"]
        direction LR
        Coordinators["AppCoordinator<br/>SettingsCoordinator"] ~~~ Dependencies["AppDependencies"]
    end

    subgraph FEATURES["Features: SwiftUI screens"]
        direction LR
        Library ~~~ Recording ~~~ Import ~~~ Summary ~~~ Quiz ~~~ Transcript ~~~ Settings
    end

    subgraph SERVICES["Services: app logic, no UI"]
        direction LR
        Recorder["<b>Recording</b><br/>RecordingController<br/>RecordingStore<br/>LiveTranscript"] ~~~ Importer["<b>Import</b><br/>ImportJob<br/>ImportService"] ~~~ Audio["<b>Audio</b><br/>AudioExtractor"] ~~~ Storage["<b>Storage</b><br/>StorageService"] ~~~ Playback["<b>Playback</b><br/>AudioPlayer"] ~~~ Generation["<b>Generation</b><br/>SummaryService<br/>SummarizationService<br/>QuizService<br/>QuizGenerator<br/>KeyPointLocator"]
    end

    subgraph MODELS["Models: saved data and generated content"]
        direction LR
        Brief[("Brief<br/>BriefSegment")] ~~~ Output["LectureSummary<br/>KeyPoint<br/>Quiz"]
    end

    subgraph AI["AI: engines behind protocols"]
        direction LR
        Whisper["WhisperKitTranscriber"] -- implements --> Speech["SpeechTranscribing"]
        Apple["FoundationModelsProvider"] -- implements --> LLM["LanguageModelProviding"]
    end

    subgraph EXT["RecordingWidget: app extension"]
        Widget["RecordingLiveActivity<br/>Lock Screen, Dynamic Island"]
    end

    Shared["<b>Shared</b><br/>activity data, stop button, colors"]

    APP --> FEATURES --> SERVICES --> MODELS --> AI
    SERVICES --> Shared
    EXT --> Shared
```

| Layer | What it does | Rule |
|---|---|---|
| `App` | Creates services, owns navigation, starts and stops work | The only place that picks a real AI engine |
| `Features` | Shows state and reports what the user did | Screens never open other screens themselves |
| `Services` | Records, imports, transcribes, measures storage | No SwiftUI, no Atlas Design |
| `Models` | Saved data and generated content | Knows nothing about services |
| `AI` | Speech-to-text and text generation | Knows nothing about SmartBrief's models |
| `Shared` | Code built into both the app and the widget | Small, with no app logic |

Dependencies point down: `App` → `Features` → `Services` → `Models` → `AI`. The folders are not separate packages, so the compiler does not check this.

### From lecture to summary

```mermaid
sequenceDiagram
    actor Student
    participant C as AppCoordinator
    participant R as RecordingController
    participant I as ImportJob
    participant S as SpeechTranscribing
    participant G as SummaryService
    participant D as SwiftData

    Student->>C: Record a lecture
    C->>R: start
    loop While recording
        R->>R: Write short audio files to disk
    end
    Student->>C: Stop, in the app or on the Lock Screen
    C->>R: finish
    R->>D: Save the Brief and its audio
    Note over C,I: Stopped while locked? This waits until the app is open.
    C->>I: Transcribe the Brief
    I->>S: Audio file
    S-->>I: Text with times
    I->>D: Save the transcript
    I->>G: Summarize the Brief
    G->>D: Save the summary, or why there is none
    C-->>Student: Show the summary
```

- **Nothing is lost in a crash.** Audio is saved in short files during the recording, and the Library offers to recover what was written.
- **Live text is only a preview.** The final transcript always comes from the saved audio.
- **A failed summary never costs the transcript.** The reason is saved, and the summary alone can be tried again.
- **The model never writes times.** Each key point is matched to the transcript by its words, and gets no time without a clear match.
- **Engines can be swapped.** Services only see the two protocols, so another engine needs a new adapter and one change in `AppDependencies`.

## Built with

SwiftUI, SwiftData, Combine, ActivityKit, [WhisperKit](https://github.com/argmaxinc/argmax-oss-swift), Apple Foundation Models and [Atlas Design](https://github.com/anhhuy-ton/atlas-design).

## Run it

Open `SmartBrief.xcodeproj` in Xcode 26 and run the `SmartBrief` scheme. The first transcript downloads the speech model, about 1.5 GB.
