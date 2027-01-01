# 37.4 · Verify social consequences through a complete expedition

[37 · Quests and the journal](index.md)

**Depends on** — [36.4](../036-expedition/step-4.md), [36.6](../036-expedition/step-6.md), [37.3](step-3.md)

## Implementation

Use a fresh isolated character and a recorded seed. Complete an authored test objective through a trusted NPC and repeat via a qualifying deed. On separate runs provoke hostility, kill a required NPC, then lose the last merchant. Check the same actions after a restart. Keep named story quests and the floor 50 achievement out of this build.

Exercise both a village with a full assortment and one with no shops. Verify the campaign continues without a guaranteed rescue. Record the impact on existing gear, skills, supplies and the next possible descent.

## Acceptance checks

- Discover two new floors on one trip, revisit them on the next and die on another newly visited floor. Check precisely two refreshes, the correct buyback expiries and one grave return. Repeat the all-revisit case on separate timelines with an escape scroll and a waypoint. Only the scroll retires the run. Neither refreshes stock.
- Kill a merchant with stock and unexpired buyback. Recover the exact finite items and supply bundle, see the required quest fail and verify no unrelated villager changes allegiance. Race a pending buyback against the death and repeat with an interrupted checkpoint. Check the [combined result](../architecture-review.md#state-and-recovery) including XP, item ownership and pending drops.
- Return from a new dungeon without reviving the NPC, restoring their shop or reopening the quest. After the last merchant dies keep church and stash access, no free supplies and no forced character restart.
- Complete the campaign after losing every merchant and a required quest giver. The failed side quest stays failed. Show that Endless is available to a second character with their own depth record. A campaign route or side quest cannot skip Endless floor 1.
- Repeat with a second character and both input modes. Verify no hidden score, stock roll or unrevealed quest leaks across profiles. Capture journal, shop and transfer evidence and run the complete suite.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd
```

## Documentation

Publish the playthrough and any remaining design questions. Update [npcs-and-quests.md](../../docs/npcs-and-quests.md), [dungeon.md](../../docs/dungeon.md), [economy.md](../../docs/economy.md), [progression.md](../../docs/progression.md), [world-plan.md](../../docs/world-plan.md).
