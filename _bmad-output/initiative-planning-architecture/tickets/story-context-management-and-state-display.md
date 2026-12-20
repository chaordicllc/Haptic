---
status: built
id: 37
type: story
title: Context Management and State Display
parent: epic-agent-cli-session
covers: ["REQ-05", "REQ-06", "REQ-08"]
okrs: ["OKR-3"]
invariants: ["INV-2", "INV-3"]
after: [36]
hitl: false
risk: low
---

# S3: Context Management and State Display

## Description

The session manages conversation context (trimming at 4096 characters, `/clear`) and displays agent state on demand (`/state` shows mode, sandbox path, decision tree). The supervisor records each processing step in the decision tree so the user can inspect the agent's reasoning.

## Acceptance Criteria

- [x] REQ-05: WHEN a user enters `/state`, the system shall display the agent's mode, status, sandbox path, and decision tree.
- [x] REQ-06: WHEN conversation history exceeds 4096 characters, the system shall remove the oldest user/assistant pair before sending the next prompt.
- [x] REQ-08: WHEN the supervisor completes a processing step, it shall record the step in the decision tree.
- [x] INV-2: The session shall display agent state on `/state`.
- [x] INV-3: Context shall not exceed 4096 characters without trimming.

## Implementation Notes

- The decision tree is a list in the State struct (`state.goals`, `state.decision_tree`). The supervisor appends "processing prompt", "executing tool", "response generated" entries as it works.
- `/state` renders mode, status, sandbox_path, and decision_tree using the existing `State.to_map/1`.
- Context trimming: before appending a new user/assistant pair, count total chars. If > 4096, drop pairs from the front until under the limit.
- `/clear` resets the history to empty.

## Boundaries

- Non-goal: Dynamic context window per model (use fixed 4096 char ceiling)
- Touch point: Agent Infrastructure (E01) — State struct decision tree fields