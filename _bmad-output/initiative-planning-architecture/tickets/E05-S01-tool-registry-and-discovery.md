---
status: draft
id: 19
type: story
title: Tool Registry and Discovery
parent: epic-tool-system
covers: ["E05-REQ-01", "E05-REQ-05", "E05-REQ-07"]
okrs: ["OKR-1"]
invariants: ["INV-1"]
after: []
hitl: false
risk: low
---

# E05-S01: Tool Registry and Discovery

## Description

This story implements the tool registry pattern for Haptic v1. All tools are registered in ToolRegistry with discoverable metadata (name, category, description, arguments). Tools are categorized by side effects (read, write, delete, modify) for safety classification.

## Acceptance Criteria

- [ ] Tool registration with metadata: name, category, description, arguments
- [ ] Tool lookup in <50ms (OKR-1: passable)
- [ ] Tool categorization: read, write, delete, modify
- [ ] Hot-swap tool registration without restart
- [ ] Sandbox and signature verification before registration

## Technical Notes

- ToolRegistry: `Haptic.ToolRegistry` module
- Registration API: `register_tool/1` with metadata struct
- Metadata format: `%{name: "tool-name", category: :read, description: "...", arguments: [...]}`
- Hot-swap: `:code.del_module` + `:code.load_module` for Elixir modules

## Boundaries

- Non-goal: External plugin discovery (deferred to v2)
- Touch point: Parallel Execution (E05-S02) — tool invocation
- Touch point: Tool System (E05) — tool categorization
