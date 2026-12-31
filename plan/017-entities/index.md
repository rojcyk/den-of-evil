# 17 · Entity definitions and capabilities

[Implementation plan](../index.md) · Status: built

Add shared identity and optional capabilities to existing objects without changing the saved meaning of a placement.

## Steps

- [x] [17.1 · Give definitions and placements distinct identities](step-1.md)
- [x] [17.2 · Expose optional actions on existing placements](step-2.md) — after [17.1](../017-entities/step-1.md)

## Scope

Two uses of the same definition can have different actions and state. Reuse existing item and world types. A decorative asset needs no gameplay object.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [entities.md](../../docs/entities.md), [interactions.md](../../docs/interactions.md), [architecture.md](../../docs/architecture.md).

## Existing code

[map_placement.gd](../../game/world/map_placement.gd), [map_instance.gd](../../game/world/map_instance.gd), [interactable.gd](../../game/world/interactable.gd), [item_definition.gd](../../game/items/item_definition.gd).
