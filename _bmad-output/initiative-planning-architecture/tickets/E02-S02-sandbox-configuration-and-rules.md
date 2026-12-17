---
status: draft
id: 7
type: story
title: Sandbox Configuration and Rules
parent: epic-sandbox-system
covers: ["E02-REQ-02"]
okrs: ["OKR-1"]
invariants: ["INV-2"]
after: [6]
hitl: false
risk: low
---

# E02-S02: Sandbox Configuration and Rules

## Description

This story implements sandbox rule configuration for Haptic v1. Rules are applied at sandbox creation time and include thresholds for commits, changeset size, file count, and age. The system validates rules before applying them.

## Acceptance Criteria

- [ ] Sandbox rules configurable via CLI: `haptic config sandbox <rule> <value>`
- [ ] Rules applied at sandbox creation time
- [ ] Rule validation prevents invalid configurations
- [ ] Configurable thresholds:
  - `max_commits_per_pr`: Default 5 commits
  - `max_changeset_size_mb`: Default 10MB
  - `max_file_count`: Default 50 files
  - `max_age_minutes`: Default 60 minutes
  - `file_patterns_to_include`: Glob patterns
  - `file_patterns_to_skip`: Glob patterns
  - `tool_categories_requiring_pr`: read, write, delete, modify
- [ ] Sandbox creation in <5 seconds with rules applied (OKR-1: passable)

## Technical Notes

- CLI uses `Config` module for rule storage
- Rule validation at configuration time
- Default values in application environment
- Rule application via git hooks or pre-commit checks

## Boundaries

- Non-goal: Rule inheritance from parent sandboxes (deferred to v2)
- Touch point: Git Worktree (E02-S01) — sandbox creation
- Touch point: PR Rule Application (E02-S03) — rule evaluation
