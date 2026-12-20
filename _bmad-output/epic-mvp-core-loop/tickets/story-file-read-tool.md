---
tracker_id: ""
id: 3
type: story
title: File Read Tool
parent: epic-mvp-core-loop
covers: ["MVP-REQ-05"]
okrs: ["OKR-MVP-1"]
invariants: ["INV-MVP-1"]
context: []
after: [1]
assignee: ""
refined: false
hitl: false
risk: low
---

# S3: File Read Tool

## Description

The agent can read file contents through a dedicated Read tool (not through bash). Returns the full file content for any path in the working directory. This provides structured file access separate from shell commands.

## Requirements

- **MVP-REQ-05 — File Read:** WHEN the agent requests file contents, the system shall read the file and return its content.

## Invariants & Boundaries

- Binding invariants: `INV-MVP-1` (No Sandbox Bypass)
- Must not change: No path traversal outside the working directory
- Non-goal: Binary file handling (post-MVP)
- Non-goal: File size limits (post-MVP)

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| [MVP-REQ-05] | Agent reads an existing file | Full file content returned | CLI observation |
| [MVP-REQ-05] | Agent reads a non-existent file | Error message returned | CLI observation |

Verify: Agent reads a known source file and receives its full contents in the next turn.

## References

- parent — `_bmad-output/epic-mvp-core-loop/epic-mvp-core-loop.md`, section Requirements

## Notes

- Assumption: File paths are relative to the working directory. No sandbox path validation for MVP (per INV-MVP-1).
