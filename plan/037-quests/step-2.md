# 37.2 · Fail unfinished quests when a required NPC dies

[37 · Quests and the journal](index.md)

**Depends on** — [30.1](../030-encounters/step-1.md), [37.1](step-1.md)

## Implementation

Use the final death record for each required NPC. Close any pending interaction. Before an offer, make the quest permanently unavailable without revealing hidden content. Mark known unfinished quests as failed, show the reason and remove any pending grant. Keep completed entries and already earned rewards. No replacement NPC or alternate hand-in follows a required death.

Keep unrelated witnesses independent. Reject content that requires an otherwise killable quest giver for mandatory dungeon traversal.

## Acceptance checks

- Test death before discovery, after a known clue, after acceptance, during a hand-in and after completion. A pending transfer cancels. A committed transfer stays complete. No repeated loss, XP payout or lesson.
- Test a quest requiring two people. Losing either fails it. An unrelated NPC death, taking damage without dying, a prevention or a resurrection phase is not final death.
- Restart, leave and return, die underground and replace the run. The same NPC remains dead and the failed quest cannot be reactivated or issue a replacement item.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- interaction_sim world_changes dungeon_travel run_replacement expedition_autosave save_exit
```

## Documentation

Show the recorded failure and the order relative to final death. Update [npcs-and-quests.md](../../docs/npcs-and-quests.md), [entities.md](../../docs/entities.md), [world-plan.md](../../docs/world-plan.md).
