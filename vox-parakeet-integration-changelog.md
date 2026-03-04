# Vox — Parakeet TDT v3 Integration Changelog

**Date**: 2026-03-04  
**Scope**: Completing Codex-Plan Task 5 — Parakeet transcription integration

---

## Summary

Wired the **FluidAudio** Swift framework into Vox to provide full local Parakeet TDT v3 CoreML transcription. The app now downloads and loads the `parakeet-tdt-0.6b-v3-coreml` model from HuggingFace on first launch, enabling on-device ASR via Apple Neural Engine without any cloud APIs.

---

## Architecture

```
VoxAppModel
├── AsrModelManager (model download lifecycle)
│   └── FluidAudioParakeetRuntime (ParakeetRuntime protocol)
│       └── FluidAudio.AsrManager (CoreML inference)
├── DictationCoordinator
│   └── ParakeetAsrEngine (AsrEngine protocol)
│       ├── runtime: ParakeetRuntime? → FluidAudioParakeetRuntime
│       └── fallbackEngine: OnDeviceSpeechAsrEngine (Apple Speech)
└── PermissionGate (mic + accessibility checks)
```

### Data Flow

1. User holds Right Option → hotkey down → `AudioRecorderService` starts recording `.m4a` (16kHz mono)
2. User releases → hotkey up → recording stops
3. `ParakeetAsrEngine.transcribe(audioURL:)` called
4. If Parakeet runtime is ready → `FluidAudioParakeetRuntime.transcribe(audioURL:)` → `AsrManager.transcribe()` (CoreML on ANE)
5. If runtime not ready → falls back to `OnDeviceSpeechAsrEngine` (Apple Speech framework)
6. Raw transcript → `RuleBasedTextProcessor` (whitespace, filler, punctuation, capitalization cleanup)
7. Processed text → `PasteboardTextInjector` (clipboard write + Cmd+V injection + clipboard restore)

---

## Files Created

### `Vox/Services/FluidAudioParakeetRuntime.swift`
- Implements `ParakeetRuntime` protocol  
- Wraps FluidAudio's `AsrManager` for CoreML transcription
- Methods: `initialize(models:)`, `transcribe(audioURL:)`, `cleanup()`
- Error type: `ParakeetRuntimeError.notInitialized`

### `Vox/Services/AsrModelManager.swift`
- `@MainActor ObservableObject` managing model download lifecycle
- `AsrModelState` enum: `.notDownloaded`, `.downloading(Double)`, `.ready`, `.failed(String)`
- Calls `AsrModels.downloadAndLoad(version: .v3)` on first activation
- Publishes state for UI binding (menu bar model status)
- Exposes `runtime: ParakeetRuntime?` (non-nil only when `.ready`)
- Retry support via `retryLoading()`

### `Vox/Vox.entitlements`
- `com.apple.security.device.audio-input` = true
- Required because `ENABLE_HARDENED_RUNTIME = YES` — without this entitlement, macOS silently denies microphone access and never shows the permission dialog

### `.gitignore`
- Standard Xcode/macOS rules: `.derivedData/`, `xcuserdata/`, `.DS_Store`, `build/`, etc.

---

## Files Modified

### `Vox/Services/ParakeetAsrEngine.swift`
- Changed `runtime` from `let` to `var`
- Added `updateRuntime(_:)` method for hot-swapping runtime after async model download
- Existing fallback to `OnDeviceSpeechAsrEngine` preserved

### `Vox/App/VoxAppModel.swift`
- Added `modelManager: AsrModelManager` property
- Added `asrEngine: ParakeetAsrEngine` reference for runtime updates
- Added Combine subscriptions to forward `objectWillChange` from nested ObservableObjects (`permissionGate`, `coordinator`, `modelManager`) — required because SwiftUI doesn't auto-propagate changes from nested ObservableObjects
- On model `.ready`, auto-wires runtime into `ParakeetAsrEngine`
- `activate()` triggers `modelManager.loadModelsIfNeeded()`

### `Vox/UI/MenuBarRootView.swift`
- Added model status section showing: download progress, "Parakeet ready", or error with retry
- Shows "Using Apple Speech fallback" when model not available
- Permission buttons now show "Grant" when unknown vs "Open Settings" when denied

### `Vox/Services/PermissionGate.swift`
- Fixed `kAXTrustedCheckOptionPrompt.takeRetainedValue()` → `.takeUnretainedValue()` (was incorrectly retaining a global constant)
- `requestMicrophoneAccess()` now opens System Settings directly when status is `.denied` (macOS won't re-show the dialog once denied)

### `Vox.xcodeproj/project.pbxproj`
- Added FluidAudio SPM dependency (`https://github.com/FluidInference/FluidAudio.git`, from `0.7.9`)
- Added `CODE_SIGN_ENTITLEMENTS = Vox/Vox.entitlements` to both Debug and Release configs

### `Codex-Plan-2026-03-03.md`
- Marked Task 5 (Parakeet transcription integration) as complete `[x]`
- Updated notes with implementation details

---

## Key Bugs Fixed

1. **Nested ObservableObject propagation** — `permissionGate`, `coordinator`, and `modelManager` changes weren't reflecting in the SwiftUI view because SwiftUI only subscribes to the parent `VoxAppModel.objectWillChange`, not children. Fixed by forwarding child `objectWillChange` publishers via Combine.

2. **Missing audio-input entitlement** — Hardened Runtime requires `com.apple.security.device.audio-input` for microphone access. Without it, `AVCaptureDevice.requestAccess(for: .audio)` silently returns `.denied` and the app never appears in System Settings > Microphone.

3. **Accessibility prompt memory bug** — `kAXTrustedCheckOptionPrompt.takeRetainedValue()` over-releases a global constant. Changed to `.takeUnretainedValue()`.

---

## Dependencies Added

| Package | Version | Purpose |
|---------|---------|---------|
| FluidAudio | ≥ 0.7.9 | CoreML ASR with Parakeet TDT v3, model download, audio preprocessing, TDT decoding |

Model: `FluidInference/parakeet-tdt-0.6b-v3-coreml` from HuggingFace (~600MB, downloaded to `~/Library/Application Support/FluidAudio/Models/`)

---

## Build & Runtime Notes

- **macOS deployment target**: 26.2
- **Swift concurrency**: `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY = YES`
- **First-run**: Model downloads from HuggingFace (~600MB). After that, fully offline.
- **Performance**: ~110–190× RTF on Apple Silicon (1 min audio ≈ 0.5s on M4 Pro)
- **TCC reset command**: `tccutil reset Microphone fastsay.Vox` (use after rebuilds if mic permission gets stuck)
