---
id: 7
type: story
title: "Mode API Decoupling"
parent: epic-mvp-core-loop
after: [1]
hitl: false
risk: low
---

# Mode API Decoupling

## Description

Haptic.CLI.Session.handle_prompt/4 calls Supervisor.get_state(...).mode directly instead of consulting Haptic.Agent.Modes. Add Supervisor.get_mode/1 and update Session to use it.

## Requirements

Verify: Run tests; Session no longer references state.mode directly.

## References

- parent — _bmad-output/epic-mvp-core-loop/epic-mvp-core-loop.md
