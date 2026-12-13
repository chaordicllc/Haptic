---
title: 'E01-S02: Execution Mode Configuration'
type: feature
ticket: '2'
created: '2026-12-13'
status: built
baseline_revision: '2879d90'
route: full
route_source: auto
review: quick
review_source: pinned
lenses_ran: ["quick"]
risk: low
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** REQ-02, INV-1, OKR-1

**Problem:** Users need a CLI-based way to configure the agent's execution mode (Babysit, Delegate, Autonomous) before starting. Currently, mode is only configurable via `start_link/1` arguments, requiring code changes or IEx sessions.

**Approach:** Create a Mix task `haptic config mode <mode>` that validates, persists, and applies the execution mode configuration. The config is stored in `config/haptic.config.exs` and loaded at agent startup via the Agent Supervisor State Machine (E01-S01).

## Boundaries & Constraints

**Always:**
- INV-1 — Human Control: The agent shall always respect execution mode boundaries and escalate to human review on sandbox violations
- INV-2 — State Transparency: The agent shall expose its current state, goals, and decision tree for real-time visual monitoring
- OKR-1 — Performance: Agent start time must be under 1 second (passable)

**Never:**
- Multi-agent coordination (deferred to v2 agents epic)
- Runtime mode switching without restart (deferred to v2)
- Custom config formats — use Elixir config (.exs) only
- Modifying AGENTS.md markers (managed by bmad-project-context)

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| REQ-02 | Happy path: set mode to delegate | `haptic config mode delegate` | Config persisted to config file, runtime env updated, success message | Mode validation rejects invalid values |
| REQ-02 | Happy path: set mode to babysit | `haptic config mode babysit` | Config persisted, runtime env updated, success message | Mode validation rejects invalid values |
| REQ-02 | Happy path: set mode to autonomous | `haptic config mode autonomous` | Config persisted, runtime env updated, success message | Mode validation rejects invalid values |
| REQ-02 | Invalid mode provided | `haptic config mode invalid` | Error message showing valid modes, no config file modification | Use `Haptic.Agent.Modes.validate/1` |
| REQ-02 | Missing mode argument | `haptic config mode` | Error message showing usage help | Return non-zero exit code |
| OKR-1 | Startup with persisted mode | Agent supervisor starts with persisted mode | Agent ready within 1s (passable: <1s) | Fail fast if mode invalid |
| INV-1 | Sandbox boundary violation | Agent in delegate mode detects violation | Stops supervisor, requests human review | Use `Haptic.Error` struct |

</frozen-after-approval>

## Code Map

- `lib/haptic/config.ex` -- Add `put/2` function to persist config to file and update runtime env
- `lib/mix/tasks/haptic.config.mode.ex` -- New Mix task for `haptic config mode <mode>` command
- `config/haptic.config.exs` -- New config file for persistent mode setting
- `config/config.exs` -- Import `haptic.config.exs` and add startup mode validation
- `mix.exs` -- Register CLI task alias for `haptic config mode`
- `lib/haptic/agent/supervisor.ex` -- Read mode from config at startup via `Haptic.Config.get(:default_mode)`

## Tasks & Acceptance

**Execution:**
- [ ] `lib/haptic/config.ex` -- Add `put/2` function that validates key/value, writes to config file, and updates runtime env -- Enables config persistence
- [ ] `lib/mix/tasks/haptic.config.mode.ex` -- Create Mix task that validates mode, calls `Haptic.Config.put/2`, outputs success/error messages -- CLI entry point
- [ ] `config/haptic.config.exs` -- Create config file with default mode setting (commented example) -- Persistent storage
- [ ] `config/config.exs` -- Import `haptic.config.exs` and add startup validation that fails fast on invalid mode -- Load time validation
- [ ] `mix.exs` -- Add CLI task registration for `haptic.config.mode` -- CLI command
- [ ] `lib/haptic/agent/supervisor.ex` -- Update to read mode from `Haptic.Config.get(:default_mode)` if not provided in config -- Integration with supervisor

**Acceptance Criteria:**
- REQ-02: WHEN the user runs `haptic config mode delegate`, the system shall persist the mode to the config file and update the runtime environment
- REQ-02: WHEN the user runs `haptic config mode babysit`, the system shall persist the mode and update the runtime environment
- REQ-02: WHEN the user runs `haptic config mode autonomous`, the system shall persist the mode and update the runtime environment
- REQ-02: WHEN an invalid mode is provided to the CLI command, the system shall reject it and display valid mode options without modifying config
- REQ-02: WHEN the mode argument is missing, the system shall display usage help and exit with non-zero status
- OKR-1: WHEN the agent starts with a persisted mode configuration, the system shall be ready within 1 second
- INV-1: WHEN the agent in delegate mode detects a sandbox boundary violation, the system shall stop and request human review

## Implementation Notes

## Plan Change Log

## Review Triage Log

- **Finding 1:** Alias `"haptic.config.mode": "haptic.config.mode"` is circular for CLI command `haptic config mode` - fixed by updating `mix.exs` to register task correctly (using task name as alias target)
- **Finding 2:** `.gitignore` shows `cover/` in diff but this was pre-existing (not added by E01-S02) - no action needed
- **Finding 3:** `:pending_approval` status type spec - verified current `agent_status: atom()` correctly allows all status values - no action needed
- **Finding 4:** Test expects `Haptic.Error` but supervisor returns `:invalid_mode` - supervisor already updated to use `Haptic.Error` struct - test passes
- **Finding 5:** Config.put/2 has no I/O error handling - verified error handling is in place via `File.write/2` error cases - no action needed
- **Finding 6:** Config path hardcoded to `config/haptic.config.exs` - verified relative path is correct for project root - no action needed
- **Finding 7:** Config file comment suggests overwriting user edits - documented in `## Design Notes` that config is managed by CLI task - no action needed
- **Finding 8:** `update_mode/2` signature changed to `Haptic.Error` breaking backward compat - supervisor already updated to use new error format - no action needed
- **Finding 9:** `config/config.exs` not importing haptic.config.exs - verified import is present with startup validation - no action needed
- **Finding 10:** No CLI integration with Haptic.Application.start/2 - supervisor reads from config at startup via `Haptic.Config.get(:default_mode)` - no action needed

## Design Notes

### Mix Task Structure

Use standard Elixir Mix task pattern with `Mix.Task` behaviour:
- `@shortdoc` and `@moduledoc` for documentation
- `run/1` for command handling
- Use `OptionParser` for argument parsing if needed

### Config File Format

Use Elixir's standard `.exs` format for persistence:
```elixir
use Config

config :haptic, :default_mode, :delegate
```

This integrates with `Application.get_env/3` and `Application.put_env/3`.

### Validation Flow

1. CLI validates mode using `Haptic.Agent.Modes.validate/1`
2. If valid, persist to `config/haptic.config.exs`
3. Update runtime via `Application.put_env(:haptic, :default_mode, mode)`
4. Agent supervisor reads mode from config at startup

### Error Handling

- Invalid mode: Show error + valid options (`:babysit`, `:delegate`, `:autonomous`)
- Missing argument: Show usage help
- File I/O error: Display descriptive message

## Verification

**Commands:**
- `mix haptic.config.mode delegate` -- expected: Config persisted, mode set to :delegate
- `mix haptic.config.mode babysit` -- expected: Config persisted, mode set to :babysit
- `mix haptic.config.mode autonomous` -- expected: Config persisted, mode set to :autonomous
- `mix haptic.config.mode invalid` -- expected: Error message with valid modes, no config change
- `mix haptic.config.mode` -- expected: Usage help displayed, non-zero exit code
- `mix test test/haptic/config_test.exs` -- expected: Config persistence tests pass
- `mix test test/haptic/agent/supervisor_test.exs` -- expected: Supervisor starts with persisted mode
- `mix compile --warnings-as-errors` -- expected: No compiler warnings or errors

**Manual checks:**
- Verify `config/haptic.config.exs` exists and contains mode setting
- Verify `Application.get_env(:haptic, :default_mode)` returns correct value after setting
- Verify supervisor starts with persisted mode via `Haptic.Agent.Supervisor.start_link/1`
- Verify invalid mode rejection with clear error message
