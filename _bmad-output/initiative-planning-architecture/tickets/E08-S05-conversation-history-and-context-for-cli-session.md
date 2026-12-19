---
status: draft
id: 34
type: story
title: Conversation History and Context for CLI Session
parent: epic-cli-configuration
covers: ["E08-REQ-06"]
okrs: ["OKR-4"]
invariants: ["INV-4"]
after: [33]
hitl: false
risk: low
---

# E08-S05: Conversation History and Context for CLI Session

## Description

The interactive CLI session (E08-S04) builds a conversation history string but never passes it to the model. Each turn sends only the raw user input, so the model has no awareness of prior exchanges. This story threads the full conversation context into each prompt so the agent can reference earlier messages.

## Acceptance Criteria

- REQ-01: WHEN a user sends a follow-up prompt, the system shall include prior conversation turns as context in the API call.
- REQ-02: WHEN the conversation context exceeds 4096 characters, the system shall trim the oldest turns to stay within limit.
- REQ-03: `/clear` command shall reset the conversation history mid-session.
- OKR-4: Session response time shall remain under 2s including context assembly.

## Technical Notes

- `build_prompt/2` already constructs the context string — the fix is passing it to `stream_generate` instead of the raw input
- Context format: `[user]: message\n[assistant]: response\n[user]: new message`
- Trim strategy: drop oldest `[user]/[assistant]` pairs from the front until under limit
- Token count from context + new prompt should not exceed model's typical context window

## Boundaries

- Non-goal: Per-model context window limits (use fixed 4096 char ceiling for v1)
- Touch point: Inference Gateway (E03) — model API call signature