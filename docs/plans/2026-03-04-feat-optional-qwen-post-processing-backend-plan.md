# Plan: Optional Local Qwen Post-Processing Backend with Apple/Qwen Selection

## Summary
Add a selectable post-processing system in Vox so users can choose between:
1. `Deterministic` (existing rule-based cleanup),
2. `Apple Intelligence` (when available),
3. `Qwen Local` (optional downloaded model, no external app/tool required).

This will be implemented with a single backend selector. If `Qwen` is selected, Apple post-processing is not used. If selected backend is unavailable or errors, fallback is `Deterministic` only.

The scope includes Apple + Qwen in the same feature, with conservative cleanup behavior (no semantic rewriting), and manual Qwen model download from inside Vox.

## Success Criteria
- Users on devices without Apple Intelligence can still use AI-assisted post-processing via Qwen.
- Users can explicitly select backend: `Deterministic`, `Apple`, or `Qwen`.
- Qwen model is downloaded and managed by Vox (no Ollama or separate tool).
- If Qwen is selected and healthy, Apple backend is never invoked.
- On backend failure/unavailability, processing continues via deterministic fallback, with visible status in UI.
- Existing dictation pipeline remains stable and does not regress baseline behavior.

## Important API / Interface Changes
- Replace current single `TextProcessor` usage with a backend-aware async post-processing interface.

1. In `Vox/Core/DictationTypes.swift`:
- Add `enum PostProcessingBackend: String, CaseIterable { case deterministic, apple, qwen }`
- Add `struct PostProcessingContext { let locale: Locale; let conservativeMode: Bool }`
- Add `struct PostProcessingResult { let text: String; let selectedBackend: PostProcessingBackend; let effectiveBackend: PostProcessingBackend; let warning: String? }`
- Add `protocol PostProcessor: AnyObject { func process(raw: String, backend: PostProcessingBackend, context: PostProcessingContext) async -> PostProcessingResult }`

2. In `Vox/Core/DictationCoordinator.swift`:
- Replace `textProcessor: TextProcessor` dependency with `postProcessor: PostProcessor`.
- Update processing stage call to async post-processing.
- Log `selectedBackend`, `effectiveBackend`, and fallback reason in timing logs.

3. New settings contract:
- Add persisted setting `selectedPostProcessingBackend` with default `.deterministic`.
- Add persisted setting `qwenConservativeMode` default `true` (future-proof, fixed true in UI for v1).

4. New model/runtime contract:
- Add `QwenModelState` enum similar to existing `AsrModelState`.
- Add `QwenModelManager` with `download`, `retry`, `cleanup`, `runtimeReady`.

## Architecture and Implementation Plan

## Phase 1: Backend Abstraction and Deterministic Baseline
1. Create `CompositePostProcessor` service as the single coordinator for all backends.
2. Move existing `RuleBasedTextProcessor` behind a `DeterministicPostProcessor` adapter.
3. Keep deterministic behavior as hard fallback in all failure paths.
4. Wire `DictationCoordinator` to `CompositePostProcessor` and preserve existing outputs when backend is `.deterministic`.

## Phase 2: Apple Intelligence Backend
1. Add `AppleFoundationPostProcessor` service using Foundation Models framework.
2. Availability gate per request via system availability API.
3. Use conservative prompt policy:
- remove fillers/disfluencies,
- fix punctuation/capitalization,
- preserve meaning and order,
- no added facts,
- output plain cleaned text only.
4. If unavailable/error, return deterministic fallback with warning in `PostProcessingResult`.

## Phase 3: Qwen Local Backend (In-Process)
1. Add in-process Qwen runtime wrapper (`QwenRuntime`) and post-processor service (`QwenPostProcessor`).
2. Runtime choice locked for v1: direct in-process inference (Parakeet-like integration pattern).
3. Add `QwenModelManager` patterned after `AsrModelManager`:
- states: `.notDownloaded`, `.downloading(progress)`, `.ready`, `.failed(message)`,
- manual `downloadModel()` trigger,
- checksum validation before activation,
- persistent local model path under app support directory.
4. Add model manifest constants:
- default model tier: Qwen 3.5 2B Q4_K_M artifact,
- pinned URL + SHA256 checksum,
- disk size estimate shown in UI before download.
5. Inference defaults for conservative cleanup:
- low temperature,
- constrained max tokens based on input length,
- short context window to reduce RAM pressure.
6. If runtime init/inference fails, emit warning and fallback deterministic.

## Phase 4: Settings, UI, and Selection Rules
1. Add new section in `Vox/UI/MenuBarRootView.swift`:
- backend picker: `Deterministic`, `Apple`, `Qwen`,
- current effective backend badge,
- warning text when fallback is active.
2. Add Qwen model controls:
- `Download` button (manual trigger),
- progress bar and size hint,
- `Retry` on failure,
- optional `Remove model` action.
3. Selection behavior:
- picker is mutually exclusive,
- selecting `Qwen` means Apple is not used for that request,
- no silent auto-switch to Apple when Qwen fails; deterministic fallback only.
4. Keep existing ASR model status section unchanged except visual layout adjustments for readability.

## Phase 5: VoxAppModel Wiring
1. Add `postProcessingSettingsStore`, `qwenModelManager`, and `compositePostProcessor` to `VoxAppModel`.
2. Pass selected backend + context into coordinator.
3. Forward observable state updates so menu UI reacts to:
- backend selection changes,
- Qwen download state,
- last fallback warning.

## Data Flow (Final)
1. ASR generates raw transcript.
2. Coordinator calls `CompositePostProcessor.process(raw, backend, context)`.
3. Composite routes by selected backend:
- `deterministic` -> deterministic cleanup,
- `apple` -> Apple backend if available else deterministic fallback,
- `qwen` -> Qwen backend if model/runtime ready else deterministic fallback.
4. Result text is pasted; warnings and effective backend are surfaced in UI and logs.

## Failure Modes and Explicit Behavior
- Qwen selected + model not downloaded: deterministic fallback + UI warning.
- Qwen selected + runtime crash/error: deterministic fallback + UI warning + retry affordance.
- Apple selected + unavailable device/disabled feature: deterministic fallback + UI warning.
- Empty or whitespace-only AI output: treat as backend failure and fallback deterministic.
- Backend timeout: cancel AI step and fallback deterministic within bounded timeout.

## Testing and Acceptance Scenarios

## Unit Tests
1. `CompositePostProcessor` routing:
- selected deterministic uses deterministic processor.
- selected apple uses apple processor only when available.
- selected qwen uses qwen processor only when ready.
2. Fallback behavior:
- apple unavailable -> deterministic fallback.
- qwen unavailable -> deterministic fallback.
- qwen inference error -> deterministic fallback.
3. Conservative cleanup contract:
- output does not introduce new semantic content for representative fixtures.
4. Settings persistence:
- backend selection survives app relaunch.

## Integration Tests
1. Dictation pipeline with selected backend captures:
- processed output,
- effective backend,
- warning presence when fallback occurs.
2. Qwen download lifecycle:
- manual download starts,
- progress updates,
- ready state unlocks Qwen backend path.

## UI Tests (lightweight)
1. Backend picker state reflects persisted selection.
2. Qwen download button/progress/retry visibility transitions across states.
3. Warning banner appears when deterministic fallback is active.

## Logging / Observability
- Add structured logs for:
- selected backend,
- effective backend,
- fallback reason,
- post-processing latency by backend.
- Keep existing timing log line and append backend fields.

## Rollout Strategy
1. Ship with default `Deterministic` to avoid unexpected behavior changes.
2. Expose Apple and Qwen as opt-in selections.
3. Gate Qwen usage on successful model download and runtime readiness.
4. Document storage and memory expectations in UI copy.

## Out of Scope
- Pronunciation learning/personal dictionary training.
- Cloud post-processing APIs.
- Multi-pass rewrite styles beyond conservative cleanup.
- Automatic backend arbitration heuristics.

## Assumptions and Defaults (Locked)
- No external dependency app (no Ollama).
- Qwen runtime is direct in-process for v1.
- Qwen default tier is 2B Q4_K_M.
- Qwen download is manual via UI button.
- Fallback from AI backend is deterministic only.
- Feature includes Apple backend and Qwen backend in same delivery.
- Backend behavior is conservative cleanup only.
