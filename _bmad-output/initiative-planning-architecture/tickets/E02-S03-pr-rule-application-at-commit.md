---
status: draft
id: 8
type: story
title: PR Rule Application at Commit
parent: epic-sandbox-system
covers: ["E02-REQ-03"]
okrs: ["OKR-2"]
invariants: ["INV-2"]
after: [7]
hitl: false
risk: low
---

# E02-S03: PR Rule Application at Commit

## Description

This story implements PR rule evaluation for sandbox commits. When a commit is made, the system evaluates all PR rules and creates a pull request when thresholds are exceeded (max_commits_per_pr, max_changeset_size_mb, max_file_count, max_age_minutes).

## Acceptance Criteria

- [ ] PR rule evaluation on every commit in <20ms (OKR-2: passable)
- [ ] Automatic PR creation when thresholds exceeded:
  - max_commits_per_pr exceeded
  - max_changeset_size_mb exceeded
  - max_file_count exceeded
  - max_age_minutes exceeded
- [ ] Changeset analysis: file count, total size, modified paths
- [ ] PR metadata includes: agent ID, commit hash, changed files, diff summary

## Technical Notes

- Use git diff for changeset analysis
- Rule evaluation as pre-commit hook or post-commit check
- PR creation via GitHub/GitLab API with title: "Agent changes from {agent_id}"
- Diff summary includes file list and size breakdown

## Boundaries

- Non-goal: Advanced PR templates (deferred to v2)
- Touch point: Sandbox Configuration (E02-S02) — rule configuration
- Touch point: Babysit Timeout (E02-S05) — timeout for unreviewed PRs
