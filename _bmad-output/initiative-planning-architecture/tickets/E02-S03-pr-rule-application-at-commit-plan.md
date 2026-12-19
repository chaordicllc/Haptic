---
title: 'PR Rule Application at Commit'
type: feature
ticket: 'E02-S03-pr-rule-application-at-commit'
created: '2026-12-17'
status: in-progress
baseline_revision: '5377ab1ee731e4bcc393a12f9fceba6060758510a642089268167858c146914b'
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

**Traces:** E02-REQ-03, INV-2, OKR-2

**Problem:** Sandbox commits have no PR rule evaluation — changesets bypass human review even when thresholds like max_commits_per_pr or max_changeset_size_mb are exceeded.

**Approach:** Add a `RuleEvaluator` that analyzes the sandbox worktree on demand: counts unpushed commits, measures the working-tree changeset (file count, total diff size), and checks sandbox age against configured thresholds. Produces a structured PR payload when a threshold is exceeded. Submission of the payload to a remote API is deferred to S05.

## Boundaries & Constraints

**Always:** INV-2 — Sandbox-modifying operations accumulating past configured thresholds shall be submitted as pull requests for human review before integration.

**Never:** No git hook installation (evaluation is on-demand, not on every write). No actual GitHub/GitLab API call — PR payload is produced for S05 to submit. No advanced PR templates (deferred to v2). The evaluator does not commit or push — it only analyzes.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E02-REQ-03 | ALL rules below thresholds | 2 files changed, 3KB diff, 2 commits, age 10min | `{:ok, :no_pr_needed}` | N/A |
| E02-REQ-03 | max_commits_per_pr exceeded | 6 unpushed commits | `{:pr_needed, %{reason: :max_commits_exceeded, ...}}` | Graceful error on git failure |
| E02-REQ-03 | max_file_count exceeded | 60 files in diff | `{:pr_needed, %{reason: :max_files_exceeded, ...}}` | Graceful error on git failure |
| E02-REQ-03 | max_changeset_size_mb exceeded | 15MB diff | `{:pr_needed, %{reason: :max_size_exceeded, ...}}` | Graceful error on git failure |
| E02-REQ-03 | max_age_minutes exceeded | Sandbox age > 60 min | `{:pr_needed, %{reason: :max_age_exceeded, ...}}` | N/A |
| E02-REQ-03 | Git command fails | Non-existent sandbox path | `{:error, message}` | Return error with context |
| E02-REQ-03 | No uncommitted changes or commits | Clean working tree, 0 unpushed commits | `{:ok, :no_pr_needed}` | N/A |
| OKR-2 | Rule evaluation performance | All checks run | Completes in <20ms | N/A |

</frozen-after-approval>

## Code Map

- `lib/haptic/sandbox/rule_evaluator.ex` — New. `evaluate/3` takes `(sandbox_path, sandbox_created_at, rules)`. Runs `git diff --stat HEAD` for changeset size, `git rev-list --count HEAD --not --remotes` for commit count. Parses output, checks against rules. Returns `:ok | :pr_needed | {:error, ...}`.
- `lib/haptic/sandbox/pr_creator.ex` — New. `build_payload/3` takes sandbox info (agent_id, path, branch), evaluation result, and rules. Returns structured PR metadata map with title, body, file list, diff summary, threshold info. Pure data transformation.
- `lib/haptic/sandbox/manager.ex` — Add `get_sandbox_info/1` public client function to retrieve sandbox info (including created_at, rules) for external callers.
- `lib/haptic/agent/supervisor.ex` — Add `handle_call(:evaluate_rules, ...)` that calls `RuleEvaluator.evaluate/3` then optionally `PRCreator.build_payload/3`. Provides an on-demand evaluation entry point.
- `test/haptic/sandbox/rule_evaluator_test.exs` — New. Tests using a real git repo with controlled commits and diffs.
- `test/haptic/sandbox/pr_creator_test.exs` — New. Tests for PR payload formatting with various threshold triggers.
- `test/haptic/agent/supervisor_test.exs` — Add test for `:evaluate_rules` handle_call.

## Tasks & Acceptance

**Execution:**
- [ ] `lib/haptic/sandbox/rule_evaluator.ex` — Implement `evaluate/3`: run git commands, parse output, check thresholds, return decision
- [ ] `lib/haptic/sandbox/pr_creator.ex` — Implement `build_payload/3`: format PR metadata from evaluation results
- [ ] `lib/haptic/sandbox/manager.ex` — Add `get_sandbox_info/1` to expose sandbox metadata for evaluator callers
- [ ] `lib/haptic/agent/supervisor.ex` — Add `:evaluate_rules` handle_call, wired to evaluator and PR creator
- [ ] `test/haptic/sandbox/rule_evaluator_test.exs` — Unit tests with controlled git repos
- [ ] `test/haptic/sandbox/pr_creator_test.exs` — Unit tests for PR payload formatting
- [ ] `test/haptic/agent/supervisor_test.exs` — Integration test for evaluate_rules call

**Acceptance Criteria:**
- E02-REQ-03: WHEN `evaluate_rules` is called, the system shall count unpushed commits, measure the working-tree changeset, and check sandbox age against configured thresholds.
- E02-REQ-03: WHEN any threshold is exceeded, the system shall produce a PR payload with agent ID, file list, diff summary, and the triggering threshold reason.
- E02-REQ-03: WHEN all thresholds are below limits, the system shall return `:ok` with no side effects.
- OKR-2: WHEN rule evaluation runs, it shall complete in <20ms on a typical changeset.

## Implementation Notes

Three git operations are used:
- `git diff --stat HEAD` — parse last line for file count and size (e.g. "10 files changed, 200 insertions(+), 50 deletions(-)")
- `git rev-list --count HEAD --not --remotes` — count commits not pushed to any remote
- Age is computed as `current_time - sandbox_created_at` (no git query needed)

The evaluator checks thresholds in order: commits, age, size, file count — and returns the first exceeded. This avoids running unnecessary git commands when an earlier threshold already triggers PR creation.

## Verification

**Commands:**
- `mix test test/haptic/sandbox/rule_evaluator_test.exs` — expected: all pass
- `mix test test/haptic/sandbox/pr_creator_test.exs` — expected: all pass
- `mix test test/haptic/sandbox/` — expected: all pass
- `mix test` — expected: full suite green