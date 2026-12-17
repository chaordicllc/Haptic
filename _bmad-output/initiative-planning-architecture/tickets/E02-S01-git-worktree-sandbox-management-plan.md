---
title: 'Git Worktree Sandbox Management'
type: feature
ticket: 'E02-S01-git-worktree-sandbox-management'
created: '2026-12-16'
status: in-progress
baseline_revision: 'fd267432124b435bc48ea1366c96bd6bb49ed37a680d29f720e46a5fe6c07f4c'
route: oneshot
route_source: auto
risk: medium
review: ''
review_source: ''
lenses_ran: []
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E02-REQ-01, INV-1, OKR-1

**Problem:** Sandbox creation works as a module but lacks process state (active sandbox tracking, lifecycle supervision) and remote repository authentication support.

**Approach:** Convert `Haptic.Sandbox.Manager` from a stateless module to a named GenServer that tracks active sandboxes in state, adds remote repo auth (SSH keys / PAT), and registers with the application supervisor for lifecycle management.

</frozen-after-approval>

## Code Map

- `lib/haptic/sandbox/manager.ex` -- Convert to GenServer: add `start_link/1`, `init/1`, `handle_call` for create/delete/list/get, keep existing git logic as private helpers
- `lib/haptic/application.ex` -- Add `Haptic.Sandbox.Manager` as a supervised child
- `lib/haptic/sandbox/remote_auth.ex` -- New module for remote authentication (SSH key discovery, PAT header construction, remote URL parsing)
- `lib/haptic/config.ex` -- Add `:sandbox_remote_url` config key
- `test/haptic/sandbox/manager_test.exs` -- Update tests for GenServer API; add remote auth tests
- `test/haptic/sandbox/remote_auth_test.exs` -- New test file for remote auth logic

## Implementation Notes

Oneshot because the existing module already does the heavy git lifting. Changes are a thin GenServer wrapper, supervision wiring, and a focused remote-auth module.

## Verification

**Commands:**
- `mix test test/haptic/sandbox/` -- expected: all tests pass
- `mix test` -- expected: full suite green (353 baseline)

## Code Review

### 2026-12-16
**Code review complete.** 2 decision-needed, 5 patch, 0 defer, 11 rejected.

- [x] [Review][Decision] F1: RemoteAuth not wired into sandbox creation — Resolved: removed unused RemoteAuth module and tests. Acknowledged as future scope.

- [x] [Review][Decision] F7: `extract_timestamp/1` broken for agent IDs with hyphens — Resolved: changed path delimiter from single `-` to double `--` between agent_id and timestamp. Added `sanitize_agent_id/1` to strip dangerous characters.

- [x] [Review][Patch] F2: `@spec get_path/1` return type mismatch [`lib/haptic/sandbox/manager.ex:139`]
- [x] [Review][Patch] F3: `do_delete` swapped from `prune` then `remove` to `remove` then `prune` [`lib/haptic/sandbox/manager.ex:261-275`]
- [x] [Review][Patch] F4: `add_pat_to_url/2` — Moot (RemoteAuth removed per F1 resolution)
- [x] [Review][Patch] F5: `agent_id` sanitized before path interpolation via `sanitize_agent_id/1` [`lib/haptic/sandbox/manager.ex:295-297`]
- [x] [Review][Patch] F6: "Disk recovery" test now stops and restarts GenServer to exercise `find_sandbox_on_disk` [`test/haptic/sandbox/manager_test.exs:194-224`]

**Rejected:**
- R4 (plan-code gap), R6 (`~w(../)` produces `["../"]` — verified correct), R7/R19 (standard GenServer pattern), R8/R20 (git prevents duplicates), R10/R22/R24 (serialized calls, `:infinity` standard), R11/R23 (intentional simplicity), R13/R25 (standard guard clause), R15/R27 (trusted config values), R32 (commit message fine), R33 (tests pass — GenServer available via application start), R36 (plan-code gap), R40 (valuable additions beyond scope)