---
title: 'Sandbox Configuration and Rules'
type: feature
ticket: 'E02-S02-sandbox-configuration-and-rules'
created: '2026-12-17'
status: draft
baseline_revision: ''
route: full
route_source: auto
risk: low
review: quick
review_source: auto
lenses_ran: []
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E02-REQ-02, INV-2, OKR-1

**Problem:** Sandbox creation has no configurable rules — thresholds for commits, file size, file count, and age are hardcoded. Rule configuration and validation are absent, preventing safe PR-style workflows.

**Approach:** Add a `SandboxRules` struct with defaults, a mix task `haptic.config.sandbox` for CLI configuration, and persist rules alongside sandbox info at creation time via `Haptic.Config`.

## Boundaries & Constraints

**Always:** INV-2 — Sandbox-modifying operations accumulating past configured thresholds (max_commits_per_pr, max_changeset_size_mb, max_file_count, max_age_minutes, tool_categories_requiring_pr) shall be submitted as pull requests for human review before integration. Changes below thresholds land directly without PR. The rules defined here are the thresholds S03 evaluates against.

**Never:** No rule inheritance from parent sandboxes (deferred to v2). No runtime rule changes without sandbox recreation. No git hook installation (deferred to S03).

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E02-REQ-02 | SET valid rule | `haptic.config.sandbox max_commits_per_pr 10` | Rule saved and persisted to config | N/A |
| E02-REQ-02 | SET invalid rule name | `haptic.config.sandbox bad_rule 10` | Error message listing valid rule names | Graceful error, no config change |
| E02-REQ-02 | SET invalid value type | `haptic.config.sandbox max_commits_per_pr abc` | Error message with expected type | Graceful error, no config change |
| E02-REQ-02 | SET negative threshold | `haptic.config.sandbox max_commits_per_pr -1` | Error: must be positive integer | Graceful error, no config change |
| E02-REQ-02 | GET all rules | `haptic.config.sandbox` (no args) | Lists all rules with current values and defaults | N/A |
| E02-REQ-02 | Sandbox created with rules | `Manager.create(id, repo)` | `sandbox_info` includes applied rules snapshot | Defaults applied when no rules configured |
| OKR-1 | Rule application overhead | Sandbox creation with rules applied | Creation completes in <5s | N/A |

</frozen-after-approval>

## Code Map

- `lib/haptic/sandbox/rules.ex` — New. `SandboxRules` struct with all 7 threshold fields, defaults, `validate/1`, and `allowed_rules/0` returning the list of valid rule names with types.
- `lib/mix/tasks/haptic/config/sandbox.ex` — New. Mix task `haptic.config.sandbox` following the exact pattern from `haptic.config.mode`. Parses `<rule> <value>` args, validates, persists via `Haptic.Config.put(:sandbox_rules, ...)`.
- `lib/haptic/config.ex` — Add `persist_sandbox_rules/1` following the existing `persist_default_mode/1` and `persist_sandbox_base_dir/1` AST-rewrite pattern.
- `lib/haptic/sandbox/manager.ex` — In `do_create`, read rules via `Haptic.Config.get(:sandbox_rules, []) |> SandboxRules.new()`, store in `sandbox_info`. Add `:rules` key to `@type sandbox_info`.
- `config/haptic.config.exs` — Updated by tool at runtime; starts with defaults if absent.
- `test/haptic/sandbox/rules_test.exs` — New. Tests for struct creation, defaults, validation.
- `test/haptic/sandbox/manager_test.exs` — Add integration tests for rules applied at creation time.

## Tasks & Acceptance

**Execution:**
- [ ] `lib/haptic/sandbox/rules.ex` — Define `SandboxRules` struct, module attribute defaults, `validate/1`, `allowed_rules/0`
- [ ] `lib/mix/tasks/haptic/config/sandbox.ex` — CLI task: parse `rule value` or no-arg (list), call config, output result
- [ ] `lib/haptic/config.ex` — Add `persist_sandbox_rules/1` following existing AST-rewrite pattern
- [ ] `lib/haptic/sandbox/manager.ex` — Read rules in `do_create`, add `:rules` to `sandbox_info`, include in `list()` output
- [ ] `test/haptic/sandbox/rules_test.exs` — Unit tests for struct, defaults, validation, allowed_rules
- [ ] `test/haptic/sandbox/manager_test.exs` — Integration: create sandbox verifies rules snapshot in list output, rule defaults when none configured

**Acceptance Criteria:**
- E02-REQ-02: WHEN `haptic.config.sandbox <rule> <value>` is run, the system shall validate and persist the rule.
- E02-REQ-02: WHEN an invalid rule name or value is provided, the system shall reject it with an actionable error.
- E02-REQ-02: WHEN `haptic.config.sandbox` is run without arguments, the system shall list all rules with current values.
- E02-REQ-02: WHEN a sandbox is created, the system shall snapshot the current rules into the sandbox info.
- OKR-1: WHEN a sandbox is created with rules applied, creation completes in <5s.

## Implementation Notes

The `haptic.config.mode` task and `Haptic.Config` persistence layer provide exact patterns to follow. The rules struct is a pure data module with no side effects. Manager integration is minimal — just snapshotting rules at create time.

## Verification

**Commands:**
- `mix test test/haptic/sandbox/rules_test.exs` — expected: all pass
- `mix test test/haptic/sandbox/` — expected: all pass (existing + new)
- `mix test` — expected: full suite green