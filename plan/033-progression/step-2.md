# 33.2 · Award kill XP and level gains exactly once

[33 · Characters, levels and the passive tree](index.md)

**Depends on** — [30.1](../030-encounters/step-1.md), [33.1](step-1.md)

## Implementation

Use the final NPC outcome and stable credit identity from 30.1. Award base XP times the defeated NPC's level and rank factors once, including eligible neutral villagers. Read a tunable increasing XP table up to a configurable cap, initially 100. Keep character level independent of enemy level and floor difficulty.

Apply [each level gain](../../docs/progression.md#122-level-rewards) in one transaction with earned XP, threshold changes, maximum and current pools and unspent points. Show progress and unspent points without forcing allocation or travel.

## Acceptance checks

- An identical rat worth 5 awards 5 at character levels 1 and 50. Changing its rank or level changes XP. Award a neutral kill. A quest, secret, chest, new floor, broken door, practice reset or prevented death grants none.
- Level from 35/100 HP and 8/50 mana to 45/110 and 10/52 with one unspent point. Award multiple levels in one kill, test the exact cap boundary and never read beyond the table.
- Simulate a confirmed mutual kill at the next level threshold. Keep XP, point and maximum gains once. Current pool gains cannot revive a finally dead character. Verify the actual grave return in [36.4](../036-expedition/step-4.md).
- Re-enter the floor and replay the same final outcome after saving. No duplicate points or pool gains. Keep progress through dungeon retirement. Changing gear cannot replay the level increase.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- character_stats resource_pools vitals_checkpoint graveyard_practice run_replacement world_snapshot save_exit
```

## Documentation

Record the test table, cap, award timing and HUD behavior. Update [progression.md](../../docs/progression.md), [monsters.md](../../docs/monsters.md), [attributes.md](../../docs/attributes.md).
