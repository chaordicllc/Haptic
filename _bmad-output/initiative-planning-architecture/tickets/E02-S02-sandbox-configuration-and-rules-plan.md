---
title: 'Sandbox Configuration and Rules'
type: feature
ticket: 'E02-S02-sandbox-configuration-and-rules'
created: '2026-12-17'
status: built
baseline_revision: 'd6ed9d36d337e5623dbd24cf2bfbb6db5f6a9d52b7df805cd7e576ea1516765c'
route: full
route_source: auto
risk: low
review: quick
review_source: pinned
lenses_ran: ["quick"]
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
- [x] `lib/haptic/sandbox/rules.ex` — Define `SandboxRules` struct, module attribute defaults, `validate/1`, `allowed_rules/0`
- [x] `lib/mix/tasks/haptic/config/sandbox.ex` — CLI task: parse `rule value` or no-arg (list), call config, output result
- [x] `lib/haptic/config.ex` — Add `persist_sandbox_rules/1` following existing AST-rewrite pattern
- [x] `lib/haptic/sandbox/manager.ex` — Read rules in `do_create`, add `:rules` to `sandbox_info`, include in `list()` output
- [x] `test/haptic/sandbox/rules_test.exs` — Unit tests for struct, defaults, validation, allowed_rules
- [x] `test/haptic/sandbox/manager_test.exs` — Integration: create sandbox verifies rules snapshot in list output, rule defaults when none configured

**Acceptance Criteria:**
- E02-REQ-02: WHEN `haptic.config.sandbox <rule> <value>` is run, the system shall validate and persist the rule.
- E02-REQ-02: WHEN an invalid rule name or value is provided, the system shall reject it with an actionable error.
- E02-REQ-02: WHEN `haptic.config.sandbox` is run without arguments, the system shall list all rules with current values.
- E02-REQ-02: WHEN a sandbox is created, the system shall snapshot the current rules into the sandbox info.
- OKR-1: WHEN a sandbox is created with rules applied, creation completes in <5s.

## Implementation Notes

The `haptic.config.mode` task and `Haptic.Config` persistence layer provide exact patterns to follow. The rules struct is a pure data module with no side effects. Manager integration is minimal — just snapshotting rules at create time.

## Review Triage Log

### Quick lens (2026-12-17)

| Finding | Verdict | Route | Evidence |
|---|---|---|---|
| 1. Header comment inconsistency | low | reject | Cosmetic, inherited pattern variation |
| 2. persist_sandbox_rules drops sandbox_base_dir | medium | patch | Fixed: don't filter sandbox_base_dir, let it flow through format_other_entries |
| 3. Stale default_mode on concurrent writes | low | defer | Pre-existing issue across all persist functions |
| 4. No validation in Config.put(:sandbox_rules) | low | reject | Mix task validates; low-risk API gap |
| 5. validate/1 doesn't check list/atom fields | medium | patch | Fixed: added check_is_list/3 for all three list fields |
| 6. tool_categories_requiring_pr stored as strings | medium | patch | Fixed: added :atom_list type and conversion in CLI parse_value/2 |
| 7. (withdrawn) | — | — | Reviewer withdrew |
| 8. (no finding) | — | — | Correct behavior confirmed |
| 9. Missing trailing newline | low | reject | Cosmetic, inherited from existing persist functions |
| 10. String.to_atom from user input | low | reject | Inherited from haptic.config.mode pattern; low risk in short-lived VM |
| 11. Disk recovery missing :rules | medium | patch | Fixed: added default Rules struct to disk-recovered info map |
| 12. Missing zero-value tests for 3 of 4 integer fields | low | accept | Test coverage gap, not a defect |
| 13. CLI persists partial list, loses prior rules | medium | patch | Fixed: persist full struct as keyword list (Map.to_list) |

## Verification

**Commands:**
- `mix test test/haptic/sandbox/rules_test.exs` — expected: all pass
- `mix test test/haptic/sandbox/` — expected: all pass (existing + new)
- `mix test` — expected: full suite green