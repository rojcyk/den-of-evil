# 26.4 · Return to Ashwick with a one-way scroll

[26 · Dungeon instances and floor travel](index.md)

**Depends on** — [26.5](step-5.md), [24.3](../024-consumables/step-3.md), [21.2](../021-health-and-damage/step-2.md)

## Implementation

Use a [Scroll of Escape](../../docs/dungeon.md#getting-back-to-ashwick) on playable church floors. Tell the player that escape closes the run and forfeits everything left underground. Begin a three-second cast on the gameplay clock. Movement or incoming damage cancels the cast. Recheck the item, origin and destination before committing. A successful cast returns to Ashwick, spends exactly one scroll, retains the rest of the backpack including gold, and retires the whole dungeon. There is no return portal.

Share the run retirement logic from [26.3](step-3.md) and checkpoint path from 26.5. Preserve the Ashwick-only guard on the test replacement command. Commit travel, payment and retirement together. Isolate old floor IDs, contents, pending effects and delayed callbacks. Preserve equipped gear, permanent routes, stash and village state. Walking home keeps the run. Future waypoint travel does too.

Make a fixed test supply available without setting vendor prices or drop odds. Keep the ability usable in a boss fight. [30.3](../030-encounters/step-3.md) will connect stun interruption and retire the encounter with the run. Pass the successful return through the ordinary transition path for [26.6](step-6.md). No boss implementation belongs in this step.

## Acceptance checks

- Walk or apply a controlled damaging hit just before completion. The scroll remains and the next attempt starts from zero. Pausing freezes the cast.
- A missing destination or a changed item cancels safely. A save during preparation restores a complete departure or arrival state without repeating the cast.
- Escape, restart and re-enter by church stairs. The next descent has a different run ID. Old doors, chest records, abandoned items and pending drops are gone. Keep carried copies, equipped bags and permanent routes. Contrast with the same walk home by stairs, where the original emptied chest and abandoned items remain.
- Fail destination preparation or interrupt the write. Recover a coherent pre-escape or post-escape checkpoint, never an old run with a charged scroll or a free successful trip.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory interaction_sim dungeon_preparation dungeon_travel run_replacement expedition_autosave save_exit world_snapshot
```

## Documentation

Explain casting, interruptions, failed travel, re-entry and the future boss handoff. Update [dungeon.md](../../docs/dungeon.md), [items-and-loot.md](../../docs/items-and-loot.md), [interactions.md](../../docs/interactions.md).
