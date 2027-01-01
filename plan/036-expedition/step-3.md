# 36.3 · Retain expedition records across runs and characters

[36 · Dungeon population and campaign integration](index.md)

**Depends on** — [32.1](../032-death/step-1.md), [34.2](../034-abilities/step-2.md), [36.2](step-2.md)

## Implementation

Track [per-character records](../../docs/progression.md#1211-endgame-records) from committed events. Reuse existing route and knowledge IDs. Keep campaign and Endless depth distinct. Reserve a per-character personal best and a separate active-attempt depth for [36.6](step-6.md). Record deepest campaign floor, highest area conquered, Unique and Boss victories, learned manuscripts and discovered Unique items. Never reveal an unidentified Unique or internal item level through a record.

Use an explicit test victory and identified-item discovery as provisional triggers. Keep final conquest and discovery criteria open. Restore progress without replaying awards.

## Acceptance checks

- Enter a dangerous optional room and leave. Compare entry with actual completion. Record a deeper floor separately. Portal escape cannot count as victory.
- Find a hidden Unique and identify it. Verify no hidden identity leak, duplicate discovery or duplicate victory after reload. Reading a manuscript and losing an unread one affect the correct records.
- Die, retire the dungeon, restore twice and switch characters. Keep the original discoveries, victories and routes only for their owner. Replaying a record grants no XP, items or unlocks.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- item_instances run_replacement dungeon_travel expedition_autosave world_snapshot save_exit
```

## Documentation

List the saved records and distinguish provisional triggers from final rules. Update [progression.md](../../docs/progression.md), [dungeon.md](../../docs/dungeon.md), [item-generation.md](../../docs/item-generation.md).
