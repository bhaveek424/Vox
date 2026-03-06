---
date: 2026-03-06
topic: post-processing-backend
---

# Vox Post-Processing Backend Changes (2026-03-06)

This document summarizes the changes made to add selectable post-processing backends, surface effective backend and fallback warnings, and reduce Apple Intelligence post-processing latency by adding warmup + stricter generation constraints + a hard timeout.

## User-Facing Behavior Changes

- A new “Post-processing” section appears in the menu bar UI with a backend picker.
- The selected backend is persisted across launches.
- After a dictation completes, the UI shows:
  - Selected backend (what the user requested)
  - Effective backend (what was actually used after fallback)
  - Warning text when fallback occurred (for example, Apple unavailable/timeout)

## Backend Selection and Persistence

### New settings store

- Added `PostProcessingSettingsStore` (UserDefaults-backed) in `Vox/Services/PostProcessingSettingsStore.swift`.
- Persists:
  - `selectedPostProcessingBackend` (String, default `deterministic`)
  - `qwenConservativeMode` (Bool, default `true`, reserved for Phase 3+)

### Wiring into the app model

- `Vox/App/VoxAppModel.swift`
  - Creates and holds `postProcessingSettings: PostProcessingSettingsStore`.
  - Sets `coordinator.selectedBackend` from settings on init.
  - Subscribes to backend changes and updates `coordinator.selectedBackend`.
  - Triggers backend preparation (prewarm) whenever backend changes.

## Dictation Pipeline Integration

### Coordinator now uses async post-processing

- `Vox/Core/DictationCoordinator.swift`
  - `TextProcessor` dependency replaced with `PostProcessor`.
  - Adds `selectedBackend` (default `.deterministic`).
  - Calls `await postProcessor.process(raw:backend:context:)`.
  - Stores `lastPostProcessingResult` for UI.
  - Logging includes `selected=` and `effective=` plus warning logs when present.

### New `PostProcessor.prepare` hook (prewarm)

- `Vox/Core/DictationTypes.swift`
  - Adds `prepare(backend:context:)` to `PostProcessor`.
  - Default no-op implementation in an extension.
- `Vox/Services/CompositePostProcessor.swift`
  - Forwards `prepare(...)` to the selected backend if registered.
- `Vox/Core/DictationCoordinator.swift`
  - Adds `prepareSelectedPostProcessingBackend()` which calls `postProcessor.prepare(...)`.
- `Vox/App/VoxAppModel.swift`
  - Calls `coordinator.prepareSelectedPostProcessingBackend()` on init and when selection changes.

## Post-Processing Backends

### Composite router + deterministic fallback

- `Vox/Services/CompositePostProcessor.swift`
  - Routes by selected backend.
  - Deterministic is always available.
  - If selected backend is unavailable or returns empty output, falls back to deterministic and returns a warning.

- `Vox/Services/DeterministicPostProcessor.swift`
  - Adapts existing rule-based cleanup behind the async `PostProcessor` interface.

### Apple Intelligence backend (latency + robustness work)

- `Vox/Services/AppleFoundationPostProcessor.swift`
  - Availability gated (`SystemLanguageModel.default.isAvailable`) and locale gated (`supportsLocale`).
  - Uses a conservative “instructions” string for the session rather than embedding a long prompt template.
  - Constrains generation:
    - `GenerationOptions(sampling: .greedy, maximumResponseTokens: ...)`
  - Adds a hard timeout path intended to bound latency when the Apple model stalls.
  - Adds prewarm via `LanguageModelSession.prewarm()` when Apple is selected.

Notes:
- This backend still can be slower than deterministic on some devices or on first use. The goal of these changes is: if Apple is slow or hangs, it should fail fast and fall back rather than leaving the pipeline stuck in `.processing`.

## UI Changes

- `Vox/UI/MenuBarRootView.swift`
  - Adds “Post-processing” section.
  - Backend picker (currently: Deterministic, Apple Intelligence).
  - Shows selected/effective backend and any warnings from `lastPostProcessingResult`.

## Tests Added/Updated

- Updated coordinator tests to use `PostProcessor` instead of `TextProcessor`:
  - `VoxTests/DictationCoordinatorTests.swift`
  - Added test coverage to ensure backend selection is passed through and `lastPostProcessingResult` is stored.

- Added new test suites:
  - `VoxTests/CompositePostProcessorTests.swift` (routing + fallback behavior)
  - `VoxTests/PostProcessingSettingsStoreTests.swift` (defaults + persistence)
  - `VoxTests/VoxAppModelTests.swift` (selection updates coordinator backend)

## Commands Used For Verification

- `xcodebuild -scheme Vox test -destination 'platform=macOS' -only-testing:VoxTests`

## Known Log Noise (Not Addressed Here)

- AppKit warning about `-layoutSubtreeIfNeeded` during layout recursion: likely unrelated to post-processing latency; investigate separately if it correlates with UI hangs.
- CoreAudio log `Abandoning I/O cycle because reconfig pending`: likely device reconfiguration noise; investigate if recordings are affected.

