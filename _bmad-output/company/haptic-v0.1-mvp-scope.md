---
title: "Haptic v0.1 — MVP Scope"
status: ready
created: 2026-12-20
audience: Sofia (PO), team
supersedes: ""
---

# Haptic v0.1 — MVP Scope

## Why this document exists

Sofia and Michael need to agree on what v0.1 ships so feature suggestions (memory management, etc.) get evaluated against the right milestone — not piled on before basic viability exists.

## The one-sentence differentiator

Haptic gives software engineers **deep visibility into what their AI agents are thinking and doing**, so they can supervise, steer, and trust autonomous agentic work on real codebases. That's the long-term bet. But nobody will care about visibility features on a tool that can't do the job yet.

## Current state

A REPL that talks to a model but **cannot use tools or execute autonomously**. Not viable for any real software development workflow.

## v0.1 MVP threshold — "good enough to dogfood"

The founder switches from opencode to Haptic for his own side projects. That means Haptic must do the basics that any agentic coding harness does:

| Capability | Minimum v0.1 |
|---|---|
| **Autonomous multi-turn execution** | System prompt tells the agent to work autonomously until it needs user input; no manual "go again" per turn |
| **Tool use** | Bash + Read + Write + Glob + Grep (sed, ls, git, etc. through bash; file reading/writing/search as dedicated tools) |
| **Streaming visibility** | Real-time thinking/output stream so the user sees what the agent is doing |
| **Code writing without manual intervention** | Agent can edit files, run commands, check results, iterate |

## What explicitly does NOT ship in v0.1

- Memory / conversation persistence across sessions
- RAG or knowledge base integration
- Multi-model routing / model selection
- Plugin or tool ecosystem
- Any "special" visibility features beyond basic streaming
- Non-core tools (web fetch, API calls, etc. — add when the pattern is proven)
- Sandboxing / container isolation
- Burrito single-binary distribution
- Any feature that only matters when the basic loop already works

## Why this order (Lean Startup rationale)

1. Ship the **smallest thing that works end-to-end** (bash + autonomous loop + stream).
2. Get the founder using it daily — the tightest feedback loop possible.
3. Learn which visibility features actually matter from real use, not speculation.
4. Add features (memory, tools, plugins) only when the data from dogfooding says they matter.

**The riskiest assumption:** That a developer will tolerate switching to a less capable tool for the sake of visibility. The only test: make it close enough to not be distracting, then watch whether they actually use it.

## Definition of done for v0.1

Michael can open Haptic, give it a software task on a real codebase, watch it think and work autonomously through bash, and get a useful result — without intervening at every turn. At that point, the differentiator conversation can start.
