---
tracker_id: ""
id: 5
type: story
title: Glob and Grep Tools
parent: epic-mvp-core-loop
covers: ["MVP-REQ-07", "MVP-REQ-08"]
okrs: ["OKR-MVP-1"]
invariants: ["INV-MVP-1"]
context: []
after: [1]
assignee: ""
refined: false
hitl: false
risk: low
---

# S5: Glob and Grep Tools

## Description

The agent can search for files by glob pattern and search file contents by regex through dedicated tools. Glob returns matching file paths; Grep returns matching lines with file paths and line numbers. These are the agent's primary codebase navigation tools.

## Requirements

- **MVP-REQ-07 — Glob Search:** WHEN the agent requests a file pattern search, the system shall return all matching file paths.
- **MVP-REQ-08 — Grep Search:** WHEN the agent requests a content search, the system shall return matching lines with file paths and line numbers.

## Invariants & Boundaries

- Binding invariants: `INV-MVP-1` (No Sandbox Bypass)
- Must not change: Search scope is the working directory tree
- Non-goal: Ignore-file support (post-MVP)
- Non-goal: Regex syntax selection (post-MVP)

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| [MVP-REQ-07] | Agent requests `*.ex` glob | All matching .ex file paths returned | CLI observation |
| [MVP-REQ-07] | Agent requests `**/*.exs` glob | Recursive match returns paths from subdirectories | CLI observation |
| [MVP-REQ-08] | Agent greps for `defmodule` | Matching lines with file paths and line numbers returned | CLI observation |

Verify: Agent finds all Elixir source files via glob and searches for a known function name via grep, receiving correct results in each case.

## References

- parent — `_bmad-output/epic-mvp-core-loop/epic-mvp-core-loop.md`, section Requirements

## Notes

- Assumption: Glob supports `*`, `**`, and standard pattern syntax. Grep uses basic regex. Both operate on the working directory tree without .gitignore filtering for MVP.
