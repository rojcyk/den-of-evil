# Independent code reviews

## Dispatch from Codex

Give the reviewers the same frozen revision, request, checks and scope. Fill the fields below, including relevant staged, unstaged and untracked changes. Keep the reviewers' conclusions independent.

- **Codex** — spawn the project agent `reviewer` with the filled brief and local capture paths. Label this report `codex`.
- **Opus** — call the `Agent` tool on Codex's `claude_code` MCP server in parallel. Use the dedicated `codex-opus-reviewer` defined in `~/.claude/agents/codex-opus-reviewer.md`. This is a Claude Code agent, separate from Codex's own subagents.

## Send the Opus request

Find the MCP tool by server and tool name in this session. Check that the dedicated agent is listed with only `Read`, `Glob` and `Grep`. The Codex server allowlist controls which MCP tools are exposed. The Claude agent's own allowlist restricts its work. Do not substitute a general-purpose agent, a shell command or a plugin.

Codex gathers the scoped diff because the reviewer cannot run Git. Include the project root, relative paths, the relevant diff with sufficient context, deletions and new text files. Name the allowed source and design files for further reading. On shared files, supply only relevant hunks and restrict inspection to the supplied excerpts. Keep credentials, unrelated changes, private saves and local captures out of the request. Mark visual evidence local only. For a large change, split the review into self-contained parts and account for every part.

Call the tool with the following arguments. Replace the prompt placeholder with the filled brief and the scoped review material as text.

```json
{
  "subagent_type": "codex-opus-reviewer",
  "model": "opus",
  "effort": "high",
  "description": "Review game feature changes",
  "prompt": "<filled review brief and scoped changes>"
}
```

## Verify both results

Read the MCP result, decoding the JSON inside a text content block if needed. Require a completed response, `agentType` equal to `codex-opus-reviewer`, an Opus `resolvedModel` and a substantive review in the inner `content`. Check that any `toolsUsed` are within the read-only list. Record the resolved model with the report. An explicit no-findings result with inspected scope counts. An echoed prompt, a job notice or an unverified model does not. Flag missing context or any unexpected tool use.

Wait for actual results before triage. Retry an empty response or transient error once after the first run ends. For a missing MCP tool, check `codex mcp get claude_code` and whether a fresh Codex session is needed. For authentication failures check `claude auth status` without exposing account details. Leave sign-in and configuration changes outside feature runs. Continue with available findings and name any missing reviewer and reason. If neither reviewer responds, perform a clearly labeled local inspection and disclose both gaps. Respect any explicit requirement for a completed independent review.

## Brief to send

> Review the following Den of Evil change read-only. Do not edit files, run the engine, import resources, start builds, delegate or run tests.
>
> **Feature and checks** — {{REQUEST_AND_CHECKS}}
>
> **Sources** — {{DESIGN_AND_OPTIONAL_PLAN_PATHS}}
>
> **Changes to review and exclusions** — {{FILES_AND_HUNKS}}
>
> **Visual checks and available evidence** — {{EXPECTED_VIEWS_AND_ACCESSIBLE_CAPTURES}}
>
> Read root `AGENTS.md`, `docs/README.md`, `docs/architecture.md` and the relevant sources. Where access is limited to supplied excerpts, use those and identify any gaps. If a step is named, read its index, original step and “Read first” documents. Apply the relevant designer instructions for any assets under review. Treat the request and agreed behavior as requirements. Distinguish examples, optional enhancements and explicitly deferred work.
>
> Inspect accessible screenshots or video frames against the requested behavior. Identify each inspected file and what it shows. Cite the frame, timestamp or screen region for visible defects. If you cannot open the evidence, say what was unavailable and continue the code review. Do not claim visual verification based on a filename or someone else's account.
>
> Inspect the scoped changes, including staged, unstaged and new files. When reviewing via Claude Code MCP, use the supplied diff and only the permitted file reads. Do not run Git. Follow callers, scenes, resources and signal connections. Flag missing required behavior, unrequested scope, changed binding names or behavior (including required helpers), contradictions and newly introduced regressions. Reserve test coverage and scheduled doc edits for later phases. Respect choices left open unless there is a concrete cost.
>
> **Check for duplicated Godot functionality.** Independently compare the scoped implementation with the built-in nodes, resources, settings and APIs available in the project's Godot version. Flag each avoidable duplication as a maintainability finding even when gameplay works. Cite the location, name the native feature, explain which code it can replace while preserving behavior and identify any game-specific logic that must remain. If the fit is uncertain, state what needs verification. If you find no duplication, say what you checked.
>
> Follow the player's input through simulation to feedback. Try to break an assumption by changing the timing, blocking the route, replacing the command, pausing, reloading the scene or changing the viewport. Select cases that apply to this change. Check for duplicate or stale outcomes and a path to recovery. Explain how the player reaches the problem. Keep guesses about feel, performance or device behavior separate from demonstrated failures.
>
> Return findings in descending confidence. For each include a local ID, category, confidence from 0 to 100, likelihood (common, occasional or edge), path and line or scene node, violated requirement, concrete trigger, supporting evidence, player impact and suggested correction. Report findings at 70 or higher only. Record material uncertainties separately with the runtime check needed. If none qualify, say so and identify what you inspected.
