---
date: 2026-03-07
topic: dashboard-recording-history-followup
---

# Vox Dashboard, Recording Overlay, and History Follow-Up

## Scope

This document captures the changes made after the initial dashboard redesign follow-up.

It covers:

- dashboard cleanup and retheming adjustments,
- transcript detail presentation fixes,
- the floating recording overlay,
- paste reliability fixes,
- transcript history row redesign,
- retained recording storage, cleanup, and replay actions.

## Dashboard and Detail UI Changes

### Removed the sidebar quota card

`Vox/UI/DashboardRootView.swift`

- Removed the “Remaining words” component from the sidebar.

Why:

- it was explicitly not wanted in the redesigned dashboard.

### Fixed transcript detail dismissal

`Vox/UI/DashboardOverviewView.swift`
`Vox/UI/TranscriptionsDashboardView.swift`
`Vox/UI/TranscriptionDetailView.swift`

- Replaced the old sheet-style transcript detail presentation with an in-window overlay.
- Added dismiss on backdrop click.
- Added dismiss on close button.
- Added cancel / Escape shortcut handling.

Why:

- the sheet could remain visually stuck and did not close when clicking outside.

### Updated the dashboard color direction

`Vox/UI/DashboardTheme.swift`
`Vox/UI/MetricsCardsView.swift`
`Vox/UI/DashboardRootView.swift`
`Vox/UI/TranscriptionListView.swift`
`Vox/UI/TranscriptionDetailView.swift`

- Shifted the dashboard from the earlier cyan-led styling to a warmer graphite and yellow theme.
- Restyled the hero metrics card, sidebar selected state, transcript cards, and detail surfaces to align with the new reference direction.

## Recording Overlay

### Added a global floating recording indicator

`Vox/UI/RecordingOverlayView.swift`
`Vox/App/VoxAppModel.swift`
`Vox/Core/DictationCoordinator.swift`
`Vox/Core/DictationTypes.swift`
`Vox/Services/AudioRecorderService.swift`

- Added a non-activating floating overlay that stays visible while Vox is active.
- Positioned it bottom-center above the Dock.
- Made it compact at rest, slightly larger on hover, and larger again while actively recording.
- Added live waveform metering during recording.
- Added a passive dot-strip treatment for hover and other active states.

### Iterated on overlay styling and size

`Vox/UI/RecordingOverlayView.swift`

- Removed the yellow glow behind the waveform.
- Reduced the black fill opacity so the pill is semi-transparent rather than fully opaque.
- Added more internal padding around the waveform.
- Repeatedly reduced height and width to get closer to the WhisperFlow-like footprint.
- Increased recording-state height slightly relative to the idle state so the active pill expands when recording.

## Dictation Reliability Fixes

### Fixed invalid SF Symbol usage

`Vox/UI/TranscriptionListView.swift`

- Replaced the invalid `checkmark.waveform` symbol with a valid symbol.

Why:

- the app was logging `No symbol named 'checkmark.waveform' found in system symbol set`.

### Improved paste reliability

`Vox/Services/PasteboardTextInjector.swift`

- Increased the delay before restoring the user clipboard after simulated `Cmd+V`.

Why:

- restoring the clipboard too quickly could truncate paste behavior in apps that consume the pasteboard asynchronously.
- this matched the observed behavior where the full transcript existed in Vox, but only one word was pasted into the destination app.

## Transcript History Redesign

### Rebuilt transcript rows to match the screenshot direction

`Vox/UI/TranscriptionListView.swift`
`Vox/UI/DashboardOverviewView.swift`
`Vox/UI/TranscriptionsDashboardView.swift`

- Removed the status tags from transcript rows.
- Removed backend metadata chips from the default row presentation.
- Replaced the old heavy dashboard-card styling with a simpler history-row card.
- Reduced failed rows to terse error styling rather than showing the previous dense metadata block.
- Added a hover-state action bar for successful rows.
- Added inline retry treatment for failed rows.

### Added hover and context actions

`Vox/UI/TranscriptionListView.swift`

- Added inline hover actions for successful rows.
- Added a three-dot menu with:
  - view details,
  - play recording,
  - show in Finder,
  - delete recording.
- Added a direct copy action for transcript content.

## Retained Recordings and 14-Day Cleanup

### Persisted recordings instead of deleting them immediately

`Vox/Services/RecordingArchive.swift`
`Vox/Services/AudioRecorderService.swift`
`Vox/Core/DictationCoordinator.swift`
`Vox/Core/TranscriptionRecord.swift`

- Recording files now live in Application Support under a Vox recordings directory rather than ephemeral temp storage.
- Completed, failed, and retry-capable history records now retain a file path to the original recording when available.
- The coordinator no longer deletes the recording immediately after ASR for retained history entries.

### Added automatic 14-day pruning

`Vox/Services/RecordingArchive.swift`
`Vox/Services/TranscriptionHistoryStore.swift`

- Added retention logic that deletes recordings older than 14 days.
- Added reconciliation logic that clears stale recording references from persisted history rows if the file was pruned or otherwise missing.
- Cleanup runs when history is loaded and when history is updated.

### Added manual recording deletion

`Vox/Services/TranscriptionHistoryStore.swift`
`Vox/App/VoxAppModel.swift`
`Vox/UI/TranscriptionDetailView.swift`
`Vox/UI/TranscriptionListView.swift`

- Users can manually delete the retained recording while preserving the transcript row.
- Added play and Finder reveal actions for any row that still has an associated recording file.

## Retry From Saved Recording

`Vox/App/VoxAppModel.swift`

- Added retry logic that:
  - re-runs ASR using the retained recording file,
  - re-runs post-processing using the record’s selected backend,
  - appends a fresh history row with the new result.

Why:

- the retry affordance in the redesigned row and the three-dot menu needed to operate on the saved recording rather than behave like a placeholder.

## Files Added in This Follow-Up

- `Vox/Services/RecordingArchive.swift`
- `Vox/UI/RecordingOverlayView.swift`
- `docs/solutions/2026-03-07-dashboard-recording-history-followup.md`

## Verification

Verified with repeated successful builds:

- `xcodebuild -scheme Vox -project Vox.xcodeproj -sdk macosx build`

## Remaining Notes

- Recording cleanup is lifecycle-driven inside the app, not a separate background daemon.
- The transcript row visuals are now much closer to the reference, but any final pixel-level parity work should be treated as a separate visual refinement pass.
