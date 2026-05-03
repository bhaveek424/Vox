# Vox

Vox is a macOS dictation app with a dock app, a menu bar control surface, a floating recording overlay, and a local transcription history dashboard.

The app is built for fast keyboard-driven dictation:

- hold `Right Option` to record,
- release to transcribe and post-process,
- paste the cleaned result into the currently focused app,
- review past runs in the dashboard,
- retry failed runs from the retained recording when needed.

## What Vox Does

Vox currently ships with:

- a standard dock app plus a menu bar extra,
- a centered bottom recording overlay that reacts to hover and live audio levels,
- local speech-to-text using a downloadable "fast model" runtime with on-device Speech fallback,
- post-processing with either:
  - deterministic cleanup, or
  - Apple Intelligence when available,
- automatic paste into the active app after dictation completes,
- a transcription dashboard with:
  - recent history,
  - timing metrics,
  - backend/fallback visibility,
  - retry / copy / play / Finder / delete actions,
- retained source recordings for 14 days, with automatic cleanup and manual deletion.

## Current Product Shape

The current app flow is:

1. Launch Vox.
2. Vox requests microphone and accessibility access.
3. Vox downloads the local fast transcription model if needed.
4. Hold `Right Option` to start recording.
5. Release `Right Option` to stop recording and run the pipeline.
6. Vox:
   - transcribes audio,
   - post-processes the transcript,
   - pastes the result into the focused app,
   - stores the session in local history.
7. Open the dashboard from the dock or menu bar to inspect history and metrics.

Press `Escape` to cancel an in-flight dictation.

## Architecture

The app is organized around a small set of runtime layers:

- App shell:
  - [VoxApp.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/VoxApp.swift)
  - [AppDelegate.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/App/AppDelegate.swift)
- App state / wiring:
  - [VoxAppModel.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/App/VoxAppModel.swift)
- Dictation pipeline:
  - [DictationCoordinator.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/Core/DictationCoordinator.swift)
  - [DictationTypes.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/Core/DictationTypes.swift)
- ASR services:
  - [AsrModelManager.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/Services/AsrModelManager.swift)
  - [ParakeetAsrEngine.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/Services/ParakeetAsrEngine.swift)
  - [FluidAudioParakeetRuntime.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/Services/FluidAudioParakeetRuntime.swift)
- Post-processing:
  - [CompositePostProcessor.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/Services/CompositePostProcessor.swift)
  - [DeterministicPostProcessor.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/Services/DeterministicPostProcessor.swift)
  - [AppleFoundationPostProcessor.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/Services/AppleFoundationPostProcessor.swift)
- Input / output:
  - [AccessibilityHotkeyMonitor.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/Services/AccessibilityHotkeyMonitor.swift)
  - [AudioRecorderService.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/Services/AudioRecorderService.swift)
  - [PasteboardTextInjector.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/Services/PasteboardTextInjector.swift)
- History / metrics:
  - [TranscriptionRecord.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/Core/TranscriptionRecord.swift)
  - [TranscriptionHistoryStore.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/Services/TranscriptionHistoryStore.swift)
  - [TranscriptionMetricsCalculator.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/Services/TranscriptionMetricsCalculator.swift)
- UI surfaces:
  - [MenuBarRootView.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/UI/MenuBarRootView.swift)
  - [DashboardRootView.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/UI/DashboardRootView.swift)
  - [DashboardOverviewView.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/UI/DashboardOverviewView.swift)
  - [TranscriptionsDashboardView.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/UI/TranscriptionsDashboardView.swift)
  - [TranscriptionListView.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/UI/TranscriptionListView.swift)
  - [TranscriptionDetailView.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/UI/TranscriptionDetailView.swift)
  - [RecordingOverlayView.swift](/Users/bhaveekjain/Desktop/Apple/Vox/Vox/UI/RecordingOverlayView.swift)

## Key Design Decisions

- Vox is a normal dock app, not a menu-bar-only accessory app.
- The dictation pipeline is coordinated centrally in `DictationCoordinator`.
- Persistence is JSON-backed and intentionally lightweight.
- History is derived from completed sessions rather than ad hoc UI state.
- Recordings are retained locally for 14 days to enable replay, retry, and debugging.
- Apple Intelligence is optional and can fall back to deterministic cleanup.
- A local Qwen backend is explicitly deferred for now.

Relevant implementation notes:

- [2026-03-06-dock-dashboard-transcription-history-implementation.md](/Users/bhaveekjain/Desktop/Apple/Vox/docs/solutions/2026-03-06-dock-dashboard-transcription-history-implementation.md)
- [2026-03-06-post-processing-backend-changes.md](/Users/bhaveekjain/Desktop/Apple/Vox/docs/solutions/2026-03-06-post-processing-backend-changes.md)
- [2026-03-07-dashboard-recording-history-followup.md](/Users/bhaveekjain/Desktop/Apple/Vox/docs/solutions/2026-03-07-dashboard-recording-history-followup.md)
- [2026-03-06-qwen-post-processing-decision.md](/Users/bhaveekjain/Desktop/Apple/Vox/docs/solutions/2026-03-06-qwen-post-processing-decision.md)

## Requirements

The Xcode project is currently configured with:

- Swift `5.0`
- marketing version `1.0`
- bundle identifier `fastsay.Vox`
- macOS deployment target `26.2`

Practical local requirements:

- macOS with Xcode installed
- a machine that can run the current project target
- microphone access
- accessibility access

For Apple Intelligence post-processing, the machine and OS must support Foundation Models. Vox will fall back when Apple Intelligence is unavailable, unsupported for the locale, times out, or returns unusable output.

## Local Setup

### Open in Xcode

```bash
open Vox.xcodeproj
```

### Build from the command line

```bash
xcodebuild -scheme Vox -project Vox.xcodeproj -sdk macosx build
```

If your default DerivedData path gets stuck or locked, use an isolated one:

```bash
xcodebuild -scheme Vox -project Vox.xcodeproj -sdk macosx -derivedDataPath /tmp/VoxDerivedData-codex build
```

### Run the app

Run the `Vox` scheme from Xcode. On first launch:

- grant microphone access,
- grant accessibility access,
- wait for the fast model download to complete,
- then hold `Right Option` to dictate.

## Permissions

Vox depends on two user-granted permissions:

- Microphone:
  required to capture dictation audio.
- Accessibility:
  required for the global hotkey monitor and for pasting into the active app.

Without these, Vox cannot deliver the intended end-to-end flow.

## Dictation Pipeline

The runtime pipeline is:

1. Global hotkey down starts recording.
2. Audio levels drive the floating overlay waveform.
3. Hotkey release stops recording.
4. Audio is transcribed using the local fast model runtime when available.
5. If that runtime is not available, Vox falls back to on-device Speech.
6. The raw transcript is post-processed.
7. The cleaned output is pasted into the active app.
8. The completed session is stored in local history with timings and metadata.

### Post-processing backends

Vox currently supports:

- `Deterministic`
  - rule-based cleanup,
  - always available,
  - lowest latency,
  - reliability fallback.
- `Apple Intelligence`
  - optional AI-assisted cleanup,
  - locale-aware,
  - adaptive timeout budget,
  - fallback to deterministic when unavailable or slow.

The current Apple path is tuned for the speaker's final intended wording rather than purely literal punctuation cleanup.

## Dashboard and History

The dashboard includes:

- overview metrics,
- recent sessions,
- full transcription history,
- transcript detail overlay,
- retry from saved recording,
- copy processed/raw text,
- play retained audio,
- reveal retained audio in Finder,
- delete retained audio while keeping the transcript record.

History is stored locally and recordings are cleaned up after 14 days during app lifecycle events.

## Storage

Vox stores local data under Application Support.

That includes:

- persisted transcription history,
- retained recordings,
- metrics derived from stored history.

The current model is local-first. There is no cloud sync in this repository.

## Testing

Run the main test target with:

```bash
xcodebuild -scheme Vox test -destination 'platform=macOS' -only-testing:VoxTests
```

Current test coverage includes:

- dictation coordinator behavior,
- post-processing routing and fallback,
- Apple locale resolution,
- app model wiring,
- history store behavior,
- metrics calculation.

Key test files:

- [DictationCoordinatorTests.swift](/Users/bhaveekjain/Desktop/Apple/Vox/VoxTests/DictationCoordinatorTests.swift)
- [CompositePostProcessorTests.swift](/Users/bhaveekjain/Desktop/Apple/Vox/VoxTests/CompositePostProcessorTests.swift)
- [ApplePostProcessingLocaleResolverTests.swift](/Users/bhaveekjain/Desktop/Apple/Vox/VoxTests/ApplePostProcessingLocaleResolverTests.swift)
- [TranscriptionHistoryStoreTests.swift](/Users/bhaveekjain/Desktop/Apple/Vox/VoxTests/TranscriptionHistoryStoreTests.swift)
- [TranscriptionMetricsCalculatorTests.swift](/Users/bhaveekjain/Desktop/Apple/Vox/VoxTests/TranscriptionMetricsCalculatorTests.swift)
- [VoxAppModelTests.swift](/Users/bhaveekjain/Desktop/Apple/Vox/VoxTests/VoxAppModelTests.swift)

## Dependencies

The project currently resolves these packages through Xcode:

- `FluidAudio`
- `swift-transformers`
- `yyjson`
- `swift-jinja`
- `swift-crypto`
- `swift-asn1`
- `swift-collections`

These support the local ASR runtime and its transitive model/runtime dependencies.

## Project Structure

Top-level layout:

- `Vox/`
  - app source, services, UI, assets, entitlements
- `VoxTests/`
  - unit and integration-style tests
- `VoxUITests/`
  - UI test target scaffolding
- `docs/plans/`
  - feature plans
- `docs/solutions/`
  - implementation notes and follow-up documentation

## Known Constraints

- The project is currently configured to a very recent macOS deployment target.
- Apple Intelligence quality and latency depend on device support and locale support.
- The default Xcode DerivedData path can occasionally get wedged during repeated asset rebuilds; using an isolated `-derivedDataPath` is a reliable workaround.
- A local Qwen post-processing backend is intentionally not included.
- Recording cleanup is lifecycle-driven inside the app, not handled by a separate background agent.

## Roadmap Areas

Likely next product/distribution areas:

- notarized distribution artifacts,
- installer script or Homebrew cask,
- Sparkle-based auto-updates,
- deeper dashboard polish,
- broader post-processing controls,
- packaging and release automation.

## Contributing

This repository currently follows a pragmatic local-development workflow:

- build with Xcode or `xcodebuild`,
- validate behavior with `VoxTests`,
- keep implementation notes in `docs/solutions/`,
- prefer small, testable service boundaries over heavy framework abstraction.

If you add a major feature, also add or update the corresponding plan / solution document so the next pass has usable implementation context.
