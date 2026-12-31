# 18.1 · Resolve examination at the target

[18 · Examination and discoveries](index.md)

**Depends on** — [17.2](../017-entities/step-2.md)

## Implementation

Unify optional examinations with the existing chest and ground-item flow. Walk to a valid approach, face the target and choose short text from its current state. Recheck availability after walking. Preserve special handling for locked chests and use the existing result notice. Detailed item statistics stay in Inventory.

Use a birch and an object with two observable states. Keep action conditions small and specific. There is no Perception roll, quest engine or change to the primary action of a usable object.

## Acceptance checks

- The same observation appears after right-click or touch hold and approach. It never appears merely by hovering.
- Changing the object during approach yields the correct current observation or cancels an unavailable action.
- A replacement command, blocked approach or unloaded target prevents the old result. Existing Open, Take and Unlock still work.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- interaction_sim chest ground_items ashwick_feedback
```

## Documentation

Give the location, inputs and observations for the two examples. Update [interactions.md](../../docs/interactions.md), [ashwick.md](../../docs/ashwick.md).
