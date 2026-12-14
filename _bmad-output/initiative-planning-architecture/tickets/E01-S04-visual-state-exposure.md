---
id: 4
type: story
title: Visual State Exposure
parent: epic-core-agent-infrastructure
covers: ["E01-REQ-04", "E01-REQ-05"]
okrs: ["OKR-3"]
invariants: ["INV-2"]
after: [3]
hitl: false
risk: low
status: done
---

# E01-S04: Visual State Exposure

## Description

This story implements the visual state exposure system for the Agent Supervisor. It provides real-time visibility into agent state, goals, and decision trees via a web panel endpoint. State updates use configurable throttling to prevent overwhelming the visualization.

## Acceptance Criteria

- [ ] Visualization endpoint serves agent state via web panel
- [ ] Decision tree endpoint shows all decisions, actions, and outcomes
- [ ] State updates within 1 second of state change (OKR-3: passable)
- [ ] Configurable throttle modes: debounce (default 200ms), skip, immediate
- [ ] Real-time WebSocket updates for live monitoring

## Technical Notes

- Use Phoenix LiveView or WebSocket for real-time updates
- Decision tree format: JSON structure with decision ID, timestamp, input, model response, action, outcome
- Throttle implementation: debounce with configurable interval
- State persistence for restart recovery (E04-S04)

## Boundaries

- Non-goal: Multi-agent dashboard (deferred to v2)
- Touch point: Decision Tree Storage (E04-S01) — decision tree data source
- Touch point: Configurable Throttling (E04-S03) — throttle mode configuration
- Touch point: State Persistence (E04-S04) — state restoration
