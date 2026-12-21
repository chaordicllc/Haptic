---
title: 'Bash Tool'
type: feature
ticket: '2'
created: '2026-12-20'
status: built
baseline_revision: 'ddb3fd9046ab38f6d7c9f3cb47caf334d3711ed5ffef6c0757e441a9c0580dba'
route: 'oneshot'
route_source: 'auto'
risk: 'medium'
review: ''
review_source: ''
lenses_ran: []
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** MVP-REQ-04, INV-MVP-1, OKR-MVP-1

**Problem:** The agent can request `[tool: bash]` commands but the stub returns "not available". Agents need real bash execution to run builds, tests, git, and shell commands.

**Approach:** Wire bash tool execution through the Supervisor: execute via `System.cmd/3`, capture stdout/stderr, return to the agent loop. Replace the Session stub with a real supervisor dispatch. Add CLI timeout configuration.

</frozen-after-approval>

## Implementation Notes

Oneshot: straightforward wire-through. Supervisor gets a new `handle_call({:execute_tool, {:bash, command}})`, Session routes `{:bash, command}` to `Supervisor.execute_tool/2` instead of the stub.

## Verification

**Commands:**
- `mix compile --warnings-as-errors` — expected: clean compilation
- `mix test` — expected: all tests pass