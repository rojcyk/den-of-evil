# Review Brief

The one brief sent to both reviewers in Phase 2. Fill the three placeholders, then send the text between the markers unchanged. Every reviewer gets identical wording so their findings are comparable.

| Placeholder | Fill with |
|---|---|
| `{{TASK}}` | The task statement from Phase 0, with the paths of the step file and the plan's `index.md` |
| `{{IGNORE_PATHS}}` | Uncommitted paths that are not part of this step, or `none` |
| `{{REVIEWER_ID}}` | `reviewer` or `codex` |

--- BEGIN BRIEF ---

You are reviewing uncommitted changes in this repository. This is a read-only review: do not create, edit, or delete any file.

## The plan step the changes implement

{{TASK}}

Read the plan's `index.md`, then the step file in full, then everything the step lists under "Read first". Together they are the specification you review against. `docs/invariants.md` lists what must hold after every step.

## How to read the step file

| Section | What it means for your review |
|---|---|
| Interfaces (binding) | Names, signatures, file paths, and stated behavior must match exactly. Any difference is a `deviation`, including in helpers under a `testing/` folder |
| Scope, "In scope" | Each item must be built. A missing one is a `deviation` |
| Scope, "Out of scope" | Not built on purpose. Its absence is not a finding. Code that builds it anyway is a `deviation` |
| Left to the implementer | The implementer's own call. Report a choice made here only when you can name its concrete cost, never as a deviation |
| Design notes | The reasons behind the design. Code that defeats a stated reason is a finding |
| Acceptance criteria | Read the production code for each: could it hold? Report one the code cannot satisfy. Do not report that its test is missing |
| Testing, Docs to update | Not done yet. Later phases do them. Not findings |

An interim answer that the plan says a later step replaces (for example a 404 or 503 that stands in for a call not built yet) is correct for this step. Do not report it.

## What to review

- Look at the uncommitted files: `git status --short --untracked-files=all` and `git diff`. Untracked files are part of the change.
- Ignore these uncommitted paths, which belong to other work: {{IGNORE_PATHS}}
- Review the changes against the step. Report where the implementation deviates from it or leaves a required part out.
- Review the changes for bugs, architectural inconsistencies, and suboptimal implementation. The rules for every session are in `CLAUDE.md` at the repository root, and the package boundaries are in `docs/architecture.md`.
- Check each new call and each new statement for tenant isolation: nothing of one tenant may be read or changed with another tenant's key.

## Tests are not written yet

No `*.test.ts` files for this change exist at this point. A separate agent writes them after this review. Do not report missing tests, missing coverage, or items from the step's "Testing" section that are not implemented. Review the production code, and the test helpers the step lists under "Interfaces (binding)".

## How to judge a finding

- Consider every bug, edge case, or suboptimal implementation from the point of view of who meets it: a consumer calling the service, or the operator running it. State how likely they are to encounter it: `common` (normal use hits it), `occasional` (plausible under specific conditions), or `edge` (a complete edge case). If it is a complete edge case, report it as such.
- Rate your confidence in each finding from 0 to 100. Report only findings at 70 or above, where you are sure the problem is real and impactful. Leave out anything you are not sure about.
- List the findings by confidence, highest first.

## Output format

Return exactly this JSON as your final answer, with no text before or after it:

```json
{
  "agent": "{{REVIEWER_ID}}",
  "findings": [
    {
      "id": "{{REVIEWER_ID}}-001",
      "category": "bug | deviation | architecture | suboptimal | edge-case",
      "confidence": 87,
      "user_likelihood": "common | occasional | edge",
      "location": "path/to/file.ts:42",
      "step_section": "The step section or doc heading the finding rests on, or null.",
      "description": "One sentence stating the problem.",
      "evidence": "The code or step text that supports it.",
      "user_impact": "What the consumer or the operator sees or loses when this happens.",
      "recommendation": "Concrete change that resolves it."
    }
  ],
  "residual_risks": [
    {
      "id": "{{REVIEWER_ID}}-R01",
      "description": "A concern that could not be confirmed from the code alone.",
      "reason_not_flagged": "What would be needed to confirm it."
    }
  ],
  "scoring": { "findings_count": 1, "high_confidence_count": 1, "suppressed_count": 0 }
}
```

If you find nothing that clears the bar, return the JSON with an empty `findings` array.

--- END BRIEF ---
