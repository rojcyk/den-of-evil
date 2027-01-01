# 23 · Personal storage in Ashwick

[Implementation plan](../index.md) · Status: in progress

Give the player a safe place to deposit and retrieve gold, supplies and individual equipment. Extend capacity through separate bag slots and stash upgrades.

## Steps

- [x] [23.1 · Deposit and withdraw valuables in Ashwick](step-1.md) — after [19.2](../019-item-instances/step-2.md)

- [ ] [23.2 · Restore larger backpacks and stashes safely](step-2.md) — after [19.4](../019-item-instances/step-4.md), [23.1](step-1.md), [26.5](../026-dungeon-lifecycle/step-5.md)
- [ ] [23.3 · Equip bags and expand personal storage](step-3.md) — after [22.1](../022-equipment/step-1.md), [23.2](step-2.md)

## Scope

The stash belongs to the character. Its access point can unload. The existing cottage cellar chest remains an ordinary container with its original contents.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [items-and-loot.md](../../docs/items-and-loot.md), [dungeon.md](../../docs/dungeon.md), [architecture.md](../../docs/architecture.md).

## Existing code

[item_container.gd](../../game/world/item_container.gd), [player_session.gd](../../game/world/player_session.gd), [item_session.gd](../../game/items/item_session.gd), [inventory_view.gd](../../game/ui/inventory_view.gd).
