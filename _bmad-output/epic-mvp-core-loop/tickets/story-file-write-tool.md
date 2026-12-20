---
tracker_id: ""
id: 4
type: story
title: File Write Tool
parent: epic-mvp-core-loop
covers: ["MVP-REQ-06"]
okrs: ["OKR-MVP-1"]
invariants: ["INV-MVP-1"]
context: []
after: [1]
assignee: ""
refined: false
hitl: false
risk: low
---

# S4: File Write Tool

## Description

The agent can write file contents through a dedicated Write tool (not through bash). Creates new files or overwrites existing ones in the working directory. This is the agent's primary mechanism for writing code.

## Requirements

- **MVP-REQ-06 — File Write:** WHEN the agent requests a file write, the system shall write the content to the specified path.

## Invariants & Boundaries

- Binding invariants: `INV-MVP-1` (No Sandbox Bypass)
- Must not change: No path traversal outside the working directory
- Non-goal: Atomic writes or backup on overwrite (post-MVP)

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| [MVP-REQ-06] | Agent writes a new file | File created on disk with correct content | Verify on filesystem |
| [MVP-REQ-06] | Agent overwrites an existing file | File updated with new content | Verify on filesystem |

Verify: Agent writes a new file and then reads it back — content matches what was written.

## References

- parent — `_bmad-output/epic-mvp-core-loop/epic-mvp-core-loop.md`, section Requirements

## Notes

- Assumption: No backup of overwritten files for MVP. The agent is responsible for not destroying work.
