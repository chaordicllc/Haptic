## Open bugs

- **S8 — System prompt not treated as system instruction:** Ollama uses `/api/generate` (flat prompt). The model never sees the system prompt as a system instruction, so it ignores the agent persona and tool protocol. Fix: switch to `/api/chat` with role-based messages. Filed as ticket 8 (`bug-system-prompt-not-treated-as-system-instruction-by-ollama.md`).

## Completed design changes from testing

- **Stream timeout redesign (2026-12-20):** 493858f — Mode-aware stream timeout. Autonomous: `:infinity`. Interactive: configurable via `:stream_timeout` (default 120s, was 30s).

## Corrected design errors

- **S1 used flat /api/generate endpoint (2026-12-20):** The system prompt was prepended as dead text to a flat prompt via Ollama's `/api/generate`. The model never saw it as a system instruction. Corrected by S8 which replaces all usage with `/api/chat` and proper role-based messages.

## Deferred from: code review of quick-review-prompt (2026-12-20)

- F11 — Mode gate coupled to Supervisor state shape. Filed as ticket 7 (`story-mode-api-decoupling.md`), built and committed.