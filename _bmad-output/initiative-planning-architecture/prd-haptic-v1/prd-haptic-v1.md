---
title: "Haptic v1 Product Requirements Document"
template: prd
label: "Product Requirements Document"
version: "1.0.0"
category: product
description: "PRD for Haptic v1: Elixir/BEAM-based agentic AI harness with human-in-control philosophy"
not_for: "Multi-initiative programs (`prd-program`); single-epic requirements (`prd-epic`); operational or regulatory baselines (`srs`)."
agents: [bmad-agent-pm]
facilitation_order: [overview, user-personas, requirements, in-scope, out-of-scope, success-metrics, technical-constraints, open-questions]
status: draft
created: "2026-12-10"
updated: "2026-12-10"
view: offer
mode: freeform
---

# Haptic v1 Product Requirements Document



## Overview

### What is Haptic v1?

Haptic v1 is an Elixir/BEAM-based agentic AI harness that enables veteran software engineers to delegate work to AI agents while maintaining full control and transparency. The system provides configurable execution modes, git-backed sandboxes, and visual memory management to ensure agents operate safely and audibly.

### Why Haptic?

Veteran software engineers struggle with existing AI agent frameworks that make decisions without sufficient transparency or control. They want to delegate complex tasks but remain deeply aware of what's happening, with clear guardrails and the ability to audit or intercept at any time.

### Overview

- **Human-in-Control**: The primary workflow is Delegate Mode where humans configure sandbox rules then review final changesets like PRs
- **Local-First**: Zero-setup portability with Ollama integration (no cloud credentials required)
- **Transparent**: Visual memory subsystem showing agent decision trees and current state
- **Extensible**: 90% of users can extend core components without framework modifications
- **Git-Native**: Sandbox isolation using git worktrees with PR-style review workflow

### User Personas

### Veteran Engineer (Primary)

- **Background**: 10+ years experience, comfortable with Elixir/BEAM, Git, and CI/CD
- **Goals**: Delegate complex development tasks while maintaining deep situational awareness
- **Pains**: Black-box agent frameworks, lack of audit trails, no visibility into decision-making
- **Needs**: Configurable execution modes, transparent state management, git-based workflows
- **Success**: Can delegate a feature implementation, review the PR, and understand exactly what the agent did

### Technical Decision-Maker

- **Background**: Engineering manager or tech lead evaluating agent frameworks
- **Goals**: Adopt AI assistance without compromising code quality or security
- **Pains**: Security concerns with autonomous agents, integration complexity
- **Needs**: Sandbox boundaries, audit trails, configurable approval gates
- **Success**: Team ships faster with confidence that all changes are reviewed

### Extension Developer (Planned Phase)

- **Background**: Community member or power user wanting to extend Haptic
- **Goals**: Add custom tools, modify CLI behavior, integrate with internal systems
- **Pains**: Hardcoded CLI behavior, no plugin system, difficult to extend
- **Needs**: Plugin API, tool registration, CLI theming
- **Success**: Can add custom tooling without modifying core codebase

## Requirements

### Functional Requirements

#### Execution Modes

| Mode | Human Involvement | Use Case |
|------|------------------|----------|
| **Babysit** | Full approval for tool usage and file updates | High-stakes operations, initial learning |
| **Delegate** (primary v1) | PR-style review of changeset | Everyday development, feature implementation |
| **Autonomous** | Only on sandbox boundary violation | Background tasks, simple operations |

#### Sandbox System

- **Git-backed isolation**: Each agent gets dedicated git worktree with isolated working directory
- **Configurable rules**: PR behavior controlled via rules (max_commits_per_pr, max_changeset_size_mb, max_file_count, etc.)
- **Boundary enforcement**: Agent stops and requests help on sandbox violations
- **Audit trail**: All sandbox operations logged with full context
- **Babysit timeout**: 24-hour escalation rule (human review required if no action taken)
- **Sandbox creation failure handling**: Automatic rollback and error reporting
- **Lock management**: Per-agent lock files with 60-second timeout and exponential backoff retry

#### Inference Gateway

- **Local first**: Ollama integration mandatory for v1
- **Health check validation**: Model availability verified at agent start
- **Fallback chain**: Cached responses → simpler model → reduced functionality → human review
- **Confidence scoring**: High (>=0.85), Medium (>=0.65), Low (<0.65) thresholds
- **Structured errors**: All failures use `Haptic.Error` with type, message, metadata
- **Ollama health check failure handling**: Fallback to cached responses with degradation warning
- **Remote repository support**: Support for git remotes (github.com, gitlab.com, etc.)

#### Memory Subsystem

- **Decision tree visualization**: Complete decision tree with decisions, actions, outcomes
- **State exposure**: Agents expose current state and goals
- **Throttling**: Configurable visualization update batching with debounce/skip modes (default 200ms)
- **Persistence**: Memory state stored and retrievable

#### Tool System

- **Registry pattern**: Dynamic tool discovery and invocation
- **Task supervision**: Parallel tool execution via Task.Supervisor
- **Categorization**: Tools grouped by side effects (read, write, delete, modify)
- **Retry logic**: Configurable max retries per tool (default 3)
- **Rate limiting**: Exponential backoff with configurable multiplier (default 2.0x)
- **Throttle modes**: Debounce (batch updates), Skip (ignore updates), and Immediate modes
- **Tool discovery security evaluation**: Signature verification and sandboxed evaluation before registration

#### PR Configuration

| Rule | Default | Description |
|------|---------|-------------|
| max_commits_per_pr | 10 | Maximum commits before PR created |
| max_changeset_size_mb | 5 | Maximum changeset size before PR |
| max_file_count | 50 | Maximum files changed before PR |
| max_age_minutes | 60 | Max time since last PR |
| file_patterns_to_include | `["**/*.ex", "**/*.exs"]` | File types triggering PR |
| file_patterns_to_skip | `["_build/", "deps/"]` | Patterns excluded from PR |
| tool_categories_requiring_pr | `["write", "delete", "modify"]` | Tool categories triggering PR |
| rate_limit_backoff_multiplier | 2.0 | Exponential backoff multiplier |
| max_retries_per_tool | 3 | Max retries for tool execution |
| periodic_rule_evaluation_interval | :every_commit | When to re-evaluate rules |
| :on_threshold | :immediate | Trigger PR when thresholds are exceeded |
| PR threshold mid-operation handling | Continue PR | Continue current PR, apply new threshold to next batch |

#### Security Module

- **Input sanitization**: `Haptic.Security.sanitize/1` for all user input
- **Null byte/unicode injection handling**: `Haptic.Security.sanitize/1` strips dangerous characters
- **Command injection prevention**: `Haptic.Security.run_cmd/2` with argument validation
- **Audit trails**: All sandbox boundary violations logged with full context
- **Sandbox isolation**: Extensions run in separate process with controlled access
- **SLO exceeded degradation behavior**: Automatic scaling or request queuing

#### Plugin API (v1 foundation)

- **Haptic.Plug behavior**: Plugin registration via behavior implementation
- **Hot reload**: Tool registration is hot-swappable via ToolRegistry
- **Sandboxed execution**: Plugins run in isolated process with restricted filesystem access
- **ExtensionManager**: Supervised lifecycle management for extensions
- **Extension threat model**: Process VM isolation (separate BEAM instance) vs supervisor tree with controlled access
- **v2 migration path for LiteLLM**: Config-based model provider routing with fallback chain
- **Error tuple nesting depth guidance**: Maximum 3 levels for error tuples to maintain clarity

#### Telemetry Hooks

- **Metrics collection**: Latency, error rates via telemetry
- **Trace logging**: Complete decision trace with structured metadata
- **Structured logging**: Logger with context for agent decisions

### Non-Functional Requirements

#### Performance SLOs

| Metric | Target | Measurement |
|--------|--------|-------------|
| Agent start time | <1 second | Time from CLI invocation to ready state |
| Token streaming latency | <100ms per token | Wall-clock per token received |
| Memory visualization update | <1 second | State change to UI render |
| Sandbox rule evaluation | <50ms | Per-operation rule check |
| PR rule evaluation | <20ms | Per-commit rule check |

#### Reliability

- **Supervision trees**: All agents and managers under OTP supervision
- **Hot-swap capability**: Tool registration updates without restart
- **Graceful degradation**: Fallback chain for inference failures
- **Lock management**: Per-agent lock files with 60-second timeout
- **Extension crash handling**: 3 automatic restarts, then disable with notification
- **Memory reconnection handling**: 5-minute state retention before cache invalidation
- **Partial retry failure handling**: Graceful degradation with partial results
- **Lock contention resolution**: Timeout-based release with exponential backoff retry

#### Security

- **No secrets in logs**: All logging excludes sensitive data
- **Command injection prevention**: Argument validation on all subprocess calls
- **Sandbox enforcement**: Filesystem access limited to sandbox boundary
- **Audit completeness**: All security events logged with context

#### Usability

- **Get started in <5 minutes**: Local models via Ollama
- **Cloud config in <15 minutes**: LiteLLM integration (v2) with fallback chain
- **CLI customization in <10 minutes**: Theme, tools, workflow
- **90% extension success**: Users can extend without core modifications

### Memory Manager
   - Decision tree storage and retrieval
   - Decision tree visualization endpoint
   - Throttled state updates (configurable batch/debounce/skip modes)
   - Memory reconnection handling: 5-minute state retention before cache invalidation

## In-Scope for v1

### Core Components

1. **Agent Supervisor (GenServer FSM)**
   - Configurable execution modes (Babysit, Delegate, Autonomous)
   - Sandbox management and boundary enforcement
   - State machine transitions with visual state exposure

2. **Tool Runner (Task.Supervisor)**
   - Parallel tool execution
   - Retry logic with exponential backoff
   - Category-based tool grouping

3. **Memory Manager**
   - Decision tree storage and retrieval
   - Tree visualization endpoint
   - Throttled state updates (configurable batch/debounce/skip modes)

4. **Sandbox Manager**
   - Git worktree creation and management
   - Per-agent isolated directories
   - Configurable PR rules enforcement
   - Lock management with timeout
   - Remote repository support (github.com, gitlab.com, etc.)
   - Partial retry failure handling: Graceful degradation with partial results

5. **Inference Gateway**
   - Ollama integration (local models)
   - Health check validation at startup
   - Confidence scoring
   - Fallback chain implementation

6. **PR Configurator**
   - Rule application at sandbox creation
   - Periodic rule evaluation (:every_commit, :every_n_minutes, :on_threshold)
   - PR creation triggers

7. **CLI Entry Points**
   - Execution mode configuration
   - Sandbox rule configuration
   - Tool registration interface

### Minimal Features

- Single-agent execution with Babysit/Delegate/Autonomous modes
- Git-backed sandbox with configurable PR rules
- Ollama-based inference with fallback chain
- Memory visualization via web panel
- Tool registry with parallel execution
- Structured error handling via Haptic.Error
- Security module with input sanitization
- Telemetry hooks for metrics

### Out-of-Scope for v1

| Feature | Reason | Future |
|---------|--------|--------|
| LiteLLM cloud integration | Local-first philosophy; simplify v1 | the v2-inference epic |
| Multi-agent orchestration | Complexity; single-agent focus | the v2-agents epic |
| External plugin system | Core extensibility first | the v2-plugins epic |
| Advanced delegation modes | Git sandbox as foundation | the v2-delegation epic |
| Multi-model routing | Single model per agent | the v2-routing epic |
| Web UI for agent management | CLI-first; web panel for memory only | the v2-dashboard epic |

## Success Metrics

### SLOs (Service Level Objectives)

| Metric | Target | Measurement Method |
|--------|--------|-------------------|
| Agent start time | <1s (p95) | `test/performance/agent_start_test.exs` |
| Token streaming latency | <100ms/token | `test/performance/token_streaming_test.exs` |
| Memory visualization update | <1s (p95) | `test/performance/visualization_test.exs` |
| Sandbox rule evaluation | <50ms/op | `test/performance/rule_evaluation_test.exs` |
| PR rule evaluation | <20ms/commit | `test/performance/pr_rule_test.exs` |
| User onboarding time | <5 minutes | `test/acceptance/onboarding_test.exs` |
| Extension success rate | >90% | `test/acceptance/extension_test.exs` |
| Babysit timeout | 24 hours | `test/sandbox/babysit_timeout_test.exs` |
| Sandbox creation failure | Graceful handling | `test/sandbox/sandbox_creation_test.exs` |
| Memory reconnection | 5 min retention | `test/memory/reconnection_test.exs` |
| Partial retry failure | Partial results | `test/tool/partial_retry_test.exs` |
| PR threshold mid-op | Continue PR | `test/pr/pr_threshold_test.exs` |

### Extension Success Rate

- **Definition**: 90% of extensions complete without requiring core modifications
- **Measurement**: Track extension attempts via telemetry; success = no core code changes needed
- **Target**: 90% for v1

### Quality Metrics

| Metric | Target | Method |
|--------|--------|--------|
| Test coverage | >80% | `test/coverage_report.exs` |
| Documentation completeness | All public APIs | `test/docs/api_doc_test.exs` |
| Error message clarity | User-tested | `test/quality/error_message_test.exs` |
| p95 latency measurement | <100ms | `test/performance/percentile_test.exs` |
| Error clarity testing | User-tested | `test/quality/error_clarity_test.exs` |
| Null byte injection | Sanitization | `test/security/injection_test.exs` |
| Extension crash | 3 restarts | `test/plug/crash_test.exs` |
| SLO exceeded | Degradation | `test/slo/degradation_test.exs` |
| Lock contention | Exponential backoff | `test/sandbox/lock_contention_test.exs` |
| Ollama health check | Fallback | `test/inference/health_check_test.exs` |
| v2 LiteLLM migration | Config routing | `test/inference/v2_migration_test.exs` |
| Remote repository | Git remote support | `test/sandbox/remote_repo_test.exs` |
| Error tuple depth | Max 3 levels | `test/error/tuple_depth_test.exs` |
| Tool discovery security | Signature verification | `test/tool/security_test.exs` |
| Extension threat model | Process isolation | `test/plug/threat_model_test.exs` |

## Technical Constraints

### Technology Stack

| Component | Requirement | Reason |
|-----------|-------------|--------|
| Runtime | Elixir 1.17+, OTP 26+ | Process isolation, supervision, message passing |
| Inference | Ollama 0.3+ | Local-first, zero-config portability |
| Packaging | Burrito | Single-binary distribution |
| Versioning | Git 2.39+ | Sandbox foundation |
| HTTP client | Tesla 1.11+ | Proven HTTP library |
| JSON | Jason 1.4+ | Standard Elixir JSON |
| Testing | stream_data 1.0+ | Property-based testing |
| Documentation | ex_doc 0.34+ | Generated docs |
| Telemetry | telemetry 1.2+ | Metrics collection |

### Architectural Constraints

1. **Elixir/BEAM Foundation**: Core agent loops use GenServer state machines; parallel execution uses Task.Supervisor; message passing for inter-process communication

2. **Human-in-Control**: Delegate Mode is primary workflow; humans configure sandbox rules then review changesets like PRs; agents stop and request help on boundary violations

3. **Git-Backed Sandboxing**: All agent work in git worktrees with dedicated branches; PR-style approval for final changeset; configurable PR behavior

4. **Local-First Inference**: Ollama mandatory for v1; system works offline; cloud inference deferred to v2

5. **Transparent Memory**: Memory visualizable as decision tree; agents expose state and goals; state persistence and retrieval

6. **Extensible CLI**: Plugin API via Haptic.Plug behavior; hot-reload tool registration; configurable CLI themes

### Implementation Constraints

- **Module naming**: `Haptic.{Domain}.{Component}` (e.g., `Haptic.Agent`, `Haptic.Tool`)
- **File organization**: `lib/haptic/{domain}/{component}.ex`
- **Function naming**: snake_case for public functions; verbs for actions, nouns for state
- **Error handling**: Return `{:ok, result}` or `{:error, reason}` tuples; use `with` for sequencing
- **Logging**: Logger with structured metadata; trace-level for agent decisions
- **Configuration**: `config/config.exs` with environment overrides; secrets via environment variables
- **Testing**: `test/` with ExUnit; property-based tests for state machines

### Directory Structure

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
│       ├── inference/      # Inference gateway (Ollama)
│       ├── security/       # Security module (sanitization, audit)
│       ├── plug/           # Plugin API (Haptic.Plug behavior)
│       └── cli/            # CLI entry points with mode configuration
├── test/
├── config/
├── _bmad-output/           # Planning artifacts
├── doc/                    # Architecture and API docs
└── scripts/                # Build and deployment scripts
```

### Edge Case Handling

- **Babysit timeout**: 24-hour escalation rule (human review required)
- **Sandbox creation failure handling**: Automatic rollback and error reporting
- **Memory reconnection handling**: 5-minute state retention before cache invalidation
- **Partial retry failure handling**: Graceful degradation with partial results
- **PR threshold mid-operation handling**: Continue current PR, apply new threshold to next batch
- **Null byte/unicode injection handling**: Input sanitization via `Haptic.Security.sanitize/1`
- **Extension crash handling**: 3 automatic restarts, then disable with notification
- **SLO exceeded degradation behavior**: Automatic scaling or request queuing
- **Lock contention resolution**: Timeout-based release with exponential backoff retry
- **Ollama health check failure handling**: Fallback to cached responses with degradation
- **v2 migration path for LiteLLM**: Config-based model provider routing
- **Remote repository support**: Support for git remotes (github.com, gitlab.com, etc.)
- **Error tuple nesting depth guidance**: Maximum 3 levels for error tuples
- **Tool discovery security evaluation**: Signature verification and sandboxed evaluation
- **Extension threat model**: Process VM isolation (separate BEAM instance) vs supervisor tree

## Decision Log

### v1 Decisions

| Decision | Rationale | Date |
|----------|-----------|------|
| Local-first with Ollama | Eliminates cloud dependencies, enables offline use | 2026-12-10 |
| PR-style sandbox approval | Matches veteran engineer expectations | 2026-12-10 |
| Single-agent focus | Reduces complexity for v1; orchestration deferred | 2026-12-10 |
| Supervisor tree for extensions | Simpler than separate VM; adequate isolation | 2026-12-10 |

### Post-v1 Roadmap

- **LiteLLM Integration**: Which cloud providers to support first? OpenAI, Anthropic, Bedrock?
- **Multi-Agent Orchestration**: What coordination pattern? Shared memory, message bus, or supervisor hierarchy?
- **Plugin Architecture**: Should plugins run in same VM or separate process? How to handle plugin updates?
- **Advanced Delegation**: Beyond git sandbox—what other isolation mechanisms?
- **Multi-Model Routing**: How to evaluate which model to use? Confidence scores, task type, cost?

---

**Open Questions Archive**: See `roadmap-haptic-v2.md` for post-v1 planning.

---

**Document Status**: Draft · Created 2026-12-10 · Next: Technical review and epic planning
