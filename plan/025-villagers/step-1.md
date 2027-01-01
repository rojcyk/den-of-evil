# 25.1 · Give a villager a persistent identity

[25 · NPCs and wandering](index.md)

**Depends on** — [18.1](../018-discoveries/step-1.md), [21.1](../021-health-and-damage/step-1.md)

## Implementation

Place a live blacksmith near the Ashwick forge. Attach the existing model to a simulation actor, provide name, examination, authored statistics, HP, one armor value and an ally, neutral or enemy relationship. Make the actor independently targetable without double-counting it as a static obstacle. Keep the display model independent.

Bind the actor to a stable world ID. Restore position, relationship and changed HP after unloading. Exercise a relationship change through a test. Use independent capability checks for the later [lesson](../034-abilities/step-1.md) and [trade](../035-trade/step-2.md) actions. Keep the actual services and permanent social consequences outside this step. Give NPCs no equipment inventory. No essential or invulnerable flag.

## Acceptance checks

- The player approaches and examines the live blacksmith. The context menu distinguishes the villager from a dropped item underneath.
- Change the relationship during approach and verify the current action conditions. Despawning a target cancels any pending action cleanly.
- Unload, return and restart. One villager occupies the correct tile with the saved HP and relationship. No second actor appears on another map.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- interaction_sim ground_items region_stream world_changes ashwick_journey
```

## Documentation

Document actor identity, the first live villager and the difference from a preview. Update [entities.md](../../docs/entities.md), [ashwick.md](../../docs/ashwick.md), [architecture.md](../../docs/architecture.md).
