---
tracker_id: ""
id: 2
type: story
title: Bash Tool
parent: epic-mvp-core-loop
covers: ["MVP-REQ-04"]
okrs: ["OKR-MVP-1"]
invariants: ["INV-MVP-1"]
context: []
after: [1]
assignee: ""
refined: false
hitl: false
risk: medium
---

# S2: Bash Tool

## Description

The agent can execute arbitrary bash commands through a dedicated tool. The tool captures stdout and stderr and returns them to the agent loop. This covers sed, ls, git, compilers, test runners, and any other command-line tool the agent needs.

## Requirements

- **MVP-REQ-04 — Bash Execution:** WHEN the agent requests a bash command, the system shall execute it and return stdout and stderr.

## Invariants & Boundaries

- Binding invariants: `INV-MVP-1` (No Sandbox Bypass)
- Must not change: Working directory scope — commands run in the project root without container isolation
- Non-goal: Timeout configuration (post-MVP)
- Non-goal: Output truncation limits (post-MVP)

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| [MVP-REQ-04] | Agent requests `ls -la` | Command output returned in agent's next turn | CLI observation |
| [MVP-REQ-04] | Agent requests `git status` | Git output returned correctly | CLI observation |
| [MVP-REQ-04] | Agent runs a failing command | stderr captured and returned | CLI observation |

Verify: Agent runs `ls`, `git log --oneline -5`, and `echo "hello"` — each returns correct output in the next turn.

## References

- parent — `_bmad-output/epic-mvp-core-loop/epic-mvp-core-loop.md`, section Requirements

## Notes

- Assumption: Bash commands run with the same permissions as the Haptic process. No sandbox isolation for MVP (per INV-MVP-1).
