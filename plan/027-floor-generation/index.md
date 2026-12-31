# 27 · Procedural dungeon floors

[Implementation plan](../index.md) · Status: planned

Assemble handcrafted church basement pieces into reproducible, traversable floors with lasting shortcuts and optional exploration.

## Steps

- [ ] [27.1 · Assemble the first floor from authored pieces](step-1.md) — after [26.1](../026-dungeon-lifecycle/step-1.md)
- [ ] [27.2 · Generate and validate reproducible floor layouts](step-2.md) — after [27.1](../027-floor-generation/step-1.md), [26.2](../026-dungeon-lifecycle/step-2.md)
- [ ] [27.3 · Preserve earned routes across regenerated floors](step-3.md) — after [27.2](../027-floor-generation/step-2.md), [26.3](../026-dungeon-lifecycle/step-3.md), [18.3](../018-discoveries/step-3.md)

## Scope

Start with the church basement kit. The crypt and cave can follow once the first generator proves the same navigation, persistence and streaming behavior as authored maps.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [dungeon.md](../../docs/dungeon.md), [world.md](../../docs/world.md), [grid-and-occupancy.md](../../docs/grid-and-occupancy.md), [navigation.md](../../docs/navigation.md), [ashwick.md](../../docs/ashwick.md).

## Existing code

[map_definition.gd](../../game/world/map_definition.gd), [map_placement.gd](../../game/world/map_placement.gd), [map_instance.gd](../../game/world/map_instance.gd), [undercroft.tres](../../game/world/undercroft.tres), [grid_graph.gd](../../game/world/grid_graph.gd).
