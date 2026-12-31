# 26.4 · Return to Ashwick with a one-way scroll

[26 · Dungeon instances and floor travel](index.md)

**Depends on** — [26.2](../026-dungeon-lifecycle/step-2.md), [24.3](../024-consumables/step-3.md), [21.2](../021-health-and-damage/step-2.md)

## Implementation

Use the preferred one-way portal design on playable church floors. Begin a three-second cast on the gameplay clock. Movement or incoming damage cancels the cast. Recheck the item, origin and destination before committing. A successful return consumes one scroll and leaves the active dungeon intact. There is no return portal.

Make a fixed test supply available without setting vendor prices or drop odds. Keep the ability usable in a boss fight. Once encounters exist, a successful escape must also restore the undefeated boss to full health. No boss implementation belongs in this step.

## Acceptance checks

- Walk or apply a controlled damaging hit just before completion. The scroll remains and the next attempt starts from zero. Pausing freezes the cast.
- A missing destination or a changed item cancels safely. A save during preparation restores a complete departure or arrival state without repeating the cast.
- Complete the trip, restart and re-enter by church stairs. The scroll is spent once, emptied chests remain empty and there is no shortcut back to the casting tile.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory interaction_sim dungeon_preparation dungeon_travel save_exit world_snapshot
```

## Documentation

Explain casting, interruptions, failed travel, re-entry and the future boss handoff. Update [dungeon.md](../../docs/dungeon.md), [items-and-loot.md](../../docs/items-and-loot.md), [interactions.md](../../docs/interactions.md).
