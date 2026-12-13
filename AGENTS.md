<!-- bmad:context -->
<!-- Verified 2026-12-06 against 1f68cf9. Managed by bmad-project-context; edits inside this block are replaced on refresh. Keep anything you want preserved outside the markers. -->

## Haptic

**Haptic** is an open-source Elixir/BEAM-based agentic AI harness built for veteran software engineers who believe the human should be in full control, but that AI can help us enormously.

**Tech stack:** Elixir & Erlang/OTP, Ollama (local inference), LiteLLM (external models), Burrito (zero-dependency native binaries). Uses GenServer state machines for agent loops, process-based message passing for live token streaming, and Task.Supervisor for parallel tool execution.

**Development methodology:** BMad (Business Method as Data) - AI-assisted planning, design, build, review, and release workflows.

**Key capabilities:**
- Dual-path inference: Local Ollama for fast tasks, LiteLLM for heavy reasoning
- Hardware-aware local execution with model swapping and VRAM inspection
- Zero-setup portability via Burrito single-binary distribution
- Human-in-control with AI assistance

**Output:** Planning artifacts live in `_bmad-output/`.

## Policy

- Never commit directly; use PRs with approval.
- Changes to `AGENTS.md` must be reviewed and approved by the team.

## Model Licensing Policy

**Only open-weight models with favorable licenses may be used.** All contributors must:

1. Use open-weight models with permissive licenses (Apache 2.0, MIT, GPL with exception, etc.)
2. Document which models were used in the PR description
3. Confirm all models are open-weight and have favorable licenses
4. Prefer models from Hugging Face Hub with verified licenses

**PRs without model documentation will not be accepted.** I am primarily using Qwen models (e.g., Qwen3, Qwen2.5) for local inference via Ollama.

Rejected: Proprietary weights, non-commercial use restrictions, CC-NC licenses.

## Where things are

- Agent instructions: `AGENTS.md`
- BMad config: `_bmad/`
- Planning/output folder: `_bmad-output/`
- BMad scripts: `_bmad/scripts/`

## Running and verifying

- Install dependencies: `uv sync` (if using uv) or `npm install`
- Run BMad commands: `uv run bmad-* <args>` (skills prefixed with `bmad-`)

### Version control

- Never commit directly; always create a PR with at least one approval.
- Commit messages should be concise and follow conventional commits format.
- Branches should be named descriptively (e.g., `feature/`, `fix/`, `refactor/`).

## Conventions that differ from defaults

- BMad skills live in `.agents/skills/`, not node_modules
- Use `uv run` for BMad scripts to ensure correct Python environment

## Known pitfalls

- `AGENTS.md` is managed automatically; edits inside the markers will be replaced on refresh
- Keep any custom instructions outside the `<!-- bmad:context -->` block

<!-- /bmad:context -->
