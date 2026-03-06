---
date: 2026-03-07
topic: dashboard-ui-redesign-followup
---

# Vox Dashboard UI Redesign Follow-Up

## Scope

This document captures the UI rewrite completed after the initial dock dashboard and transcription history implementation described in `docs/solutions/2026-03-06-dock-dashboard-transcription-history-implementation.md`.

It covers the redesign that replaces the original split-view dashboard with the screenshot-driven shell now present in the app.

## Why This Follow-Up Exists

The March 6 implementation delivered the functional dashboard, persistence layer, and history surfaces, but the visual structure no longer matched the intended product direction.

The updated requirement was:

- keep the existing persisted transcription history and metrics model,
- keep the dedicated dock-backed dashboard window,
- replace the current UI with a dark, sidebar-led dashboard and transcript history experience matching the provided references.

## High-Level Outcome

The dashboard window now opens into a redesigned experience with:

- a custom dark shell instead of `NavigationSplitView`,
- a persistent left sidebar with `Dashboard` and `Transcripts` destinations,
- a stats overview page with large hero metrics, progress banner, backend usage panel, monthly activity grid, and recent transcript cards,
- a redesigned transcript history page with a large search field, grouped daily sections, and card-style transcript rows,
- the existing transcription detail surface preserved as a sheet on row selection,
- UI smoke-test coverage for launch into the new default dashboard state.

## Core Design Changes

### `Vox/UI/DashboardRootView.swift`

Replaced the original sidebar/detail split implementation with a fully custom shell.

New behavior:

- app launches into `Dashboard` by default,
- sidebar now mirrors the screenshot structure,
- `Dashboard` and `Transcripts` are first-class destinations,
- placeholder surfaces reserve space for `Instructions` and `Dictionary`.

Why:

- the previous shell was structurally correct for v1 but visually far from the required layout,
- the redesign needed direct control over spacing, sidebar treatment, and page composition.

### `Vox/UI/DashboardTheme.swift`

Added a shared visual theme for the redesigned window.

Includes:

- dark background gradients,
- accent colors,
- reusable glass/panel styling,
- shared rounded-panel treatment used across dashboard surfaces.

Why:

- the redesign relies on repeated visual treatment across multiple custom surfaces,
- centralizing the styling avoids duplicating background and panel code.

## Dashboard Overview Surface

### `Vox/UI/DashboardOverviewView.swift`

Added a new overview page for the `Dashboard` destination.

This page now renders:

- a range picker,
- hero stat cards for total words, time saved, and average WPM,
- a progress banner,
- a top-sources panel based on backend usage,
- a monthly activity heatmap,
- a recent transcripts section with card rows,
- sheet presentation for transcript detail.

Important implementation details:

- overview metrics are derived from persisted records rather than new storage,
- “time saved” is estimated against a 40 WPM typing baseline,
- active days are computed from record dates,
- the top-sources panel currently groups by backend usage until true app/source attribution exists.

## Transcript History Redesign

### `Vox/UI/TranscriptionsDashboardView.swift`

Rebuilt the transcript history page to match the provided screenshot direction.

Added:

- large transcript search input,
- retention info banner,
- search-based filtering across transcript text, backend labels, warnings, and errors,
- empty states for both “no history” and “no search results”,
- modal detail presentation for selected records.

Removed:

- the old title/description + metrics grid + `HSplitView` detail layout.

### `Vox/UI/TranscriptionListView.swift`

Replaced the old `List`-based row UI with grouped section rendering and custom transcript cards.

New behavior:

- records are grouped by day,
- sections render labels like `TODAY` and dated headers,
- rows show time at the left and a large card to the right,
- status, fallback state, backend labels, preview text, and timing chips are shown in the card,
- tapping a card opens the detail sheet.

Why:

- the new visual design is card-driven rather than table/list driven,
- grouping by day matches the target transcript history layout.

### `Vox/UI/MetricsCardsView.swift`

Replaced the original multi-card metric grid with the large three-column hero card shown on the dashboard overview.

New metrics shown:

- total words,
- estimated time saved,
- average WPM.

Why:

- the redesign emphasizes a single hero stats panel instead of many operational metrics.

## Data and Architecture Boundaries Preserved

No persistence architecture was replaced in this redesign pass.

The rewrite intentionally preserved:

- `TranscriptionRecord`,
- `TranscriptionHistoryStore`,
- `TranscriptionMetricsCalculator`,
- `VoxAppModel` wiring from completed dictation sessions into persisted records.

This kept the redesign limited to view composition and derived overview metrics, rather than reopening the underlying history model.

## Testing and Verification

### `VoxUITests/VoxUITests.swift`

Updated the launch smoke test to assert on the new dashboard overview title instead of the old transcriptions title.

Verification completed:

- `xcodebuild -scheme Vox -project Vox.xcodeproj -sdk macosx build`
- `xcodebuild -scheme Vox -project Vox.xcodeproj -sdk macosx -only-testing:VoxUITests/VoxUITests test`

Result:

- build succeeded,
- the launch smoke test passed against the redesigned default dashboard state.

## Known Product Gaps After This Pass

The redesign is intentionally a UI follow-up, not a new backend capability pass.

Still deferred:

- true source attribution beyond backend grouping,
- dedicated implementations for `Instructions` and `Dictionary`,
- the “remaining words” source-of-truth if this becomes a real quota rather than a placeholder presentation,
- exact one-to-one iconography/content parity with Monologue where data does not yet exist in Vox.

## Files Added or Reworked In This Follow-Up

- `Vox/UI/DashboardTheme.swift`
- `Vox/UI/DashboardOverviewView.swift`
- `Vox/UI/DashboardRootView.swift`
- `Vox/UI/MetricsCardsView.swift`
- `Vox/UI/TranscriptionListView.swift`
- `Vox/UI/TranscriptionsDashboardView.swift`
- `VoxUITests/VoxUITests.swift`
