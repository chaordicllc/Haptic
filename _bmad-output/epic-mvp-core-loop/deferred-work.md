## Open bugs

- **S8 — System prompt not treated as system instruction:** Ollama uses `/api/generate` (flat prompt). The model never sees the system prompt as a system instruction, so it ignores the agent persona and tool protocol. Fix: switch to `/api/chat` with role-based messages. Filed as ticket 8 (`bug-system-prompt-not-treated-as-system-instruction-by-ollama.md`).

## Completed design changes from testing

- **Stream timeout redesign (2026-12-20):** 493858f — Mode-aware stream timeout. Autonomous: `:infinity`. Interactive: configurable via `:stream_timeout` (default 120s, was 30s).

## Superseded stories

- **S11 — Protocol simplification and harness enforcement:** Superseded by S12 (Native Ollama tool calling). S11 aimed to simplify XML tags and add harness enforcement. S12 replaces the entire XML protocol with Ollama's native `tools` parameter — no custom protocol to simplify, no GBNF grammars or stop sequences needed.

## Corrected design errors

- **S1 used flat /api/generate endpoint (2026-12-20):** The system prompt was prepended as dead text to a flat prompt via Ollama's `/api/generate`. The model never saw it as a system instruction. Corrected by S8 which replaces all usage with `/api/chat` and proper role-based messages.

- **S1 chose custom XML tag protocol over native Ollama tool calling (2026-12-28):** S1's tool protocol used `[tool: bash]...[/tool]` tags assuming Ollama models wouldn't support structured output. Ollama has supported native function-calling tools since July 2024. Models like Qwen3, Llama 3.1, Mistral are fine-tuned for this JSON protocol. Custom tags required models to learn ad-hoc syntax no model was trained for. Corrected by S12 which adopts the native `tools` parameter, `tool_calls` response, and `tool` role.

## Deferred from: code review of quick-review-prompt (2026-12-20)

- F11 — Mode gate coupled to Supervisor state shape. Filed as ticket 7 (`story-mode-api-decoupling.md`), built and committed.