# 36.4 · Verify a complete expedition with merchants and progression

[36 · Dungeon population and campaign integration](index.md)

**Depends on** — [28.3](../028-light-and-madness/step-3.md), [31.5](../031-loot/step-5.md), [32.3](../032-death/step-3.md), [33.4](../033-progression/step-4.md), [34.3](../034-abilities/step-3.md), [35.5](../035-trade/step-5.md), [36.3](step-3.md)

## Implementation

Play a recorded seed on a fresh isolated character. Prepare in town, equip bags and gear, descend, fight, earn XP, learn a skill, recover in light, identify a find, return and trade. Repeat with death. Compare with a restart at every irreversible step. Use real gameplay paths for the implemented systems. Use an unnamed test item until the quest integration in [37.4](../037-quests/step-4.md).

Measure income, supplies used, useful upgrades, costs of retracing cleared floors and time without light. On comparable trips record when the backpack fills, unidentified sales, identification costs, net proceeds and forgone loot together. Exercise a low-Willpower build with preparation. Report where the player can get stranded, including a penniless character with no surviving merchant. The character continues with skills, retained gear, stores and dungeon finds. Verify the campaign still offers a way to progress through skills, storage and dungeon finds. No mandatory merchant, replacement shop, automatic handout or forced new character.

## Acceptance checks

- Walk and use a waypoint on separate trips through one run, then use a Scroll of Escape to close it. Compare stock refreshes, unopened and emptied sources, active doses, cooldowns, surviving enemies, gear and gold with continuous play.
- Test lethal loss with expanded backpack, bound supplies, loose gold, equipped gear, an inactive item and stored valuables. One loss and one return. Retain equipped bags and capacity. Repeat outside the dungeon with no return, no refresh and no change to the active run.
- Defeat a boss and die on the same tick, including a level gain. Keep the confirmed victory, XP, new maximums and earned routes once. Apply final player loss and the grave return. No automatic revival or surviving dungeon drops.
- Use a test quest item in storage, a dropped bag, a destroyed chest and a retired run. Only an available unfinished objective with no accessible copy can receive a replacement on a later eligible victory. Test no duplicate after restore.
- Sell one identifiable copy to a merchant, kill them and recover the same copy. Repeat at another ordinary merchant, then continue after the last merchant dies. Record total proceeds, surviving copies and which supplies can still be found. Repeat from a save before the last death.
- Compare two character profiles. Prove a failed purchase or save cannot produce half a transfer. Run the entire suite and record desktop, touch and restart evidence separately. List gaps and provisional settings.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd
```

## Documentation

Publish a reproducible walkthrough, observations and remaining balance decisions. Update [dungeon.md](../../docs/dungeon.md), [progression.md](../../docs/progression.md), [economy.md](../../docs/economy.md), [item-generation.md](../../docs/item-generation.md), [world-plan.md](../../docs/world-plan.md).
