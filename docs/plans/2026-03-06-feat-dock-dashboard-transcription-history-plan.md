# Plan: Add Dock Dashboard with Transcription History and Metrics

## Summary

Vox is currently a menu bar app with an accessory activation policy and a compact popover UI.

We want to keep the menu bar experience, but also add a dock-backed dashboard application window that gives users more visibility and control. The first dashboard slice should focus on a `Transcriptions` tab that shows:

1. transcription history,
2. transcription metrics,
3. recent transcriptions with enough detail to inspect what happened.

This should be implemented as a proper app window, not as an expanded menu bar popover.

## Product Decision

- Keep the existing `MenuBarExtra` flow for fast dictation controls.
- Add a dock presence and a main dashboard window.
- Use the dashboard as the richer management surface.
- Ship the dashboard shell with tabs, but only implement the `Transcriptions` tab in v1.

## Current State

### App model

- `Vox/App/AppDelegate.swift` sets `NSApp.setActivationPolicy(.accessory)`, so Vox does not appear as a normal dock app.
- `Vox/VoxApp.swift` only defines:
  - `MenuBarExtra`
  - `Settings`
- There is no dashboard window scene today.

### Data available today

- `Vox/Core/DictationCoordinator.swift` already exposes:
  - `lastRawTranscript`
  - `lastProcessedText`
  - `lastError`
  - `lastTimings`
  - `lastPostProcessingResult`
- Timing data already includes:
  - recording
  - transcription
  - processing
  - paste
  - total

### Missing pieces

- No persisted transcription history.
- No dashboard-oriented view models or stores.
- No metrics aggregation.
- No window-opening commands from either the dock app shell or the menu bar UI.

## Goals

- Add a dock app UI without losing the menu bar experience.
- Give users a persistent dashboard where they can inspect recent dictation activity.
- Persist transcription sessions locally so history survives relaunches.
- Surface useful aggregate metrics from real usage, not just the most recent dictation.

## Non-Goals

- Full analytics or cloud sync.
- Search across massive history sets.
- Multi-tab feature set beyond the dashboard shell plus the `Transcriptions` tab.
- Editing or reprocessing historical transcripts.
- Account system or cross-device storage.

## User Experience

## Entry Points

Users should be able to open the dashboard from:

- the dock icon,
- the app launch itself,
- a button in the menu bar UI,
- future keyboard/menu commands.

## Dashboard Structure

Use a standard desktop app window with a sidebar or top tab shell. For v1:

- `Transcriptions`

Reserve room for future tabs, but do not build them yet.

## Transcriptions Tab

The `Transcriptions` tab should contain three regions:

### 1. Summary metrics

Show compact cards for:

- total transcriptions,
- successful transcriptions,
- failed transcriptions,
- average total time,
- average transcription time,
- average processing time,
- backend usage split,
- last transcription timestamp.

### 2. Recent transcription list

Show a reverse-chronological list with rows that include:

- processed text preview,
- timestamp,
- selected backend,
- effective backend,
- duration,
- success or failure state,
- warning indicator if fallback occurred.

### 3. Selected transcription detail

When a row is selected, show a detail panel with:

- full raw transcript,
- full processed transcript,
- timing breakdown,
- selected vs effective backend,
- warning text,
- error text if present.

## Technical Decisions

## 1. Convert Vox from accessory-only to dock + menu bar app

Change activation policy from `.accessory` to `.regular`.

This is the cleanest way to support:

- a dock icon,
- standard window behavior,
- app activation on dock click,
- a persistent dashboard experience.

Keep the `MenuBarExtra` in place. Vox should become a dock app that also provides a menu bar control surface.

## 2. Add a main dashboard scene

In `Vox/VoxApp.swift`, add a dashboard window scene, likely via `WindowGroup` or a dedicated `Window`.

Recommended structure:

- `MenuBarExtra` for quick controls
- `WindowGroup("Dashboard")` for the main app UI
- `Settings` for app settings

The dashboard should be the primary dock-visible surface.

## 3. Persist transcription history locally

Introduce a dedicated history store rather than trying to derive dashboard state directly from `DictationCoordinator`.

Recommended implementation:

- `TranscriptionHistoryStore`
- local persistence in Application Support
- JSON-backed storage for v1

Why JSON-backed storage is the right first step:

- the data model is small and append-oriented,
- the app does not yet justify SwiftData/Core Data complexity,
- export/debugging is easier,
- migration to a richer persistence layer later remains possible.

## 4. Record transcription sessions as a first-class model

Add a persisted model such as:

`TranscriptionRecord`

Suggested fields:

- `id`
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

Where `status` is one of:

- `success`
- `failed`
- `cancelled`
- `dropped`

This gives the dashboard a stable data contract independent of the live coordinator.

## 5. Add metrics aggregation as a separate layer

Do not compute dashboard metrics inside SwiftUI views.

Introduce a small aggregation layer, for example:

- `TranscriptionMetrics`
- `TranscriptionMetricsCalculator`

This should derive:

- counts,
- averages,
- success rate,
- backend usage,
- rolling recent activity summaries.

## Proposed Architecture

## New models and stores

- `Vox/Core/TranscriptionRecord.swift`
- `Vox/Services/TranscriptionHistoryStore.swift`
- `Vox/Services/TranscriptionMetricsCalculator.swift`

## New dashboard UI

- `Vox/UI/DashboardRootView.swift`
- `Vox/UI/TranscriptionsDashboardView.swift`
- `Vox/UI/TranscriptionListView.swift`
- `Vox/UI/TranscriptionDetailView.swift`
- `Vox/UI/MetricsCardsView.swift`

## App model wiring

Extend `Vox/App/VoxAppModel.swift` to own:

- `transcriptionHistoryStore`
- derived dashboard-facing state if needed

The app model should subscribe to dictation completion events and append records into history storage.

## Coordinator integration

`DictationCoordinator` should remain focused on live dictation behavior.

Avoid teaching it about persistence directly if possible. Preferred pattern:

- coordinator emits enough published state for the app model to observe completion,
- app model constructs `TranscriptionRecord`,
- history store persists it.

If that proves too awkward, a narrow callback or delegate for pipeline completion is acceptable, but the store should still live above the coordinator.

## Data Flow

1. User dictates.
2. `DictationCoordinator` completes or fails.
3. `VoxAppModel` captures the session outcome.
4. `TranscriptionHistoryStore` appends a `TranscriptionRecord`.
5. Dashboard observes store updates.
6. `TranscriptionMetricsCalculator` recomputes aggregates.
7. `Transcriptions` tab refreshes list, detail, and metrics.

## Phases

## Phase 1: App Shell and Windowing

1. Change activation policy to `.regular`.
2. Add dashboard window scene.
3. Keep `MenuBarExtra` working.
4. Add “Open Dashboard” entry point from the menu bar UI.

## Phase 2: History Persistence

1. Define `TranscriptionRecord`.
2. Build `TranscriptionHistoryStore` with JSON persistence under Application Support.
3. Add retention behavior for v1:
   - keep a bounded local history,
   - cap to a reasonable count such as the latest 500 or 1000 records.
4. Wire completed dictation outcomes into the store.

## Phase 3: Metrics Layer

1. Build `TranscriptionMetricsCalculator`.
2. Aggregate counts and average timings.
3. Add backend usage breakdown.
4. Add failure and fallback visibility.

## Phase 4: Dashboard UI

1. Create dashboard window shell.
2. Add `Transcriptions` tab.
3. Add metric cards.
4. Add recent transcription list.
5. Add selected transcription detail pane.
6. Handle empty state cleanly.

## Phase 5: Polish

1. Add copy-to-clipboard affordances for transcript text.
2. Add clear-history action with confirmation.
3. Add row status styling for success, failure, and fallback.
4. Ensure keyboard navigation works in the list/detail flow.

## Acceptance Criteria

- Vox appears in the dock and opens a dashboard window.
- The menu bar extra still works for quick dictation controls.
- Every completed dictation attempt is recorded into local history with status and timestamps.
- The dashboard `Transcriptions` tab shows recent transcriptions after relaunch.
- Metrics are computed from persisted records, not just in-memory live state.
- Users can inspect raw transcript, processed transcript, timing data, and backend outcome for a selected transcription.
- Fallbacks and failures are visible in the dashboard.

## Testing Plan

## Unit Tests

- `TranscriptionHistoryStore` persistence and reload behavior
- retention cap behavior
- `TranscriptionMetricsCalculator` aggregate correctness
- record creation from coordinator outcomes

## Integration Tests

- successful dictation creates a persisted record
- failed dictation creates a persisted record with error state
- dashboard metrics update after new records are added

## UI Tests

- dashboard window opens
- `Transcriptions` tab renders empty state on first launch
- list populates after seeded records
- selecting a row updates the detail pane

## Risks

### 1. Windowing regressions

Changing from `.accessory` to `.regular` may alter app-launch behavior and user expectations. This is the correct product move, but it needs validation so the menu bar experience does not regress.

### 2. Persistence boundaries

If we couple persistence too tightly to `DictationCoordinator`, the live dictation pipeline will become harder to maintain. Keep dashboard persistence one layer above.

### 3. Metrics trustworthiness

Metrics should only count finalized records. Avoid mixing partial in-flight state with persisted history summaries.

## Recommended First Implementation Slice

Build the smallest end-to-end usable version in this order:

1. dock app window,
2. persisted `TranscriptionRecord`,
3. recent transcription list,
4. detail view,
5. summary metrics cards.

That delivers the dashboard value quickly and establishes the right architecture for future tabs.
