---
id: 11
type: story
title: "Protocol simplification and harness enforcement"
parent: epic-mvp-core-loop
after: [1]
hitl: false
risk: medium
---

# Protocol simplification and harness enforcement

## Description

Simplify the tool protocol from [tool: bash] to [bash] (no tool name when only one tool exists). Add harness-level enforcement: one action per generation, response validation, automatic format recovery with corrective re-prompt, standardized tool result format, Ollama stop sequences, and GBNF constrained decoding grammar. Conservative sampling defaults (temp 0.1, top_p 0.9, top_k 20). Based on system-prompt-suggestions.md analysis.

## Requirements

Verify: Start autonomous mode. Model emits [bash] instead of [tool: bash]. Invalid responses trigger corrective re-prompt instead of failing silently. One action per generation is enforced by the harness.

## References

- parent — _bmad-output/epic-mvp-core-loop/epic-mvp-core-loop.md
