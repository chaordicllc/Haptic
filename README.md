# Haptic

An open-source Elixir/BEAM-based agentic AI harness built for veteran software engineers who believe the human should be in full control, but that AI can help us enormously.

## Overview

Haptic provides a dual-path inference architecture:
- **Local path (Ollama)**: Fast, offline-capable for high-frequency tasks
- **External path (LiteLLM)**: Heavy reasoning with massive context windows

Built with Elixir/OTP for concurrency, process-based streaming, and parallel tool execution. Distributable as a zero-dependency native binary via Burrito.

## Key Capabilities

- Dual-path inference: Local Ollama for fast tasks, LiteLLM for heavy reasoning
- Hardware-aware local execution with model swapping and VRAM inspection
- Zero-setup portability via Burrito single-binary distribution
- Human-in-control with AI assistance

## Development

Haptic uses the [BMad Method](https://bmadcode.com) for AI-assisted planning, design, and development.

## Tech Stack

- **Language**: Elixir & Erlang/OTP
- **Local inference**: Ollama
- **External models**: LiteLLM
- **Packaging**: Burrito

## License

MIT
