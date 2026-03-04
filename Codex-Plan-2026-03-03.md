---
status: active
source_notebook: 358c4196-d867-4be7-927c-83ce470bf452
source_note: 720d7ccf-5ebb-4d73-aeab-980ea002b839
last_updated: 2026-03-04
---

# Codex Plan: Hold-to-Talk Dictation MVP (Parakeet-First)

## Step-by-Step Tasks

- [x] Bootstrap native macOS shell (menu-bar app skeleton, resident lifecycle, status UI)
- [x] Permissions gate (microphone + accessibility checks with deep links)
- [x] Global hotkey (event-tap monitor, default Right Option hold, `Esc` cancel)
- [x] Press/hold recording (start on down, stop on up, temp `.m4a` session files)
- [x] Parakeet transcription integration (full local `AsrManager` / `TdtDecoderV3` runtime wiring)
- [x] Local processed text rules (whitespace, capitalization, punctuation cleanup, filler dedupe)
- [x] Auto-paste output (clipboard write, Cmd+V injection, clipboard restore)
- [x] Coordinator hardening (state transitions, failure reset to `idle`, repeated session safety)
- [x] UX + instrumentation (status, error visibility, stage timing logs)

## Notes

Parakeet integration uses FluidAudio Swift framework (SPM) wrapping the CoreML `parakeet-tdt-0.6b-v3-coreml` model. `FluidAudioParakeetRuntime` implements `ParakeetRuntime` protocol, `AsrModelManager` handles download lifecycle. Falls back to on-device Apple Speech when model is not yet downloaded.
