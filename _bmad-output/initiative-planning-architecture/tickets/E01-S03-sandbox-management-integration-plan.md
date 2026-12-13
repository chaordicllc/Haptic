---
title: 'E01-S03: Sandbox Management Integration'
type: feature
ticket: '3'
created: '2026-12-13'
status: ready-for-dev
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
  - '_bmad-output/initiative-planning-architecture/tickets/E02-S01-git-worktree-sandbox-management.md'
  - '_bmad-output/initiative-planning-architecture/tickets/E06-S04-sandbox-boundary-enforcement.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E01-REQ-03, OKR-2, INV-1, INV-3

**Problem:** Haptic v1 agents need isolated sandboxed environments to execute safely. Without sandbox management, agents could modify files outside their intended workspace, compromising system security and data integrity. Current implementation has placeholder boundary checking but lacks actual git worktree-based sandbox creation and enforcement.

**Approach:** Integrate the Agent Supervisor with a sandbox management system that uses git worktrees for isolation. Add path validation before filesystem operations, immediate violation reporting with full context, and enforce boundaries at the supervisor level. Sandbox rule evaluation must complete in <50ms per operation for passable performance (OKR-2).

## Boundaries & Constraints

**Always:**
- INV-1 — Human Control: The agent shall always respect execution mode boundaries and escalate to human review on sandbox violations
- INV-3 — Sandbox Isolation: All agent operations shall occur within the sandbox workspace directory, with path validation before any filesystem access

**Never:**
- Multi-initiative sandbox sharing (deferred to v2 sandbox epic)
- Direct file system access outside sandbox (handled by E06-S04 boundary enforcement)
- Sandbox creation without git worktree (E02-S01 defines this pattern)

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E01-REQ-03 | Happy path: sandbox creation | Agent supervisor starts with sandbox config | Git worktree initialized at sandbox path, isolated working directory | Fail fast if git worktree add fails |
| E01-REQ-03 | Happy path: file read within sandbox | Path resolves within sandbox boundary | File read succeeds, returns content | Standard File.read errors |
| E01-REQ-03 | Happy path: file write within sandbox | Path resolves within sandbox boundary | File write succeeds | Standard File.write errors |
| E01-REQ-03 | Violation: file read outside sandbox | Path escapes sandbox boundary | Stop supervisor, request human review with violation context | Use Haptic.Error with :sandbox_violation type |
| E01-REQ-03 | Violation: file write outside sandbox | Path escapes sandbox boundary | Stop supervisor, request human review with violation context | Use Haptic.Error with :sandbox_violation type |
| E01-REQ-03 | Violation: tool execution with path outside sandbox | Tool receives path outside sandbox | Reject tool call before execution, return error | Use Haptic.Error with :sandbox_violation type |
| OKR-2 | Performance: boundary check | Path validation on file operation | Check completes in <50ms (passable), <10ms (good) | Measure with :timer.tc/1 |
| INV-3 | Sandbox isolation | Agent operates within sandbox workspace | No access to parent directories or other sandboxes | Path validation rejects escapes |

</frozen-after-approval>

## Code Map

- `lib/haptic/config.ex` -- Add `:sandbox_base_dir` config key and `get/2`, `put/2` overloads
- `lib/haptic/agent/supervisor.ex` -- Integrate sandbox validation before file operations, use git worktree for sandbox creation
- `lib/haptic/sandbox/manager.ex` -- New module for sandbox management (git worktree creation, path validation)
- `lib/haptic/sandbox/path_validator.ex` -- New module for path validation against sandbox boundaries
- `test/haptic/agent/sandbox_test.exs` -- Integration tests for sandbox boundary enforcement
- `test/haptic/sandbox/manager_test.exs` -- Sandbox manager tests including git worktree operations

## Tasks & Acceptance

**Execution:**
- [ ] `lib/haptic/config.ex` -- Add `:sandbox_base_dir` config key and `get/2`, `put/2` overloads -- Enables sandbox directory configuration
- [ ] `lib/haptic/sandbox/manager.ex` -- New sandbox manager module with git worktree operations -- Provides `create/2`, `get_path/1`, `delete/1`, `valid_path?/2` functions
- [ ] `lib/haptic/sandbox/path_validator.ex` -- New path validator module for boundary checking -- Provides `valid_within_sandbox?/2` function with path canonicalization
- [ ] `lib/haptic/agent/supervisor.ex` -- Integrate sandbox validation before file operations -- Add path validation, sandbox_path to state, git worktree creation in `start_link/1`

**Acceptance Criteria:**
- E01-REQ-03: WHEN the agent supervisor starts, the sandbox shall be created via git worktree with isolated working directory
- E01-REQ-03: WHEN a file read operation is performed within the sandbox boundary, the operation shall succeed
- E01-REQ-03: WHEN a file write operation is performed within the sandbox boundary, the operation shall succeed
- E01-REQ-03: WHEN a file read operation is attempted outside the sandbox boundary, the supervisor shall stop and request human review with full violation context
- E01-REQ-03: WHEN a file write operation is attempted outside the sandbox boundary, the supervisor shall stop and request human review with full violation context
- E01-REQ-03: WHEN a tool execution includes a path outside the sandbox boundary, the call shall be rejected before execution with error message
- OKR-2: WHEN path validation is performed on a file operation, the check shall complete in <50ms (passable)
- INV-3: WHEN the agent operates within its sandbox workspace, no access shall be granted to parent directories or other sandboxes

## Implementation Notes

## Plan Change Log

## Review Triage Log

## Design Notes

### Sandbox Manager Design

The sandbox manager uses git worktree for isolation:

```elixir
defmodule Haptic.Sandbox.Manager do
  def create(agent_id, repo_url) do
    # git worktree add <path> <repo_url>
    # Branch naming: haptic/agent-{agent_id}-{timestamp}
  end

  def get_path(agent_id) do
    # Return sandbox working directory path
  end

  def delete(agent_id) do
    # git worktree remove <path>
  end

  def valid_path?(path, sandbox_path) do
    # Path validation with canonicalization
  end
end
```

### Path Validation Design

Path validation checks if operation path is within sandbox boundary:

```elixir
defmodule Haptic.Sandbox.PathValidator do
  def valid_within_sandbox?(path, sandbox_path) do
    # Normalize sandbox path
    sandbox_path = do_normalize(sandbox_path)
    # Expand path relative to sandbox and check it's within
    expanded = Path.expand(path, sandbox_path)
    String.starts_with?(expanded, sandbox_path <> "/") or expanded == sandbox_path
  end
end
```

### Violation Reporting Design

Violations are reported with full context via Haptic.Error:

```elixir
%Haptic.Error{
  type: :sandbox_violation,
  message: "Sandbox boundary violation detected. Human review required.",
  metadata: %{
    operation: :read,
    path: "/outside/sandbox/file.txt",
    sandbox_boundary: "/sandbox/agent-123",
    timestamp: NaiveDateTime.utc_now()
  }
}
```

### Integration with Agent Supervisor

Supervisor validates paths before operations:

```elixir
def handle_call({:read_file, path}, _from, state) do
  case Haptic.Sandbox.PathValidator.valid_within_sandbox?(path, state.sandbox_path) do
    true ->
      case File.read(path) do
        {:ok, content} -> {:reply, {:ok, content}, state}
        {:error, reason} -> {:reply, {:error, reason}, state}
      end
    false ->
      {:stop, {:shutdown, :violation}, state}
  end
end
```

## Verification

**Commands:**
- `mix test test/haptic/agent/sandbox_test.exs` -- expected: Integration tests for sandbox boundary enforcement pass
- `mix test test/haptic/sandbox/manager_test.exs` -- expected: Sandbox manager tests pass including git worktree operations
- `mix compile --warnings-as-errors` -- expected: No compiler warnings or errors
- `ls -la /tmp/haptic-sandbox-*` -- expected: Sandbox directories created with git worktree structure

**Manual checks:**
- Verify git worktree creation in temp directory
- Verify path validation rejects paths escaping sandbox
- Verify supervisor stops on boundary violation
- Verify violation context includes operation type, path, boundary, actual path