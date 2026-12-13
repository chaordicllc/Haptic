---
type: brief
title: Planning & Architecture Brief
parent: none
---

# Planning & Architecture Brief

## Purpose
This brief defines the scope and direction for planning and architectural work on the Haptic project.

## Stakeholders
- Project maintainers
- Core developers
- Technical decision-makers

## Goals
- Establish clear project vision and technical direction
- Define system architecture and component boundaries
- Document development workflow and methodology
- Create a roadmap for initial development

## Success Criteria

### User Experience
- [ ] Users get started with local AI models in <5 minutes
- [ ] Users wire up to major cloud-hosted AI models in <15 minutes
- [ ] Users can rework CLI UI, theme it, and add additional tools in <10 minutes
- [ ] 90% of users can extend core components without framework modifications

### Architectural
- [ ] Clear project vision and core principles documented
- [ ] Architecture decisions recorded
- [ ] Development workflow defined
- [ ] Initial roadmap outline created

## Requirements

### Vision

**Problem**: Veteran software engineers struggle with AI agent frameworks that make decisions without sufficient transparency or control. They need to delegate work but remain deeply aware of what's happening, with clear guardrails and the ability to audit/intercept at any time.

**Solution**: Haptic is an Elixir/BEAM-based agentic AI harness that keeps engineers in full control while enabling smart delegation. It provides sub-tools that make agent behavior transparent and auditable.

**Who it serves**: Teams and individuals developing complex software systems using agentic AI — a competitor to Claude Code, but with human-in-control as the primary differentiator.

**What makes it unique**:
- **Delegate mode with configurable guardrails** — delegate tasks to run autonomously but sandboxed, with easy configuration
- **Transparent memory manager** — visual summary of the agent's decision tree, current actions, and goals
- **Git integration** — engineer always in control of what enters the repo, clear view of changesets from agent work
- **Extensible CLI** — code is easy to follow and understand, enabling deep customization

**Trade-offs**: Haptic prioritizes human review workflows over "fastest path" automation. This means:
- Developer energy focused on transparency features rather than minimal friction
- Sandbox patterns based on git/worktree isolation rather than runtime isolation
- Features that enable deep understanding may take longer than black-box automation

**Long-term vision**: Haptic will have helped lead a new appreciation for the importance of human control in complex software development even in the AI age — establishing a pattern where AI handles execution while humans maintain deep oversight, auditability, and control over every change.

**Outcome**: Engineers can delegate when appropriate while maintaining deep situational awareness and control over the entire development workflow.

### Technical Direction
- Elixir/BEAM foundation for process-based concurrency and supervision
- Local inference first (Ollama) with cloud path (LiteLLM) for later
- Git-based sandboxing and change visualization as core pattern
- Burrito packaging for zero-setup portability
- Transparent memory subsystem with tree visualization

### Constraints
- Open-source licensing
- Human-in-control philosophy
- Veteran engineer audience

### In Scope for v1
- Local AI models through Ollama
- Memory subsystem with visualization panel
- Sandboxing Git workflow and Git changeset visualization built-in
- Basic tool usage

### Out of Scope for v1
- Cloud model integration via LiteLLM (post-v1)
- Advanced delegation modes beyond sandboxed git workflow
- Multi-agent orchestration
- External tool plugin system

## Open Questions

### v1 Planning
- What's the exact MVP scope based on the in-scope items? Which features must ship vs. phase in?
- Which architectural patterns should guide the design? (GenServer state machines? Process-based message passing? Task supervision?)
- How should planning artifacts be structured in the codebase?

### Post-v1
- How does the extensibility story work for CLI themes and tools?
- What does the plugin architecture look like?
