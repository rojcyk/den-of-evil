# 30.1 · Resolve NPC deaths and broken doors and chests

[30 · NPCs, destruction and encounters](index.md)

**Depends on** — [18.4](../018-discoveries/step-4.md), [25.4](../025-villagers/step-4.md), [29.6](../029-combat/step-6.md)

## Implementation

Consume the final outcome from 29.6. Use the existing stable NPC and placement records, mark final resolution once, process death or destruction effects and rewards, then release actions, reservations, targeting and occupancy. Distinguish actor removal from target removal in WorldSimulation. Loading a retired region must reconstruct the result without issuing another event.

For a deliberate attack on a neutral or allied villager, select Attack in the interaction menu before selecting a target. Preserve direct hostile selection and explicit object attacks on the door and chest. Test a separate isolated map. Apply [immediate individual hostility](../../docs/npcs-and-quests.md#142-provocation-and-hostility) on a committed deliberate attack or player-caused collateral HP loss. Cancel services. A lethal hit goes through the same single final outcome. A destroyed door clears its own obstruction, including for pathfinding and line of sight. Call [18.4](../018-discoveries/step-4.md) before the loss calculation on an unopened chest. Close access to a destroyed chest. Roll once per remaining item or entire stack, including deposits and quest items, then persist survivors with their item IDs. Opening normally causes no loss. Breaking the chest later still risks everything inside.

For a killed monster, supply a fixed reward keyed by map, run, floor, source ID and final outcome. Retain the local area level, source level, rank and credit for [loot](../031-loot/step-4.md) and [kill XP](../033-progression/step-2.md). Keep the same final outcome ID for both. Use `spawn_loot()` and existing ownership rules. If placement fails, retain the resolved contents for a safe retry. Prevent both a live container and a bag from owning the same item. Keep named deaths and hostility across dungeon replacement and death of the player. Provide the final ID to [35.5](../035-trade/step-5.md) and [37.2](../037-quests/step-2.md) for stock and quest consequences.

## Acceptance checks

- Cancel Attack targeting, inspect the villager and open Trade safely. A damaging blast against two villagers immediately turns both survivors hostile. An untouched witness and a fully mitigated bystander remain neutral. Test a monster-caused hit separately. Restore twice without forgiveness or repeated consequences.
- A neutral villager can die. A pending approach stops and the actor stays absent across unloading and restart. Nearby actors keep their own health, relationship and route. An authored phase change pays nothing.
- Kill two Volatile NPCs in one chain and hit a destructible door with the second explosion. Compare final outcomes, door state and causal order across a restart. Confirm each death fires once.
- Deplete and reset the Ashwick practice target twice. Confirm no final death, reward event, XP or loot, even across a reload.
- Force a chain where one Volatile kills a second and that explosion breaks a door. Both effects, both fixed rewards and the passage change happen exactly once. Repeat across save and restore.
- Compare key opening with breaking a partially emptied chest. Force loss and survival, a failed bag placement, a retry, partial pickup and two restores. No lost survivor, reroll or duplicate item ID.
- Remove a sword, deposit a quest item and leave one stack of coins. Break the chest. Assert exactly two loss rolls, including possible loss of the quest item. The coins survive in full or disappear together. The removed sword stays safe.
- Verify a destroyed door clears a route while an overlapping obstacle still blocks. Objects cannot bleed, fear, evade, block or grant steal.

## Verification

Add lifecycle coverage for the NPC, the two Volatile sources, a door and a partially looted chest. Run the new or extended coverage alongside these regression suites.

```sh
godot --headless --script res://tests/run.gd -- door chest keys ground_items item_instances interaction_sim world_changes region_stream world_snapshot save_exit
```

## Documentation

Record placement and retry ownership, the fixed reward boundary for milestone 31 and the removal order. Update [entities.md](../../docs/entities.md), [combat.md](../../docs/combat.md), [interactions.md](../../docs/interactions.md), [items-and-loot.md](../../docs/items-and-loot.md), [architecture.md](../../docs/architecture.md).
