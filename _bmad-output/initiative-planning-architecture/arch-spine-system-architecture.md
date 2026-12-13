---
title: "Haptic v1 System Architecture"
template: arch-spine
label: "Architecture Spine"
version: "1.0.0"
category: delivery
description: "Initiative architecture spine: stack, service seams, AD-n invariants and contract index."
not_for: "Multi-initiative enterprise topology (`arch-enterprise`); one epic's concrete schema and API payloads (`arch-epic`); a single trade-off (`decision-record`)."
agents: [bmad-agent-architect]
facilitation_order: [context-and-inherited-invariants, coupling-radar, design-paradigm-and-boundaries, ai-and-probabilistic-boundaries, invariants-and-decisions, consistency-conventions, stack, structural-seed-and-operations, contract-index, capability-map, explicitly-deferred-decisions, open-questions]
guidance: /Users/michaeldwyer/Haptic/.agents/skills/bmod-method/doc-templates/guidance-method.md
rubric: /Users/michaeldwyer/Haptic/.agents/skills/bmod-method/doc-templates/rubric-architecture.md
status: final
created: "2026-12-06"
updated: "2026-12-06"
view: offer
mode: freeform
---

<!-- The template, from .agents/skills/bmod-method/doc-templates/template-arch-spine.md. -->

<!-- purpose: The consistency contract several epics build under (or a lean build substrate for a standalone app): paradigm, service boundaries, core entity ownership, operational envelope, pinned stack, and `AD-n` invariants. -->

<!-- stance: Keep the spine a terse build substrate scaled to stakes — a small standalone app may be just paradigm, a few ADs, conventions, and stack, while a multi-epic platform earns more. Fix only what two units built independently could get incompatibly wrong, AND the call is non-obvious, AND it is a real trade-off; otherwise defer. Never stall asking for table columns, field lists, or exact endpoint payloads — those belong in `arch-epic`. Never invent 30 tables or future-epic schemas for `Stubbed` epics; park lower-level choices in Explicitly deferred decisions. When the stack is open, recommend a web-verified current starter; on brownfield, inspect the codebase first and ratify live conventions. Lay out realistic trade-offs for load-bearing calls before the user chooses. -->

<!-- opening: Read the initiative ticket (`initiative-*.md`), PRD (`prd`), `Saved for this epic` seed lots, UX companions, parent `arch-enterprise` (if any), and live codebase before asking anything they already answer. Play back what is already settled and start with the 2–3 highest-leverage boundary questions still open. -->

<!-- inputs: Initiative container, PRD (`OKR-N`, `INV-N`, shared nouns, journeys, epic map), existing codebase, UX spines, and standing persistent facts. Only the user knows non-functional trade-offs, operational constraints, and team preferences. -->

<!-- writing:
  - Inherit parent `arch-enterprise` `AD-n`s by short title and original ID (read-only, never renumbered); surface conflicts rather than overriding.
  - On updates, keep existing `AD-n` IDs stable (amend in place, never renumber or reuse retired IDs) and allocate new `AD-n` IDs above the highest ID already used in this spine and any child `arch-epic` under it so no ID is ever allocated twice across the hierarchy; flag any decision overriding the driving ticket so it can be updated.
  - Every `AD-n` carries `Binds`, `Prevents`, `Rule`, optional one-line `Why`, and `[ADOPTED]` when pre-settled.
  - Verify every proposed `AD-n` against numeric `Passable` and `Good` `OKR-N` bounds and binary `INV-N` invariants before settling.
  - Verify named technology versions on the web before pinning in `## Stack`.
-->

<!-- done when: Every non-obvious divergence point is settled as an `AD-n` or convention; every `AD-n` clears numeric `Passable` and `Good` `OKR-N` thresholds and `INV-N` invariants; Coupling radar (when applicable) swept all `Saved for this epic` notes; operational envelope, metered cost bounds, verification/eval gates, probabilistic/AI boundaries (when applicable), and telemetry hooks are settled or explicitly deferred; and Explicitly deferred decisions names what waits for `arch-epic`. -->

# Haptic v1 System Architecture

## Table of Contents

- [Context and inherited invariants](#context-and-inherited-invariants)
- [Design paradigm and boundaries](#design-paradigm-and-boundaries)
- [AI and probabilistic boundaries](#ai-and-probabilistic-boundaries)
- [Invariants and decisions](#invariants-and-decisions)
- [Stack](#stack)
- [Structural seed and operations](#structural-seed-and-operations)
- [Execution modes and PR configuration](#execution-modes-and-pr-configuration)

## Context and inherited invariants

This architecture addresses the planning initiative defined in `_bmad-output/initiative-planning-architecture/brief-planning-architecture.md`.

**Vision and Goals:**
- **Problem:** Veteran software engineers struggle with AI agent frameworks that make decisions without sufficient transparency or control. They need to delegate work but remain deeply aware of what's happening, with clear guardrails and the ability to audit/intercept at any time.
- **Solution:** Haptic is an Elixir/BEAM-based agentic AI harness that keeps engineers in full control while enabling smart delegation.
- **Success Criteria:**
  - Get started with local AI models in <5 minutes
  - Wire up to major cloud-hosted AI models in <15 minutes
  - Rework CLI UI and add tools in <10 minutes
  - 90% of users can extend core components without framework modifications

**Key Stakeholders:**
- Project maintainers
- Core developers
- Technical decision-makers

**In-Scope for v1:**
- Local AI models through Ollama
- Memory subsystem with visualization panel
- Sandboxing Git workflow and Git changeset visualization
- Basic tool usage
- Basic metrics collection (latency, error rates) via telemetry hooks

**Out-of-Scope for v1:**
- Cloud model integration via LiteLLM
- Advanced delegation modes beyond sandboxed git workflow
- Multi-agent orchestration
- External tool plugin system

**Extension Model (v1 foundation for future):**
- Extension isolation: extensions run in separate process with controlled genserver calls to main agent
- Global config access: extensions access global configuration via `Haptic.Config.get/1` (read-only); write access requires supervisor approval
- Sandbox impact: extensions can modify workspace but not parent repository; all extension writes tracked in sandbox audit trail
- Restart requirements: core configuration changes require agent restart; tool registration is hot-swappable via `ToolRegistry` module; extension lifecycle managed by `ExtensionManager` with supervised restart strategy

## Design paradigm and boundaries

**Design Paradigm:**
Elixir/BEAM GenServer state machines for agent loops with configurable execution modes (Babysit, Delegate, Autonomous), process-based message passing for live token streaming, and Task.Supervisor for parallel tool execution.

**Component Boundaries:**

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              Haptic CLI                                     │
│                    (Human Interface Layer)                                  │
│                        ┌─── Execution Modes ───┐                           │
│                        │  Babysit | Delegate  │                           │
│                        │  (Full approval)       │                           │
│                        │  (PR-style review)     │                           │
│                        └────────────────────────┘                           │
└─────────────────────────────────────────────────────────────────────────────┘
                                     │
                     ┌───────────────┼───────────────┐
                     │               │               │
                     ▼               ▼               ▼
┌─────────────────────────┐ ┌───────────────┐ ┌───────────────────────┐
│    Agent Supervisor     │ │  Tool Runner  │ │   Memory Manager      │
│  (GenServer FSM)        │ │ (Task.Sup)    │ │  (Tree Visualization) │
│  - Mode configuration   │ │               │ │                       │
│  - Sandbox management   │ │               │ │                       │
└─────────────────────────┘ └───────────────┘ └───────────────────────┘
                     │               │               │
                     └───────────────┼───────────────┘
                                     │
                     ┌───────────────┴───────────────┐
                     │                               │
                     ▼                               ▼
┌─────────────────────────┐ ┌───────────────────────┐
│   Inference Providers   │ │     Filesystem        │
│  (Ollama / LiteLLM)     │ │   (Git Workspace)     │
└─────────────────────────┘ └───────────────────────┘
```

**Core Entities:**
- `Agent` - A GenServer-based entity that executes tasks with configured guardrails and execution mode
- `Tool` - A callable function that agents can use
- `Memory` - The agent's decision tree and state visualization
- `Sandbox` - A git-backed isolation environment with configurable rules
- `InferenceProvider` - An interface to local (Ollama) or remote (LiteLLM) models
- `ExecutionMode` - Configures human involvement level (Babysit, Delegate, Autonomous)

**Service Seams:**
- `AgentRunner` - Starts and manages agent sessions with execution mode; uses separate working directories with lock files for parallel agents to prevent conflicts
- `ToolRegistry` - Discovers and invokes available tools
- `MemoryStore` - Stores and retrieves agent memory state
- `InferenceGateway` - Routes requests to appropriate inference provider with health check validation before routing; includes model availability check and warm-up sequence
- `SandboxManager` - Creates and manages git-backed sandboxes with configurable rules; uses per-agent working directories with file-based locking for parallel execution; each agent gets isolated working directory to prevent concurrent modification conflicts; lock mechanism uses per-agent lock file with PID and timestamp with 60-second timeout
- `BoundaryEnforcer` - Validates sandbox rules and handles violations with defined fallback chain
- `PRConfigurator` - Applies PR rules and triggers PR creation when conditions are met; supports periodic rule evaluation (every N commits or time interval)

**Error Handling:**
- All error responses must use the `Haptic.Error` struct with fields: `:type` (atom: `:model_timeout`, `:validation`, `:sandbox_violation`, etc.), `:message` (string), `:metadata` (map with additional context)
- `Haptic.Error` module provides helper functions: `new/3`, `wrap/2`, `from_exception/2`
- All error types are documented in `Haptic.Error.Types` module
- Errors include structured metadata for debugging (e.g., `model_name`, `prompt_hash`, `sandbox_id`, `timestamp`)

| Mode | Human Involvement | Sandbox Rules |
|------|------------------|---------------|
| **Babysit** | Full approval for tool usage and file updates | Standard git-backed sandbox |
| **Delegate** | PR-style review of changeset | Scoped access, dedicated branch, hard/flexible sandbox rules |
| **Autonomous** | Only on sandbox boundary violation | Strict sandbox rules with automatic fallback |

**Deterministic Domains (Sandbox-Enforced):**
- Authentication and authorization
- File system operations
- Git repository operations
- Tool invocation and result validation
- Configuration management

**Probabilistic Domains (AI/LLM):**
- Natural language understanding and planning
- Code generation and transformation
- Model selection and routing
- Output synthesis and summarization

**AI Fallbacks (Defined fallback chain):**
- First: Attempt cached responses (from same model, same prompt hash)
- Second: Fallback to simpler model (smaller context window, fewer parameters)
- Third: Reduce functionality (simplified output format, fewer optimization passes)
- Fourth: Request human review with context and explain why fallback failed
- If all fallbacks exhausted: Return structured error with `:type`, `:message`, `:metadata` fields via `Haptic.Error` module

**Human Approval Gates:**

**Babysit Mode:**
- All file system modifications must be reviewed before commit
- Tool execution with side effects requires explicit approval
- Agent delegation to sub-agents requires configuration review
- Sandbox rule modifications during execution require explicit human approval (via interactive prompt or pre-approved configuration)

**Delegate Mode (Primary v1 flow):**
- Human approval required only for the initial sandbox configuration (branch name, access scope, rules)
- Human approval required for any sandbox rule modifications during execution (via interactive prompt when rule change would exceed initial scope)
- All agent work occurs in a dedicated git branch
- Changeset is presented as a PR-style diff before merge
- Agent can commit freely within sandbox rules without individual approvals
- On boundary violation, agent stops and requests help with context

**Autonomous Mode:**
- Strict sandbox rules pre-configured
- Agent self-manages within boundaries
- Only stops and requests help when encountering walls
- Health check and model availability validation required at agent start; if validation fails, agent fails fast with `Haptic.Error` containing `:type => :health_check_failed`, `:message => "Model unavailable or health check failed"`, `:metadata => %{model: "model-name", endpoint: "http://localhost:11434", retry_count: 0}`

**PR Configuration Rules (Configurable per Sandbox):**

| Rule Type | Default | Description |
|-----------|---------|-------------|
| `max_commits_per_pr` | 10 | Maximum commits before PR is created |
| `max_changeset_size_mb` | 5 | Maximum changeset size before PR |
| `max_file_count` | 50 | Maximum files changed before PR |
| `max_age_minutes` | 60 | Maximum time since last PR before creating new one |
| `file_patterns_to_include` | `["**/*.ex", "**/*.exs"]` | Which file types trigger PR |
| `file_patterns_to_skip` | `["_build/", "deps/"]` | Patterns to exclude from PR |
| `tool_categories_requiring_pr` | `["write", "delete", "modify"]` | Tool categories that trigger PR |
| `rate_limit_backoff_multiplier` | 2.0 | Multiplier for exponential backoff on rate limits |
| `max_retries_per_tool` | 3 | Maximum retries for failed tool execution |
| `periodic_rule_evaluation_interval` | :every_commit | When to re-evaluate PR rules (:every_commit, :every_n_minutes, :on_threshold) |

**Audit and Transparency:**
- Complete trace logging of all agent decisions
- Visual tree of agent thought process and choices
- Git changeset preview before merge (PR-style)
- Sandbox boundary violations logged with context for review
- PR configuration applied at sandbox creation time, visible to human
- Memory visualization update throttling/batching: configurable via `:visualization_throttle_ms` (default 200ms) to batch rapid state changes; supports `:throttle_mode` (:batch, :debounce, :skip)

## Invariants and decisions

### AD-1 — Elixir/BEAM Foundation

- **Binds:** all v1 development
- **Prevents:** Using other languages or runtimes for core agent infrastructure
- **Rule:** Core agent loops use GenServer state machines; parallel tool execution uses Task.Supervisor; inter-process communication uses message passing
- **Exception:** Performance-critical subsystems may use NIFs (C implementations) or alternative runtimes when profiled bottlenecks are demonstrated; such exceptions require architecture review and documented performance metrics
- **Why:** Elixir/BEAM provides process isolation, supervision trees, and message-passing concurrency ideal for agent workflows. This aligns with the veteran engineer audience who appreciate robust concurrency primitives.

### AD-2 — Human-in-Control Architecture

- **Binds:** all user-facing features
- **Prevents:** Silent or automatic modifications to the codebase
- **Rule:** The primary workflow is Delegate Mode where humans configure sandbox rules (branch, scoped access) then review the final changeset like a PR. Within sandbox rules, agents operate autonomously. On sandbox boundary violation, agents stop and request help rather than proceeding unsafely.
- **Why:** Claude Code shows that engineers want to delegate work without constant babysitting. The key insight is that the human's approval is a pull request review—not micromanaging every tool call. This scales delegation while maintaining control.

### AD-3 — Git-Backed Sandboxing with Configurable PR Gates

- **Binds:** all sandboxing and isolation logic
- **Prevents:** Using filesystem isolation or in-memory only sandboxing
- **Rule:** All agent work occurs in git-backed worktrees with dedicated branches for each task. Agents can create commits, branches, and tags within the sandbox. The human's approval point is the final changeset (PR-style), not individual tool calls. PR behavior is configurable via rules (max_commits_per_pr, max_changeset_size_mb, max_file_count, max_age_minutes, file_patterns_to_include, file_patterns_to_skip, tool_categories_requiring_pr). On sandbox boundary violation, agents must try alternatives or stop and request help.
- **Why:** Git is the universal workflow for software engineers. Leveraging it provides transparency, auditability, and familiar tooling integration. PR-style review with configurable gates scales delegation while maintaining control.

### AD-4 — Local-First Inference

- **Binds:** v1 inference implementation
- **Prevents:** Requiring cloud credentials for basic functionality
- **Rule:** Ollama integration is mandatory for v1; cloud inference (LiteLLM) is out of scope for v1; the system must work offline with local models
- **Why:** Local inference provides zero-setup portability and keeps control in the user's hands. This aligns with the "veteran engineer" target audience.

### AD-5 — Transparent Memory Subsystem

- **Binds:** memory and state management
- **Prevents:** Opaque agent state or unvisualized decision trees
- **Rule:** Memory must be visualizable as a tree showing decisions, actions, and outcomes; agents must expose their current state and goals
- **Why:** Visibility into the agent's "thinking" process is essential for building trust and enabling debugging.

### AD-6 — Extensible CLI Architecture

- **Binds:** CLI and tool integration design
- **Prevents:** Hard-coded CLI behavior or toolsets
- **Rule:** CLI must be designed for extension; tool discovery must be plugin-friendly; themes must be configurable
- **Plugin API:** Plugins register tools/hooks/CLI commands via `Haptic.Plug` behavior; plugins run in sandboxed execution environment with restricted filesystem access; plugin lifecycle managed by `PluginRegistry` with hot-reload support
- **Why:** The 90% success criterion requires that users can extend the CLI without modifying core code.

### AD-7 — Zero-Setup Portability

- **Binds:** packaging and distribution
- **Prevents:** Complex installation or dependency management
- **Rule:** Burrito packaging for single-binary distribution; no external dependencies beyond system libraries
- **Why:** "Get started in <5 minutes" requires zero installation friction.

### AD-8 — Security and Sandboxing

- **Binds:** all security-critical paths
- **Prevents:** Command injection, unauthorized file access, sandbox escapes
- **Rule:** `Haptic.Security` module provides input sanitization, command injection prevention, sandbox boundary audit trails; all user input is sanitized via `Haptic.Security.sanitize/1`; command execution uses `Haptic.Security.run_cmd/2` with argument validation; all sandbox boundary violations are logged with full context to audit trail
- **Why:** Agent frameworks that can modify files must be secure by default; sandbox boundaries must be auditable for forensic analysis.

### AD-9 — AI Boundaries and Confidence Scoring

- **Binds:** all inference gateway routing
- **Prevents:** Unqualified model usage, blind trust in AI outputs
- **Rule:** `InferenceGateway` includes confidence scoring for all model responses; thresholds: `high_confidence >= 0.85`, `medium_confidence >= 0.65`, `low_confidence < 0.65`; low-confidence outputs trigger human review or fallback chain; confidence metadata included in all `Haptic.Error` responses for debugging
- **Why:** Engineers need to know when AI is uncertain; confidence scoring enables intelligent fallback and escalation.

## Consistency conventions

| Concern | Convention |
|---------|------------|
| Module naming | `Haptic.{Domain}.{Component}` (e.g., `Haptic.Agent`, `Haptic.Tool`) |
| File organization | `lib/haptic/{domain}/{component}.ex` |
| Function naming | snake_case for public functions; verbs for actions, nouns for state |
| Error handling | Return `{:ok, result}` or `{:error, reason}` tuples; use `with` for sequencing |
| Logging | `Logger` with structured metadata; trace-level for agent decisions |
| Configuration | `config/config.exs` with environment-specific overrides; secrets via environment variables |
| Testing | `test/` with `ExUnit`; property-based tests for state machines |
| Documentation | Docstrings on all public functions; architecture docs in `doc/` |

## Stack

| Name | Version | Notes |
|------|---------|-------|
| Elixir | 1.17+ | Current stable with OTP 26+ |
| Erlang/OTP | 26+ | Runtime foundation for concurrency |
| Ollama | 0.3+ | Local inference provider |
| Burrito | latest | Single-binary packaging |
| Git | 2.39+ | Version control and sandboxing |
| Phoenix LiveView | 0.20+ | If web UI for memory visualization |
| Tesla | 1.11+ | HTTP client for inference APIs |
| Jason | 1.4+ | JSON encoding/decoding |
| ex_doc | 0.34+ | Documentation generation |
| stream_data | 1.0+ | Property-based testing |
| telemetry | 1.2+ | Metrics collection for latency, error rates |

## Structural seed and operations

**Directory Structure:**
```
haptic/
├── lib/
│   └── haptic/
│       ├── agent/          # Agent state machines, supervisors, execution modes
│       ├── tool/           # Tool registry and runners
│       ├── memory/         # Memory storage and visualization
│       ├── sandbox/        # Git-backed sandboxing with rule enforcement
│       ├── boundary/       # Sandbox boundary enforcement and violation handling
│       ├── pr/             # PR configuration and trigger logic
│       ├── inference/      # Inference gateway (Ollama/LiteLLM)
│       └── cli/            # CLI entry points with mode configuration
├── test/
├── config/
├── _bmad-output/           # Planning artifacts
├── doc/                    # Architecture and API docs
└── scripts/                # Build and deployment scripts
```

**Deployment Strategy:**
- Development: `mix dev` with hot reload
- Production: Burrito single binary
- Platform: macOS, Linux (initially); Windows as post-v1

**Operational Envelope:**
- Single-user desktop workflow
- No multi-tenancy or cloud backend in v1
- Local model storage limits: user's machine capacity

**SLO Rails:**
- Agent start time: <1 second
- Token streaming latency: <100ms per token
- Memory visualization update: <1 second after state change
- Sandbox rule evaluation: <50ms per operation
- PR rule evaluation: <20ms per commit

## Explicitly deferred decisions

### Deferred to v2

| What | Owning Epic | Trigger |
|------|-------------|---------|
| LiteLLM cloud inference integration | v2-inference | User request for specific cloud provider |
| Multi-agent orchestration | v2-agents | Multiple agents needed for complex workflows |
| External tool plugin system | v2-plugins | Community demand for custom tools |
| Advanced delegation modes (beyond sandboxed git) | v2-delegation | User feedback on sandbox limitations |
| Multi-model routing with confidence scoring | v2-routing | Performance requirements exceed single-model capability |

## Execution modes and PR configuration

**Execution Modes Overview:**

| Mode | Human Involvement | Sandbox Rules |
|------|------------------|---------------|
| **Babysit** | Full approval for tool usage and file updates | Standard git-backed sandbox |
| **Delegate** (primary v1) | PR-style review of changeset | Scoped access, dedicated branch, configurable rules |
| **Autonomous** | Only on sandbox boundary violation | Strict sandbox rules with automatic fallback |

**PR Configuration (Configurable per Sandbox):**

| Rule Type | Default | Description |
|-----------|---------|-------------|
| `max_commits_per_pr` | 10 | Maximum commits before PR is created |
| `max_changeset_size_mb` | 5 | Maximum changeset size before PR |
| `max_file_count` | 50 | Maximum files changed before PR |
| `max_age_minutes` | 60 | Maximum time since last PR before creating new one |
| `file_patterns_to_include` | `["**/*.ex", "**/*.exs"]` | Which file types trigger PR |
| `file_patterns_to_skip` | `["_build/", "deps/"]` | Patterns to exclude from PR |
| `tool_categories_requiring_pr` | `["write", "delete", "modify"]` | Tool categories that trigger PR |
| `rate_limit_backoff_multiplier` | 2.0 | Multiplier for exponential backoff on rate limits |
| `max_retries_per_tool` | 3 | Maximum retries for failed tool execution |
| `periodic_rule_evaluation_interval` | :every_commit | When to re-evaluate PR rules (:every_commit, :every_n_minutes, :on_threshold) |

**PR Configuration Workflow:**

```
User configures sandbox → PR rules applied → Agent commits →
Rules evaluated → If threshold reached → PR created → Human reviews → Merge
```

**Boundary Violation Handling (Defined fallback chain):**

```
Agent encounters wall → Tries cached responses → Falls back to simpler model → Reduces functionality → Requests human review → If all exhausted: Haptic.Error with :type, :message, :metadata
```

**Fallback Chain Details:**
1. **Cached Responses:** Attempt cached responses from same model with matching prompt hash (from last 24 hours)
2. **Simpler Model:** If cache miss, fallback to smaller model (e.g., llama3 → phi3 → qwen2) with reduced context window
3. **Reduced Functionality:** Simplify output format (structured JSON → plain text), fewer optimization passes, or ask for user clarification
4. **Human Review:** Present context to human with clear explanation of what failed and why fallbacks exhausted; show cached response options if available
5. **Structured Error:** If human intervention not possible, return `Haptic.Error` with `:type => :fallback_exhausted`, `:message => "All fallback strategies exhausted"`, `:metadata => %{last_attempt: %{model: "model-name", confidence: 0.32}, attempts: 4, duration_ms: 15230}}

---

**Document status:** Final · Updated 2026-12-06
