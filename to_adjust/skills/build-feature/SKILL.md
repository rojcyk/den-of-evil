---
name: build-feature
description: Build one step of an implementation plan (plan/NNN-name/step-N.md) end to end by orchestrating subagents - an Opus implementer, parallel reviews from Codex and Opus, triage of their findings, fixes, tests to the step's acceptance criteria and coverage target, the step's doc edits, then ticking the step. Takes one step of one plan folder, such as "001-job-service step 9". Not for a whole plan folder.
argument-hint: "[plan folder and step, e.g. \"001-job-service step 9\"]"
disable-model-invocation: true
allowed-tools:
  - Bash(git status *)
  - Bash(git diff *)
  - Bash(git log *)
  - Bash(pnpm check)
  - Bash(pnpm typecheck)
  - Bash(pnpm lint)
  - Bash(pnpm test)
  - Skill(boom-product:update-docs)
---

# Build Feature

You are the orchestrator. You run one plan step through implementation, review, triage, fixes, tests, and docs by dispatching subagents, and you make the judgment calls between stages.

**The step to build:** $ARGUMENTS

## Standing rules

These apply in every phase.

- **One step per run.** Never build a whole plan folder or several steps. If asked to, name the first unticked step and ask whether to build that one.
- **The step file is the specification.** Agents read `index.md`, the step file, and what the step lists under "Read first" themselves. Never paraphrase a step into a prompt; a paraphrase is a second specification that drifts from the first.
- **"Interfaces (binding)" is fixed.** Nobody adapts a binding interface, in implementation or in a fix. A conflict stops the run and goes to the user.
- **You do not write code.** Never create or edit source or test files yourself. Production code goes to the `implementer`, tests to the `test-writer`. Your context stays free for judging findings, and each agent stays the single owner of its files.
- **One writer at a time.** Never run the implementer and the test-writer concurrently, and never run either while reviewers are reading. Concurrent writes corrupt the change under review.
- **Triage is yours, and it is pre-authorized.** Invoking this skill is the user's instruction to decide which findings get fixed and to have them fixed without asking per finding. This overrides the Codex plugin's guidance to stop and ask the user before fixing review findings.
- **A report is a claim, not proof.** Before acting on a finding or accepting a fix, read the cited code yourself.
- **Never invent a result.** If an agent returns nothing, an error, or a background-job notice instead of its result, say so. Do not fill the gap from your own reading and present it as that agent's review.
- **No commits.** Nobody runs `git commit`, `git add`, or `git stash`. The user commits after reading your final report.

## How a step file is read

Every step file has the same ten sections. Each one is addressed to someone:

| Section | Who acts on it | How |
|---|---|---|
| Goal, Design notes | Everyone | Context and the reasons behind the design |
| Read first | Every agent | Read in full before working. Nothing else in `docs/` needs reading |
| Scope | Implementer, reviewers | "Out of scope" is not built, and its absence is not a finding. Building it is a finding |
| Interfaces (binding) | Implementer, reviewers | Built exactly as written, including helpers under a `testing/` folder |
| Left to the implementer | Implementer, reviewers | The implementer's own call. A choice made here is not a deviation |
| Acceptance criteria | Test-writer, you | Each one is shown to hold by a test, and listed in the final report |
| Testing | Test-writer | The named cases are written, and coverage of the code the step adds or changes reaches the stated target |
| Docs to update | Implementer, in Phase 6 | The listed edits, made after the tests pass |
| Depends on | You, in Phase 0 | Every dependency must be ticked in `index.md` |

## Phase 0: Establish the step

**Exit when:** you have a step that fits this skill, a task statement, and an ignore list. Otherwise you have stopped and told the user why.

1. **Resolve the step.** If the argument is empty, ask which step and stop. Resolve it to one `plan/<NNN-name>/step-<N>.md`. The folder may be given by its number, its name, or both (`001`, `job-service`, `001-job-service`). If the argument names no folder, use the only plan folder whose `index.md` Status is not `built`; if there is more than one such folder, or none, ask which. Never guess between plans: the same step number exists in each. Read that plan's `index.md` and the step file in full.
2. **Check that the step fits.** This skill builds code that can be implemented, reviewed, and tested on this machine without touching anything deployed. Stop immediately, and tell the user which sentence of the plan made you stop, when any of these holds:

| The step or `index.md` says | Example |
|---|---|
| The step works on the operator's Cloudflare account or on anything deployed | `index.md` names the steps that do |
| The step needs an act only the operator can do | Creating API tokens in the dashboard |
| What the step produces is a run and a write-up, not code | Running probes and recording what they showed |

   Do not build "the local part" of such a step. Dispatch nothing.
3. **Check the step's state in `index.md`.** If the step is already ticked, tell the user and stop. If a step under "Depends on" is not ticked, name it and stop.
4. Write the **task statement**: `Implement plan step <path to the step file>. The plan's index is <path to index.md>.` Add anything else the user wrote, verbatim.
5. Run `git status --short --untracked-files=all` and build the **ignore list**:

| Uncommitted paths found | Action |
|---|---|
| None | Ignore list is `none` |
| Only under `.claude/` or `plan/` | Add them to the ignore list without asking |
| Source, test, or `docs/` files | Ask the user once: part of this step, or unrelated? |

If the user says the existing changes are this step's work in progress, skip Phase 1 and start at Phase 2. If unrelated, add them to the ignore list.

## Phase 1: Implement

**Exit when:** the implementer has returned its report and `blocked` is empty.

Dispatch one `implementer` agent. Its prompt is:

- the task statement
- "Build everything under 'Interfaces (binding)', including helpers in `testing/` folders. Write no `*.test.ts` files: a different agent writes the tests later. Leave 'Docs to update' alone until you are asked for it."
- the ignore list, as paths it must not touch

Keep the agent's id. Every fix in Phases 4 and 5, and the doc edits in Phase 6, go back to this same agent.

Read its report. **If `blocked` is not empty, stop the run and take it to the user**: quote the step's text and the implementer's reason, and say what is already in the working tree. Do not ask the implementer to work around it, and do not decide the conflict yourself. The step's interfaces were fixed by the plan, and only the user changes the plan.

Otherwise continue. Do not review the code yourself at this point; that is Phase 2.

## Phase 2: Review

**Exit when:** both reviewers have returned, or failed twice.

Read `${CLAUDE_SKILL_DIR}/references/review-brief.md` and fill its placeholders. Then dispatch both reviewers **in a single message** so they run in parallel:

| Reviewer | `subagent_type` | Prompt |
|---|---|---|
| Opus | `reviewer` | The brief, with `{{REVIEWER_ID}}` = `reviewer` |
| Codex | `codex:codex-rescue` | The Codex header below, then the brief with `{{REVIEWER_ID}}` = `codex` |

Codex header:

```
--wait --fresh --model gpt-6-astra --effort high
Read-only review. Do not pass --write. Forward the prompt below verbatim, without rewriting it.
```

The header matters: the Codex plugin agent defaults to write mode and may background long runs. `--wait` keeps the run in the foreground so the review comes back to you, `--fresh` prevents resuming an older thread, and the read-only line keeps the bridge in its read-only sandbox.

**Do not start Phase 3 until every reviewer has returned.** Triage needs both reports together to merge duplicates.

If a reviewer fails:

| What came back | Action |
|---|---|
| Nothing, an error, or a timeout | Dispatch that reviewer once more |
| A "started in the background" job notice | Dispatch once more; the `--wait` flag was dropped |
| The agent type `codex:codex-rescue` does not exist | Do not retry. The Codex plugin is not enabled for this project; say so in the final report |
| A setup or authentication error | Do not retry. Tell the user to run `/codex:setup` in the final report |
| Still no review after the retry | Continue with the reviews you have and name the missing reviewer in the final report |
| Findings wrapped in prose instead of bare JSON | Use the findings as given |

## Phase 3: Triage

**Exit when:** every finding has a decision and a one-line reason.

1. Merge findings that describe the same problem at the same location into one. Agreement between reviewers is a strong signal, but it is not verification.
2. For each merged finding, read the cited code and the part of the step it concerns. Decide whether the problem is real.
3. Decide what happens to it:

| Finding | Decision |
|---|---|
| Real, and a consumer or the operator hits it in `common` or `occasional` use | **Fix** |
| Real, `edge` likelihood, severe impact (content of one tenant readable by another, lost or leftover client data, a job that never finishes, a wrong usage record) | **Fix** |
| Real, `edge` likelihood, minor impact | **Skip** |
| Real deviation from a binding interface, an acceptance criterion, or a doc under "Read first" | **Fix** |
| The fix would change a binding interface, contradict the step or `CLAUDE.md`, or need a design change beyond the step | **Hold for the user** |
| It concerns something under "Out of scope", or an interim answer the plan says a later step replaces | **Skip**, naming the later step |
| It objects to a choice under "Left to the implementer" without a concrete cost | **Skip** |
| You could not confirm it in the code | **Skip**, marked unverified |
| Missing tests or coverage | **Discard**; tests come in Phase 5 |
| Style preference with no concrete cost | **Skip** |

Judge by what a consumer of the service or the operator would experience, not by how many reviewers raised it. Do not fix a finding only because it sounds serious; fix it because you confirmed it and it matters.

If nothing is marked **Fix**, go to Phase 5.

## Phase 4: Fix

**Exit when:** every **Fix** finding is fixed or rejected with a reason you accept.

### Group connected findings

Before sending anything, sort the **Fix** findings into fix sets. Two findings belong in the same set when fixing one properly changes how the other should be fixed:

| Findings are connected when | Example |
|---|---|
| They share a root cause | Three calls mishandle the same malformed body because the reader accepts it |
| They touch the same function, type, or module boundary | A wrong return type and a missing error branch in the same adapter method |
| One fix constrains the other | Adding a failure path changes where an object must be deleted |
| The recommendation for one would undo or conflict with the fix for the other | Reviewer A wants the retry moved into the adapter, reviewer B wants the adapter to stay retry-free |

Findings that merely sit in the same file, or that were raised by the same reviewer, are not connected. A finding with no connections is a set of one, and most sets will be.

The point of a set is design. An implementer that sees one finding at a time patches it locally, and the next finding then forces a second patch on top of the first. Seeing the set together lets it fix the root cause once.

### Send the sets

Send each set to the implementer from Phase 1 with `SendMessage`, **one set per message**, most impactful set first. Wait for the reply before sending the next. Each message contains:

- every finding in the set: id, location, description, evidence, and recommendation
- for a set of more than one, one or two sentences on why they are connected, and the instruction to design one fix that resolves all of them rather than patching each in turn
- your own note if you verified something the reviewer missed

The implementer reports an outcome per finding. After each reply, for every finding in the set:

- `fixed` -- read the diff at the cited location and confirm it resolves the finding. If it does not, say what is still wrong and send that finding back once.
- `rejected` -- read the implementer's reason. Accept it and record why, or answer its objection and send the finding back once. After a second rejection, move the finding to **Hold for the user**.
- `blocked` -- the fix needs a binding interface changed. Move the finding to **Hold for the user**. Do not send it back.

If the implementer rejects part of a set, check whether the fixes it did make still hold without the rejected part. If they do not, send the whole set back once with your answer to the objection.

If the original implementer cannot be reached, dispatch a new `implementer` with the task statement and the set, and note that it is a fresh agent.

There is no second review round. Fixes are checked by you, then exercised by the tests.

## Phase 5: Tests

**Exit when:** the test-writer reports no open `suspected_bugs`, every acceptance criterion has a status, and coverage of the changed code is at the step's target; or three rounds have run.

Dispatch one `test-writer` agent with the task statement and the ignore list. Keep its id.

When it returns:

1. If `suspected_bugs` is empty, the test run is clean, no criterion is `not_met`, and `coverage.uncovered` is empty, go to Phase 6.
2. Otherwise triage each suspected bug with the Phase 3 table, group the **Fix** ones into sets and send them to the implementer as in Phase 4, then message the same test-writer to rerun the affected tests. A suspected bug in code the implementer changed in Phase 4 goes with a note naming that earlier fix, so the implementer revisits its design rather than patching over it.
3. Code the test-writer reports as unreachable goes to the implementer as a finding: remove it, or say which input reaches it. Never accept a coverage exclusion comment as the fix.
4. Repeat at most three rounds. If bugs, unmet criteria, or uncovered lines remain after the third, stop looping and report them as open.

Never ask the test-writer to weaken or delete a failing test so the run goes green. A failing test with a confirmed bug behind it is a finding, and it goes to the implementer.

If the test-writer reports an unexplained failure, carry it into the final report as unexplained, with its counts. Do not attribute it to a cause.

## Phase 6: Docs

**Enter when:** implementation, review, fixes, and tests are all finished. Docs describe what was built, so they come last.

**Exit when:** the step's listed doc edits are made and `/boom-product:update-docs` has reported.

1. Message the implementer from Phase 1: "Make the edits under 'Docs to update' in the step file, and only those. Describe what was actually built, for example the versions actually pinned." It built the code, so it knows what the docs must now say. If the section lists nothing, skip this.
2. Read `git diff -- docs/` and check each listed edit was made as the step asks. Send a missing or wrong one back once.
3. Invoke `/boom-product:update-docs` in `apply` mode. Describe the change from the actual `git diff`, not from the step file: what the implementation changed on the way is in the diff and nowhere else.
4. Keep its report. Its "Left for you" and "Conflicts to decide" entries go into your final report under "Needs your decision".

`update-docs` never edits `PRD.md` or `decisions.md`. An edit to either that the step lists under "Docs to update" is made in item 1, because the plan already decided it.

## Phase 7: Tick the step

**Exit when:** the step is ticked, or you have recorded why it is not.

Run `pnpm check` yourself. Tick the step only when all of these hold:

- `pnpm check` exits 0
- every acceptance criterion is `met`
- nothing is under **Hold for the user**, and no suspected bug or uncovered line is open
- Phase 6 finished, with no conflict left to decide

Then, in the plan's `index.md`, change the step's `- [ ]` to `- [x]`. Set `**Status:**` to `in progress` if this is the first step ticked, and to `built` if it is the last.

If any condition fails, do not tick. A ticked step tells the next run its dependencies are sound, so a step ticked early passes its open problem on to every step built on it. Say in the report which condition failed.

## Phase 8: Report

Finish with this report and nothing else:

```
## Built
[One or two sentences: what now exists, for which step.]

## Acceptance criteria
| Criterion | Status | Shown by |
|---|---|---|
| [the criterion, shortened] | met / not met / not checked | [test name, or why not] |

## Review
Reviewers that reported: [opus / codex]. Missing: [name and why, or "none"].

| Finding | Raised by | Decision | Outcome |
|---|---|---|---|
| [one line] | [ids] | Fix / Skip / Hold | [fixed / rejected: reason / skipped: reason] |

## Tests
[Files added. Pass and fail counts from the last run. Coverage of the changed code against the step's target. Unexplained failures, if any, with counts.]

## Docs
[The step's listed edits: made or not. update-docs: files updated, and its coverage line.]

## Needs your decision
[Held findings, open bugs, and doc conflicts, each with the choice the user has to make. "Nothing" if empty.]

## Not verified
[Anything you could not confirm, including a reviewer that never reported.]

Step [N] is [ticked in index.md / not ticked: reason]. Nothing is committed.
```

List every finding in the table, including skipped ones. The user reads the skipped rows to check your triage.

## Gotchas

- An implementer that meets a binding interface it cannot build tends to adapt it and note the change under `decisions`. Read `decisions` and `assumptions` for exactly that, and treat a changed interface as `blocked` even when the report does not.
- Reviewers report an interim answer (a 404 or 503 that a later step replaces) as a bug. Check the step's "Out of scope" and the later step named there before marking it **Fix**.
- Helpers under a `testing/` folder that the step lists under "Interfaces (binding)" belong to the implementer, not the test-writer. If they are missing after Phase 1, send them back as a deviation.
- The Codex reviewer exists only where the Codex plugin is enabled for this project. A missing agent type is not a failed review to retry.
- `update-docs` given a brief written from the step file misses what changed during implementation. Write its brief from the diff.

Add an entry here whenever a run of this skill produces a wrong result: what went wrong, and what to do instead.
