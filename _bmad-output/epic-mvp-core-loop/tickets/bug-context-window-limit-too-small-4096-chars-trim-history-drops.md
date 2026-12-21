---
id: 9
type: bug
title: "Context window limit too small (4096 chars) — trim_history drops system prompt and tool results"
parent: epic-mvp-core-loop
after: [1]
refined: false
hitl: false
risk: high
---

# Context window limit too small (4096 chars) — trim_history drops system prompt and tool results

## Description

trim_history/1 in Session limits total conversation history to 4096 characters and drops oldest entries when exceeded. With system prompts, tool results, and multi-turn autonomous conversations, this limit is far too small and causes the model to lose context. Should be increased to match model context window (8192 tokens ~= 32000 chars in rough terms) and exclude system prompt from the trim budget.

## Requirements

Verify: Run a multi-step autonomous task. History trims only when approaching model context limit, not after a few tool calls.

## References

- parent — _bmad-output/epic-mvp-core-loop/epic-mvp-core-loop.md
