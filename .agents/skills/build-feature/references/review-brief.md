# Independent code reviews

## Dispatch from Codex

Give the reviewers the same frozen revision, request, checks and scope. Include relevant staged, unstaged and untracked changes. Use repository-relative paths for source files. Keep the reviewers' conclusions independent.

- **Codex** — spawn the project agent `reviewer` with the filled brief and local capture paths. Label this report `codex`.
- **Opus** — require an official plugin published by Anthropic or OpenAI that supports read-only Opus reviews from inside Codex. No such plugin is configured. Report Opus as unavailable and continue the local review. Do not install or invoke a community plugin. [OpenAI's Codex plugin for Claude Code](https://github.com/openai/codex-plugin-cc) runs Codex from Claude Code and cannot provide this review.

Keep credentials, unrelated changes, private saves and local captures out of external reviews. Never install software, change global settings or sign in as part of a feature run.

Wait for actual results before triage. Retry an empty response or transient failure once after confirming the first run ended. For a missing reviewer, authentication failure or unsupported model, continue with available findings and name the gap. Never relabel a Codex review as Opus. If neither reviewer responds, perform a clearly labeled local inspection and disclose both gaps. Respect any explicit requirement for a completed independent review.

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
> Read root `AGENTS.md`, `docs/README.md`, `docs/architecture.md` and the relevant sources. If a step is named, read its index, original step and “Read first” documents. Apply the relevant designer instructions for any assets under review. Treat the request and agreed behavior as requirements. Distinguish examples, optional enhancements and explicitly deferred work.
>
> Inspect accessible screenshots or video frames against the requested behavior. Identify each inspected file and what it shows. Cite the frame, timestamp or screen region for visible defects. If you cannot open the evidence, say what was unavailable and continue the code review. Do not claim visual verification based on a filename or someone else's account.
>
> Inspect status, staged and unstaged diffs, and the contents of relevant untracked files. Follow callers, scenes, resources and signal connections. Flag missing required behavior, unrequested scope, changed binding names or behavior (including required helpers), contradictions and newly introduced regressions. Reserve test coverage and scheduled doc edits for later phases. Respect choices left open unless there is a concrete cost.
>
> Follow the player's input through simulation to feedback. Try to break an assumption by changing the timing, blocking the route, replacing the command, pausing, reloading the scene or changing the viewport. Select cases that apply to this change. Check for duplicate or stale outcomes and a path to recovery. Explain how the player reaches the problem. Keep guesses about feel, performance or device behavior separate from demonstrated failures.
>
> Return findings in descending confidence. For each include a local ID, category, confidence from 0 to 100, likelihood (common, occasional or edge), path and line or scene node, violated requirement, concrete trigger, supporting evidence, player impact and suggested correction. Report findings at 70 or higher only. Record material uncertainties separately with the runtime check needed. If none qualify, say so and identify what you inspected.
