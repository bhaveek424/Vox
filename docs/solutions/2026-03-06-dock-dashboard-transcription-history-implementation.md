---
date: 2026-03-06
topic: dock-dashboard-transcription-history-implementation
---

# Vox Dock Dashboard and Transcription History Implementation

## Scope

This document describes the code added and changed to implement the dock-backed dashboard and persisted transcription history from `docs/plans/2026-03-06-feat-dock-dashboard-transcription-history-plan.md`.

It covers only the code written in this implementation pass.

## High-Level Outcome

The app now has:

- a normal dock presence,
- a dedicated dashboard window,
- persisted local transcription history,
- aggregate metrics derived from persisted records,
- a `Transcriptions` dashboard surface with metrics, list, detail, copy actions, and clear-history support,
- test coverage for the new coordinator, store, metrics, and app-model behavior.

## App Shell Changes

### `Vox/App/AppDelegate.swift`

Changed activation policy from `.accessory` to `.regular`.

Why:

- this makes Vox appear in the dock,
- enables normal window behavior,
- supports the dashboard as a first-class app surface.

### `Vox/VoxApp.swift`

Added a dedicated dashboard window scene:

- `Window("Dashboard", id: DashboardRootView.windowID)`

Kept the existing menu bar extra:

- `MenuBarExtra("Vox", systemImage: ...)`

Result:

- app launch now has a standard window surface,
- the menu bar surface remains available for quick controls.

### `Vox/UI/MenuBarRootView.swift`

Added:

- `@Environment(\.openWindow)` usage
- an `Open Dashboard` button

Result:

- the dashboard can be opened from the menu bar UI, as required by the plan.

## New Data Model and Session Capture

### `Vox/Core/TranscriptionRecord.swift`

Added:

- `TranscriptionStatus`
- `DictationSessionOutcome`
- `TranscriptionRecord`

Important fields:

- `createdAt`
- `rawTranscript`
- `processedText`
- `selectedBackend`
- `effectiveBackend`
- `warning`
- `error`
- `recordingDuration`
- `transcriptionDuration`
- `processingDuration`
- `pasteDuration`
- `totalDuration`
- `status`

Why this exists:

- the coordinator needed a stable session-completion payload,
- the dashboard needed a persisted model independent of live transient state.

### `Vox/Core/DictationTypes.swift`

Updated `PostProcessingBackend` to conform to:

- `Codable`
- `Sendable`

Why:

- persisted history records store backend values directly.

### `Vox/Core/DictationCoordinator.swift`

Added:

- `@Published private(set) var lastCompletedSession`
- per-session temporary state for raw text, processed text, result, and stage timestamps
- outcome publication for `success`, `failed`, `cancelled`, and `dropped`

Behavior now captured:

- successful dictation publishes a complete session outcome,
- ASR or pipeline failures publish a failed outcome,
- cancellation publishes a cancelled outcome,
- short recordings or empty transcript/output cases publish dropped outcomes.

Why this change matters:

- the previous coordinator only exposed "last known" UI state,
- there was no reliable completion event to persist every attempt.

## Persistence and Metrics

### `Vox/Services/TranscriptionHistoryStore.swift`

Added a JSON-backed store with:

- local persistence under Application Support,
- in-memory published `records`,
- in-memory published `metrics`,
- bounded retention with a default cap of `500`,
- `append(_:)` and `clear()`

Persistence behavior:

- newest records are kept first,
- records are encoded with ISO 8601 dates,
- writes are atomic.

Why JSON was chosen:

- the data model is small,
- history is append-oriented,
- it avoids SwiftData/Core Data complexity for v1.

### `Vox/Services/TranscriptionMetricsCalculator.swift`

Added:

- `BackendUsageSummary`
- `TranscriptionMetrics`
- `TranscriptionMetricsCalculator`

Metrics currently derived:

- total count,
- success count,
- failed count,
- cancelled count,
- dropped count,
- fallback count,
- average total time,
- average transcription time,
- average processing time,
- backend usage distribution,
- last transcription timestamp.

Important implementation detail:

- averages are based on successful sessions only, so incomplete or failed attempts do not distort timing cards.

## App Model Wiring

### `Vox/App/VoxAppModel.swift`

Added:

- `transcriptionHistoryStore`
- coordinator subscription to `$lastCompletedSession`
- `transcriptionMetrics` computed access

New data flow:

1. `DictationCoordinator` finishes a session.
2. It publishes `lastCompletedSession`.
3. `VoxAppModel` converts that outcome into `TranscriptionRecord`.
4. `TranscriptionHistoryStore` persists and republishes records and metrics.
5. Dashboard views observe the store via the app model.

Why this is the right boundary:

- persistence lives above the coordinator,
- the coordinator remains focused on the dictation pipeline,
- dashboard state is derived from persisted records, not ad hoc UI state.

## Dashboard UI

### `Vox/UI/DashboardRootView.swift`

Added the dashboard shell using `NavigationSplitView`.

Current tab shell:

- `Transcriptions`

Why this shape:

- it reserves room for future tabs without implementing them yet.

### `Vox/UI/TranscriptionsDashboardView.swift`

Added the main transcriptions surface with:

- title and description,
- empty state,
- metrics region,
- split list/detail layout,
- clear-history confirmation flow,
- default record selection behavior,
- accessibility identifier for the main title.

### `Vox/UI/MetricsCardsView.swift`

Added metric cards for:

- total transcriptions,
- successful transcriptions,
- failed transcriptions,
- average total time,
- average transcription time,
- average processing time,
- backend usage,
- last transcription timestamp.

### `Vox/UI/TranscriptionListView.swift`

Added the reverse-chronological list with row metadata:

- processed preview,
- timestamp,
- selected backend,
- effective backend,
- duration,
- status,
- fallback indicator.

### `Vox/UI/TranscriptionDetailView.swift`

Added the detail pane with:

- processed transcript,
- raw transcript,
- timing breakdown,
- selected versus effective backend,
- warning display,
- error display,
- copy buttons for transcript text.

## Tests Added or Updated

### `VoxTests/DictationCoordinatorTests.swift`

Extended coverage for:

- successful sessions producing `lastCompletedSession`,
- effective backend capture,
- failed session publication,
- cancelled session publication.

### `VoxTests/VoxAppModelTests.swift`

Added coverage for:

- app model persistence wiring from coordinator completion into history store.

### `VoxTests/TranscriptionHistoryStoreTests.swift`

Added coverage for:

- append and reload persistence,
- retention cap behavior.

### `VoxTests/TranscriptionMetricsCalculatorTests.swift`

Added coverage for:

- count aggregation,
- timing averages,
- backend usage,
- fallback counting.

### `VoxUITests/VoxUITests.swift`

Updated UI coverage to target the dashboard launch path instead of the old accessory-only app assumptions.

### `VoxUITests/VoxUITestsLaunchTests.swift`

Updated launch environment to use `VOX_UI_TEST_MODE=1`.

## Verification Status

Implementation status:

- the code was written and integrated end to end,
- the app build progressed after fixing the new history store import,
- test files were added for the new behavior.

Important caveat:

- full macOS XCTest verification was not cleanly observed to completion in this session,
- the UI test locator needed one follow-up adjustment during the run,
- the current gap is final test confirmation, not missing feature code.

## Files Added

- `Vox/Core/TranscriptionRecord.swift`
- `Vox/Services/TranscriptionHistoryStore.swift`
- `Vox/Services/TranscriptionMetricsCalculator.swift`
- `Vox/UI/DashboardRootView.swift`
- `Vox/UI/MetricsCardsView.swift`
- `Vox/UI/TranscriptionListView.swift`
- `Vox/UI/TranscriptionDetailView.swift`
- `Vox/UI/TranscriptionsDashboardView.swift`
- `VoxTests/TranscriptionHistoryStoreTests.swift`
- `VoxTests/TranscriptionMetricsCalculatorTests.swift`

## Files Changed

- `Vox/App/AppDelegate.swift`
- `Vox/App/VoxAppModel.swift`
- `Vox/Core/DictationCoordinator.swift`
- `Vox/Core/DictationTypes.swift`
- `Vox/UI/MenuBarRootView.swift`
- `Vox/VoxApp.swift`
- `VoxTests/DictationCoordinatorTests.swift`
- `VoxTests/VoxAppModelTests.swift`
- `VoxUITests/VoxUITests.swift`
- `VoxUITests/VoxUITestsLaunchTests.swift`

## Summary

The main architectural change in this implementation is that dictation attempts are now treated as first-class completed sessions with a persistence boundary above the coordinator.

That unlocked:

- reliable history across relaunches,
- metrics derived from stored usage,
- a dock-first dashboard window,
- and a UI surface that can grow into future dashboard tabs without reworking the core data flow.
