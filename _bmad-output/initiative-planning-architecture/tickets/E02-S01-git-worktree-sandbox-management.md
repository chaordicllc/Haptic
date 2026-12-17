---
status: draft
id: 6
type: story
title: Git Worktree Sandbox Management
parent: epic-sandbox-system
covers: ["E02-REQ-01"]
okrs: ["OKR-1"]
invariants: ["INV-1"]
after: []
hitl: false
risk: medium
---

# E02-S01: Git Worktree Sandbox Management

## Description

This story implements git worktree-based sandbox management for Haptic v1. Each agent operates in an isolated git worktree with its own working directory and branch. The system supports remote repositories (github.com, gitlab.com) with proper authentication.

## Acceptance Criteria

- [ ] Sandbox creation initializes git worktree in <5 seconds (OKR-1: passable)
- [ ] Each sandbox has isolated working directory and dedicated branch
- [ ] Remote repository support for github.com and gitlab.com
- [ ] Automatic branch naming: `haptic/agent-<agent-id>-<timestamp>`
- [ ] Workspace cleanup on sandbox deletion

## Technical Notes

- Use `git worktree add` for isolated working directories
- Branch naming convention: `haptic/agent-{agent_id}-{timestamp}`
- Remote authentication via SSH keys or personal access tokens
- Git worktree metadata stored in `.git/worktrees/`

## Boundaries

- Non-goal: Sandbox sharing across agents (deferred to v2)
- Touch point: Sandbox Configuration (E02-S02) — rule application
- Touch point: Babysit Timeout (E02-S05) — timeout integration
