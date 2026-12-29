---
name: build-feature
description: Build or prototype a Den of Evil feature in Godot 4 from a description or optional plan step. Select designers, verify visible changes with game captures and run independent Codex and Claude Opus reviews for full builds.
---

# Build Feature

Start from the player's goal. For example, `$build-feature Let me redirect a walk to a chest without opening it` is a complete request. Do not require, search for or create a plan for ordinary requests.

Act as the coordinator. Spawn the project agents named below. Keep one writer active at a time, freeze edits throughout both reviews, and verify claims against actual changes and test output. The `implementer` owns gameplay and integration. Designers own their assigned deliverables. The `test_writer` owns tests. You own triage and any plan checkbox. Nobody stages, commits, stashes, switches branches or discards existing work.

Use the named roles in `.codex/agents/`. If an open session has not picked up a role, give a fresh general-purpose subagent the same assignment and have it read the matching TOML file and follow its `developer_instructions`. Keep the same ownership and read-only limits. Report any fallback and the actual model if known. If delegation is disabled, say which roles are unavailable and keep any local verification distinct from independent review.

## 1. Choose the scope

**Full build is the default.** Choose **prototype** at intake for `$build-feature prototype …` or when the user explicitly wants to try an idea before committing to it. A small change, an early-stage project or the absence of a written plan does not imply prototype mode. Include the mode in each assignment. Keep any checks the user explicitly requests in either mode.

Read root `AGENTS.md`, `docs/README.md`, `docs/architecture.md` and the relevant design pages. Inspect the game, project files, adjacent tests and available commands. Design pages describe intent. Check what exists before relying on an engine version, programming language, scene, test runner or subsystem. When asked to preserve assets or tune existing behavior, locate the originals first. If a necessary baseline is missing, report that gap and avoid fabricating replacements or claiming an improvement.

**Direct request.** Keep the original request and follow-ups as the specification. Identify the smallest complete change that delivers it. Derive observable acceptance checks from the requested behavior and agreed rules, including a failure or interruption case where relevant. State consequential assumptions and proceed. Ask only if a missing decision materially changes the intended behavior or there is no feature to identify. Do not wait for approval of a written specification.

**Prototype.** Identify one question the user can answer by playing, the interaction that exposes it and the quickest way to retry. For example, `$build-feature prototype Try a shorter recovery after a heavy swing` could use one target and a switch between the current and proposed recovery. Keep the work reversible and isolated from real saves and normal progression. Reuse existing content or label stand-ins. A stand-in can demonstrate an idea but cannot establish improvement over a missing original. Omit unrelated menus and final polish unless they are the experiment. If a plan is supplied for context, preserve its constraints and leave completion tracking alone.

**Full build of a named plan step only.** If the user points to a step, resolve its file and index (normally `plan/NNN-name/step-N.md` and the adjacent `index.md`). Accept a unique folder number or name. If the step is ambiguous, ask which one. If given a whole plan, offer the first eligible unticked step. Check completion and dependencies before editing. Stop for a completed step, unmet dependency or a step that requires publishing, account changes or a non-build task. Read the index, step and all “Read first” sources in full. Preserve the scope, design notes, binding interfaces, acceptance criteria, testing requirements and listed docs edits. Leave choices delegated to the implementer open. A conflict with a binding requirement needs a decision. A missing optional section does not.

Run `git status --short --untracked-files=all`, `git diff` and `git diff --cached`. Inspect relevant new files. Record existing work by path and, for shared files, by hunk. Preserve unrelated edits and exclude them from review. Clarify only consequential overlaps that cannot be separated. For work in progress, identify what remains. Route already implemented changes for review without rebuilding them.

**Check Godot first.** Before choosing an implementation for a prototype or full build, check whether the project's version of Godot already supports the required behavior through a built-in node, resource, setting or API. If the fit is unclear, consult the documentation for that version or run a small test. Use the built-in feature wherever it fits. In the brief, name what Godot handles and explain any gap that requires custom code.

Before editing, identify any baseline needed for a [visual comparison](references/visual-review.md) or [performance check](references/game-testing.md#performance-budgets). Have `test_writer` capture the original scenario when available and useful. For optimization requests, establish a repeatable real-time measurement before changing code. Keep performance runs separate from recordings.

Give each agent the same short brief in the conversation. Include the user's words, relevant source paths, behavior and exclusions, binding requirements, acceptance checks, any required tests or docs, and protected paths or hunks. Include plan paths only when supplied and have each agent read the originals. Keep sensitive and unrelated material out of external reviews.

## 2. Choose designers and build

Use the [designer responsibilities in AGENTS.md](../../../AGENTS.md) to identify decisions and deliverables the feature actually needs. Spawn each relevant designer by role without asking the user to select one. Only the coordinator dispatches agents. Reassess when the scope or actual changes reveal a new dependency.

- A change to a sword's damage calculation alone needs no designer. A new swing animation needs `character_designer`. A synchronized impact sound also needs `sound_designer`.
- For a new shortcut, `map_designer` specifies access, clearance and return travel. Add `environment_designer` if the doorway or its visual cues need work. A lighting change alone needs only the environment designer.
- For an object seen both on a bench and in hand, involve both visual designers. Agree on one shape, scale and level of detail, with one owner of the shared asset.

Give each selected designer the brief, the specific decision or asset they own and the constraints from other systems. Ask for the proposed change, dependencies and one observable check. Run independent read-only design tasks in parallel when useful. Pass required clearances, poses, event timing and material cues to dependent designers before they build. Use Godot 4 and `docs/audio.md` for playback. Browser-specific examples in the sound role do not change the target platform. For completed work, request read-only design review instead.

For interaction feedback, agree on what acknowledges the command, what confirms the outcome and which reactions can follow. Use [World Mood](../../../skills/world-mood/SKILL.md#let-the-world-answer-the-player) for physical responses. Include refusals or partial results where relevant. For example, if **Take All** moves one coin before the bag fills, the player should be able to tell what moved and what stayed. Keep the cues within scope and [compare their effect](references/game-testing.md#game-feel) in either mode.

Assign files before editing. Let designers produce their scoped assets or map data one writer at a time. Give `implementer` the decisions, asset paths, checks and ownership of integration, shared scenes, gameplay code and explicitly required test helpers. Order the work by dependency. Reserve tests and docs for later. Keep agent IDs for follow-ups. Verify changed files, handoffs and checks before review. If a binding requirement cannot be met, report the exact conflict and partial state before building on a changed contract.

## 3. Capture visible changes

For a visible change, have `test_writer` run a capture-only pass following [visual review](references/visual-review.md) before freezing the revision. Supply the setup and expected behavior. Record the actual game with screenshots for static states or a short clip or ordered frames for motion. Check the files show the requested action. Keep them outside the game project. Defer test edits to the test phase.

### Prototype exit

After the shared design, implementation and capture steps, have the implementer smoke-test the core interaction and retry. Inspect the capture yourself. Send blocking issues back to their owners. After fixes, repeat the affected checks and inspect new captures. Report how to launch, try and reset the prototype, link the evidence, name shortcuts and missing checks, and ask the one playtest question. Leave subjective judgment to the user. If it cannot run, say so explicitly.

End here unless the user requested further checks. Skip routine dual review, the full regression cycle, production docs and plan completion. Do not silently ship the experiment. When asked to turn the prototype into a full feature, treat it as work in progress. Revisit assumptions, remove or replace temporary shortcuts, integrate the result into normal play and run the full workflow.

## 4. Review the full build

Include the project's Godot version and the reasons for any custom implementation in both review briefs. Verify that Codex and Opus each report their own check for duplicated Godot functionality. If either omits it, ask that reviewer to complete the check.

Follow [the shared review brief](references/review-brief.md). Launch a fresh Codex `reviewer` and call the `claude_code` MCP server's `Agent` tool in parallel for a read-only Opus review. Use `codex-opus-reviewer` with `model` set to `opus` and `effort` set to `high`. Verify the resolved model and report missing reviewers explicitly. Give both the same scope, including relevant staged, unstaged and untracked work. Wait for actual reports or resolve failures as described there. Keep reviewers independent of each other's conclusions. Give the local reviewer access to the actual visual evidence. Treat confirmed visual defects like other findings. If the reviewed changes move underneath them, recheck the affected scope before triage.

## 5. Triage and fix

Merge duplicates by cause and location, keeping every source ID. Check each cited path, caller, scene connection and applicable rule yourself. Record one decision and reason for every finding.

| Decision | When to use it |
| --- | --- |
| Fix | Verified violations of the request, binding interfaces or agreed rules. Also fix reachable gameplay failures and severe rare outcomes such as lost saves, duplicated loot, crashes or blocked progression. |
| Hold | Resolving it would change a binding contract, settle contradictory requirements or extend the feature beyond the request. Name the decision needed. |
| Skip | Unverified claims, rare low-impact issues, preferences, unchanged pre-existing issues or explicitly deferred behavior. Route uncertain runtime risks to tests. |

Group issues whose fixes depend on each other. Send the highest-impact group first. Give the original owner the IDs, locations, evidence and shared cause. Coordinate cross-file fixes through the implementer and keep one writer active at a time. Verify each fix in the diff. Accept a justified rejection or return a disputed or incomplete fix once. Hold unresolved disputes and binding conflicts. Recheck interdependent fixes together. If a writer becomes unavailable, give a replacement the original brief, current state and remaining work.

## 6. Prove the result

Dispatch or resume `test_writer` with the brief, actual change list, designers' checks, relevant risks and fixes. Use [game testing](references/game-testing.md) to choose evidence. Account for each criterion and named case. A launch, a parse check or a green suite that discovered zero relevant tests cannot prove gameplay.

Check the report against captured output. Triage suspected production bugs as above. Have the responsible owner fix confirmed defects and the same test writer rerun affected cases plus regressions, serially. Return faulty tests to their author. Keep genuine failing assertions. Allow at most three test rounds including the initial run. Report unresolved bugs, unexplained failures and missing evidence explicitly.

Enforce a coverage target when specified. For reported gaps, ask for a reachable case or an explanation from the implementer. Never lower a target or add an exclusion to pass. When no target exists, account for behavior and risks exercised. Do not invent a percentage.

**Game feel belongs to the user.** Run the technical checks you can, including timing, event order and responsiveness. When a change affects how play feels, include a short playtest in the final report with a starting point, action and one neutral question. Leave subjective judgment open without pausing delivery. Only require player confirmation for completion when the request or plan explicitly requires it. Skip this prompt for changes with no perceptible effect.

If a fix changes anything visible, have the test writer recapture the affected views and the reviewer inspect the new evidence. For performance-sensitive work, have `test_writer` compare a separate real-time run with the baseline using the [performance budget guidance](references/game-testing.md#performance-budgets). Report stability at the 60 FPS minimum everywhere and the 120 FPS desktop goal separately.

## 7. Document and finish

**Every new feature in a full build requires a documentation update**, even when the existing docs are accurate or the plan lists no docs. After verification, have the implementer describe each feature in `docs/`. Explain what it does, how to use it and any important limits. Extend the most relevant page. If no page fits, create one and link it from `docs/README.md`. Correct outdated guidance and complete any edits specified by the plan.

Before marking the build complete, check each new feature against the updated docs and verified behavior. Link to the relevant sections in the final report. Keep examples, future options and implementation details distinct from agreed game rules.

Recheck status and all in-scope changes, including new files. Rerun the project's applicable final checks and verify their exit status, discovered cases and errors. If tooling, a device or a reviewer was unavailable, state exactly what remains unverified. Keep a required check open until there is evidence.

Only for a named plan step, tick its box when all acceptance criteria and required checks pass, required coverage and docs are complete, and no open bug, hold or required review remains. Preserve the index format and unrelated edits. If the index tracks status, set it to `built` once all steps are complete or `in progress` while others remain. If the completion checks fail, leave the box open and explain why. Direct requests finish without a plan update.

Report the player-visible result, designers involved and their contributions, changed files, assumptions, each criterion and its evidence, links to inspected final captures and observations, applicable performance comparisons, actual reviewers and missing reviews, every finding with decision and outcome, test counts and failures, documentation changes, remaining decisions and unverified checks. Include plan status only when applicable. Leave the changes uncommitted.
