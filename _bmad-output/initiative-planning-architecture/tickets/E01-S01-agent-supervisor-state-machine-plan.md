---
title: 'E01-S01: Agent Supervisor State Machine'
type: feature
ticket: '1'
created: '2026-12-13'
status: in-progress
baseline_revision: 'main@HEAD'
route: full
route_source: auto
risk: medium
review: thorough
review_source: auto
lenses_ran: []
review_loop_iteration: 0
context:
  - '_bmad-output/initiative-planning-architecture/arch-spine-system-architecture.md'
  - '_bmad-output/initiative-planning-architecture/tickets/E01-S02-execution-mode-configuration.md'
  - '_bmad-output/initiative-planning-architecture/tickets/E01-S04-visual-state-exposure.md'
---

## Intent

**Traces:** E01-REQ-01, OKR-1, INV-1, INV-2

**Problem:** Haptic v1 requires a central coordinator that manages agent execution modes (Babysit, Delegate, Autonomous) while maintaining state transparency for human oversight. Without this, agents cannot dynamically switch modes or expose their state for visualization.

**Approach:** Implement the Agent Supervisor as a GenServer finite state machine (FSM) that tracks the current execution mode, handles mode transitions via configuration updates, and provides state exposure endpoints for the memory subsystem.

## Boundaries & Constraints

**Always:**
- INV-1 — Human Control: The agent shall always respect execution mode boundaries and escalate to human review on sandbox violations
- INV-2 — State Transparency: The agent shall expose its current state, goals, and decision tree for real-time visual monitoring

**Never:**
- Multi-agent coordination (deferred to v2 agents epic)
- State persistence beyond crash recovery (handled by E04-S04)

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E01-REQ-01 | Happy path: agent starts | Configuration with mode=:delegate | GenServer starts with state `%{mode: :delegate, state: :idle}` | Fail fast if mode invalid |
| E01-REQ-01 | Mode transition | Configuration update sets mode=:babysit | GenServer state updates to `%{mode: :babysit}` without restart | Reject if invalid mode, log warning |
| INV-1 | Boundary violation detected | Sandbox rule violation during execution | Stop agent and request human review with context | Use Haptic.Error struct |
| OKR-1 | Performance: start time | First message to supervisor | Agent ready within 1s (passable: <1s, good: 500ms, excellent: 300ms) | Measure with :timer.tc/1 |
| INV-2 | State exposure | Request current state | Return `%{mode, state, goals, decision_tree}` | Provide default empty structures |

## Code Map

- `lib/haptic/agent/supervisor.ex` -- Main Agent Supervisor GenServer FSM implementation
- `lib/haptic/agent/modes.ex` -- Execution mode types and validation (Babysit, Delegate, Autonomous)
- `lib/haptic/agent/state.ex` -- Agent state struct and manipulation functions
- `lib/haptic/agent/sandbox_bridge.ex` -- Bridge to sandbox manager for violation reporting
- `test/haptic/agent/supervisor_test.exs` -- GenServer FSM tests including mode transitions
- `test/haptic/agent/state_test.exs` -- State struct and manipulation tests

## Tasks & Acceptance

**Execution:**
- [ ] `lib/haptic/agent/modes.ex` -- Define execution mode types and validation -- Mode module provides `validate/1` that returns `{:ok, mode}` or `{:error, reason}`
- [ ] `lib/haptic/agent/state.ex` -- Define Agent state struct with mode, state, goals, decision_tree fields -- State struct provides `new/1` and `update/2` functions
- [ ] `lib/haptic/agent/supervisor.ex` -- Implement Agent Supervisor as GenServer FSM -- GenServer handles init, handle_call, handle_cast for state transitions
- [ ] `lib/haptic/agent/sandbox_bridge.ex` -- Bridge to sandbox manager for boundary violation reporting -- Reports violations via sandbox manager with full context

**Acceptance Criteria:**
- E01-REQ-01: WHEN the agent starts with configuration `mode=:delegate`, the supervisor shall initialize with state `%{mode: :delegate, state: :idle, goals: [], decision_tree: []}`
- E01-REQ-01: WHEN configuration updates to `mode=:babysit`, the supervisor shall update its state to `%{mode: :babysit}` without restart
- E01-REQ-01: WHEN configuration updates to `mode=:autonomous`, the supervisor shall update its state to `%{mode: :autonomous}` without restart
- E01-REQ-01: WHEN an invalid mode is provided, the supervisor shall return `{:error, :invalid_mode}` and reject the update
- INV-1: WHEN a sandbox boundary violation is detected, the supervisor shall stop and request human review with context via sandbox manager
- INV-2: WHEN a state request is received, the supervisor shall return `%{mode, state, goals, decision_tree}` for visualization
- OKR-1: WHEN measured, the agent shall start within 1 second (passable: <1s, good: 500ms, excellent: 300ms)

## Implementation Notes

## Plan Change Log

## Review Triage Log

## Design Notes

### GenServer FSM Design

The Agent Supervisor uses a GenServer with explicit state tracking:

```elixir
defmodule Haptic.Agent.Supervisor do
  use GenServer

  @type state :: %{mode: mode(), state: atom(), goals: list(), decision_tree: list()}
  @type mode :: :babysit | :delegate | :autonomous

  def init(config) do
    mode = validate_mode(config[:mode])
    {:ok, %{mode: mode, state: :idle, goals: [], decision_tree: []}}
  end

  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  def handle_call({:update_mode, new_mode}, _from, state) do
    case validate_mode(new_mode) do
      {:ok, mode} -> {:reply, :ok, %{state | mode: mode}}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  def handle_cast({:report_violation, context}, state) do
    # Report to sandbox manager, stop, request human review
    {:stop, {:shutdown, :violation}, state}
  end
end
```

### Mode Validation

Modes are validated at configuration time and runtime:

```elixir
def validate_mode(mode) when mode in [:babysit, :delegate, :autonomous], do: {:ok, mode}
def validate_mode(_), do: {:error, :invalid_mode}
```

### State Exposure

The state is exposed via a simple struct that the memory subsystem can serialize:

```elixir
%{
  mode: :delegate,
  state: :idle,
  goals: [%{id: "goal-1", description: "Implement feature X"}],
  decision_tree: [
    %{id: "dec-1", timestamp: ~N[2026-12-13 10:00:00], input: "...", action: "...", outcome: "..."}
  ]
}
```

## Verification

**Commands:**
- `mix test test/haptic/agent/supervisor_test.exs` -- expected: All GenServer FSM tests pass including mode transitions
- `mix test test/haptic/agent/state_test.exs` -- expected: State struct manipulation tests pass
- `mix compile --warnings-as-errors` -- expected: No compiler warnings or errors

**Manual checks:**
- Verify GenServer starts with correct initial state
- Verify mode transitions update state without restart
- Verify invalid modes are rejected with proper error messages
