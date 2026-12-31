# 17.2 · Expose optional actions on existing placements

[17 · Entity definitions and capabilities](index.md)

**Depends on** — [17.1](../017-entities/step-1.md)

## Implementation

Let a placement opt into an existing interaction through its definition. Route availability, approach cells and execution through the current Interactable and controller. Add one examinable scenery example using an existing model. Leave unmarked copies inert and keep furniture, doors and drop actions in their existing owners.

Preserve picking when a walkable ground item shares a tile with another target. Release views, subscriptions and runtime targets with their region. A stable identity does not make an old controller valid after a reload.

## Acceptance checks

- The example can be selected by mouse and touch. Merely opening the action menu leaves the world unchanged.
- Another copy can block movement without gaining any action. Existing primary actions, approaches and lock checks are unchanged.
- Unload, reload and interact again. Only the current target fires, and no old target is retained.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- interaction_sim footprint map_definition region_stream ashwick_journey
```

## Documentation

Explain how an author opts one placement into examination. Update [entities.md](../../docs/entities.md), [interactions.md](../../docs/interactions.md).
