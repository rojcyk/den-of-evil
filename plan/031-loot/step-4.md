# 31.4 · Pay a defeated monster once and place its drops

[31 · Random loot and source tables](index.md)

**Depends on** — [30.3](../030-encounters/step-3.md), [31.2](step-2.md)

## Implementation

At final death resolve the source once and replace the fixed demonstration reward only for encounters configured for random loot. Capture level, rank, location, source ID, run, floor, eligible player bonuses and the resolved result, even if empty. Keep the combat stream independent. Persist a pending placement on failure. Use the same final outcome for XP when available.

Preserve each guaranteed quest award independently of the ordinary draws and capacity. Verify combined output fits the destination or retains every unplaced item for safe retry. Keep fixed combat tests deterministic.

## Acceptance checks

- Kill a Normal, Magic, Rare, Unique and Boss fixture. Compare reward IDs, amounts and next draws with a restart just before and after each final result. A phase, reanimation, practice reset or portal escape pays nothing.
- Force a full boss table plus a separate test quest reward. Block all landing tiles, save and retry, then partially loot and return. Every surviving item has one owner and guaranteed rewards pay once.
- Reload a defeated source, leave alive and revisit. No replacement loot. Start a fresh run and check a new ordinary reward while a completed quest stays completed.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- ground_items world_changes dungeon_travel run_replacement graveyard_practice combat_hit expedition_autosave save_exit
```

## Documentation

Explain the transition from fixed rewards and how to reproduce a failed drop. Update [item-generation.md](../../docs/item-generation.md), [items-and-loot.md](../../docs/items-and-loot.md), [monsters.md](../../docs/monsters.md), [world-plan.md](../../docs/world-plan.md).
