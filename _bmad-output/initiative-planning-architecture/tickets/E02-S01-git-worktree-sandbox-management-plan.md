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