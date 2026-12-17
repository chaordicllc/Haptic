---
status: draft
id: 18
type: story
title: State Persistence and Reconnection
parent: epic-memory-subsystem
covers: ["E04-REQ-07", "E04-REQ-08"]
okrs: ["OKR-4"]
invariants: ["INV-4"]
after: [17]
hitl: false
risk: low
---

# E04-S04: State Persistence and Reconnection

## Description

This story implements state persistence and reconnection for the memory subsystem. Decision tree state is persisted and retrievable across agent restarts with 5-minute retention window. Cache invalidation triggers after 5 minutes of disconnection.

## Acceptance Criteria

- [ ] State persistence across agent restarts
- [ ] Reconnection within 5 minutes: retain state from cache
- [ ] Reconnection >5 minutes: invalidate cache, require full restoration
- [ ] Cache retention: 5 minutes (configurable)
- [ ] State restoration on agent reconnect

## Technical Notes

- Persistence backend: DETS or file-based JSON
- Cache invalidation: timer-based (5 min default)
- Reconnection logic: check cache timestamp on reconnect
- State format: decision tree snapshot with current state

## Boundaries

- Non-goal: Distributed state sync (deferred to v2)
- Touch point: Decision Tree Storage (E04-S01) — persistence layer
- Touch point: Visual State Exposure (E01-S04) — state restoration for visualization
