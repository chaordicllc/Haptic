---
tracker_id: ""
id: 6
type: story
title: Autonomous Tool Iteration
parent: epic-mvp-core-loop
covers: ["MVP-REQ-09"]
okrs: ["OKR-MVP-1"]
invariants: ["INV-MVP-1"]
context: []
after: [2, 3, 4, 5]
assignee: ""
refined: false
hitl: false
risk: high
---

# S6: Autonomous Tool Iteration

## Description

The agent autonomously chains tool calls — edit a file, run a command, check the result, and iterate. Each tool call result feeds into the next turn without manual re-prompt. This is the capstone that makes the MVP viable for real software tasks.

## Requirements

- **MVP-REQ-09 — Autonomous Iteration:** WHEN a tool call completes, the system shall feed the result back to the agent for the next autonomous turn without manual re-prompt.

## Invariants & Boundaries

- Binding invariants: `INV-MVP-1` (No Sandbox Bypass)
- Must not change: Agent autonomy — no per-step approval gates
- Touch point: Autonomous Agent Loop (S1) — the loop drives iteration
- Touch point: All tool stories (S2–S5) — each tool returns structured results

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| [MVP-REQ-09] | Agent needs to fix a bug: find → read → edit → run tests → check → iterate | Completes without manual re-prompt between steps | CLI observation |
| [MVP-REQ-09] | Tool call fails (e.g., compile error) | Agent receives error, fixes, retries autonomously | CLI observation |

Verify: Give Haptic a task like "add a new function to this module and verify it compiles" — it globs to find the file, reads it, writes the edit, runs the compiler, fixes any errors, and confirms success, all without manual intervention between steps.

## References

- parent — `_bmad-output/epic-mvp-core-loop/epic-mvp-core-loop.md`, section Requirements
- MVP Scope — `_bmad-output/company/haptic-v0.1-mvp-scope.md`, section "Definition of done for v0.1"

## Notes

- Assumption: S1 (Autonomous Agent Loop) provides the turn infrastructure; S2–S5 provide the tools. S6 integrates them into a working autonomous coding loop.
- Decision: No upper limit on iteration depth for MVP — the agent loops until it declares done or asks for help.
