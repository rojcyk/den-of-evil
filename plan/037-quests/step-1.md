# 37.1 · Record discoveries and show known quests in the journal

[37 · Quests and the journal](index.md)

**Depends on** — [18.3](../018-discoveries/step-3.md), [25.4](../025-villagers/step-4.md), [33.1](../033-progression/step-1.md)

## Implementation

Use stable character and quest IDs with small authored definitions for known clues, acceptance, objectives, outcomes and required NPCs. Feed committed NPC, letter, item, Examine, location, victory and world events into the same progress checks. Use generic test objectives. Keep the actual church quest for later.

Show active, completed and failed entries with known objectives, people, places, clues and rewards. Ask before accepting a commitment. Record a found clue without demanding acceptance. Show no undiscovered entries, numerical reputation or automatic routes.

## Acceptance checks

- Decline an offer and return later. Read a letter before speaking with the giver and observe a single known lead. Two discovery sources cannot duplicate it.
- Exercise talk, learn, examine, collect, reach, operate, defeat, deliver, rescue and restore with explicit test events. Honor early named victories, discoveries and lasting world changes. Start ordinary kill counts at acceptance unless authored otherwise.
- Verify known-only presentation with mouse and touch. No Perception or active quest cap. Completing a quest, discovering a secret or opening the journal creates no XP.
- Restore twice, change characters and retire a dungeon. Keep known facts and quest outcomes separate per character. An objective that requires possession still checks the current owner.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- church_discovery hearth_lever interaction_sim region_stream world_changes run_replacement ui_theme save_exit
```

## Documentation

Describe test objectives, discovery order and the journal. Update [npcs-and-quests.md](../../docs/npcs-and-quests.md), [interactions.md](../../docs/interactions.md), [platforms-and-ui.md](../../docs/platforms-and-ui.md).
