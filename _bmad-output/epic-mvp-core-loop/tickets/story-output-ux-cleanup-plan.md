---
title: 'Output UX Cleanup'
type: feature
ticket: '14'
created: '2026-12-29'
status: built
baseline_revision: '368341b'
route: oneshot
route_source: auto
risk: low
review: quick
review_source: pinned
lenses_ran: []
review_loop_iteration: 0
context:
  - lib/haptic/cli/session.ex
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** MVP-REQ-14a, MVP-REQ-14b, MVP-REQ-14c

**Problem:** CLI output mixes protocol markers (`[done]`, `[ask]`), tool execution logs, and model responses together. Users can't tell what the agent is doing versus what it's answering.

**Approach:** Strip protocol tags from user-visible output, format tool execution cleanly with visual separators, and add a distinct header before the model's final answer.

</frozen-after-approval>

## Implementation Notes

Oneshot route: all changes in `lib/haptic/cli/session.ex`. The autonomous mode uses `chat_and_collect` (non-streaming), so the full response text is available for tag-stripping before display. Tool execution display and answer separation are in `do_process_autonomous_response`.

**Decisions:**
- Tag stripping only applies to autonomous mode (chat_and_collect). Streaming (babysit/delegate) still shows raw tags — fixing that would require buffering, which is a larger change.
- Added `log_tool_name/1` helper for clean tool headers alongside existing `log_tool_call/1`
- Fixed `strip_tags/1` regex to handle `[ask:user]...[/ask]` (different open/close tag pair)
- Added `{:error, reason}` clause to `log_tool_name` to prevent crash on unknown tools

## Verification

**Commands:**
- `mix test test/haptic/cli/session_test.exs` — all session tests pass
- `mix test` — full suite passes

## Plan Change Log

## Review Triage Log

| Finding | Verdict | Evidence |
|---------|---------|----------|
| strip_tags/1 [ask:user] backreference matches wrong closing tag | high — fixed | Regex `\[(done|ask|ask:user)\].*?\[\/\1\]` would look for `[/ask:user]` but actual closing tag is `[/ask]`. Fixed by handling `[ask:user]` in a separate pass before the backreference regex. |
| No test coverage for strip_tags/1 | low — rejected | Private helper tested indirectly via autonomous loop integration test. Primary verification is manual CLI observation per story spec. |
| No test coverage for answer header | low — rejected | Headers appear in CLI output during autonomous mode. Manual verification per story spec. Test infrastructure for CLI output assertions exists in the integration test. |
| process_tool_requests (babysit/delegate) still uses old format | low — deferred | Story scoped to autonomous mode UX. Babysit/delegate paths are different flows. Would be a separate change. |
| Streaming path still shows tags | low — deferred | Tag-stripping in streaming would require buffering, a larger change out of scope for this story. |
| log_tool_name/1 missing {:error, :unknown_tool} clause | medium — fixed | Added clause to prevent FunctionClauseError crash on unknown tool names. |
