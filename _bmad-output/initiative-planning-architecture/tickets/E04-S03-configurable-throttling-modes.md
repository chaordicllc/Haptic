---
status: draft
id: 17
type: story
title: Configurable Throttling Modes
parent: epic-memory-subsystem
covers: ["E04-REQ-04", "E04-REQ-05", "E04-REQ-06"]
okrs: ["OKR-3"]
invariants: ["INV-3"]
after: [16]
hitl: false
risk: low
---

# E04-S03: Configurable Throttling Modes

## Description

This story implements configurable throttling modes for state visualization updates. Three modes available: debounce (default 200ms), skip (skip updates during rapid changes), and immediate (no batching). Users configure mode via CLI.

## Acceptance Criteria

- [ ] Debounce mode: batch updates, render at configured interval (default 200ms)
- [ ] Skip mode: skip updates during rapid changes, render latest after debounce
- [ ] Immediate mode: render state changes without batching
- [ ] Throttle debounce latency <200ms (OKR-3: passable)
- [ ] Configuration via CLI: `haptic config throttle-mode <mode>`

## Technical Notes

- Throttle implementation using `Process.send_after` for debounce
- Skip mode: store latest state, discard intermediate updates
- Immediate mode: direct state push to visualization endpoint
- Config file: `.haptic/config.exs` with throttle settings

## Boundaries

- Non-goal: Dynamic throttle adjustment (deferred to v2)
- Touch point: Decision Tree Visualization (E04-S02) — throttle consumer
- Touch point: CLI Configuration (E08-S01) — configuration interface
