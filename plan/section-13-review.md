# Section 13 · Review of the implementation so far

[Implementation plan](index.md) · [Item generation](../docs/item-generation.md) · [Supplies, storage and trade](../docs/economy.md)

The review at [29.3 · Repeating melee attacks](029-combat/step-3.md) covered 19 completed steps in the original 44-step plan. The Ashwick graveyard practice encounter has since shipped separately. The [updated plan](index.md#changes-to-built-systems) now assigns each change to a numbered step. The checklists track current progress.

**Keep the completed milestones.** The current item preview exposes a value the design now hides. The other changes belong at the point where real equipment, consumables, loot, storage upgrades and merchants start using the existing systems.

## What already works

| Completed steps | Reuse for Section 13 |
| --- | --- |
| [17.1–2](017-entities/index.md), [18.1–3](018-discoveries/index.md) | Stable placements, optional actions, a one-time discovery, a key, a letter and a lever. Keep authored discoveries independent of random draws. |
| [19.1–2](019-item-instances/index.md), [23.1](023-personal-stash/index.md) | Two fixed swords can share a base and keep separate IDs, hidden rolls, identification states and owners across transfers, ground drops, storage and restart. |
| [20.1–2](020-attributes/index.md), [21.1–2](021-health-and-damage/index.md) | Separate stat sources, requirement checks, signed resistances, fractional health and mana, and mixed damage. |
| [26.1–3 and 26.5](026-dungeon-lifecycle/index.md) | Run identity, two-way church travel, explicit replacement from Ashwick and transition autosaves. Walking home preserves the run. The planned Scroll of Escape closes it and depends on 24.3 and 26.5. |
| [29.1–3](029-combat/index.md) | Player Holy resistance removed, saved combat rolls and playable repeating attacks in Grave Watch. The sword in this demonstration is a fixed attack. |

## Changes in build order

### 1. Correct the existing item display

[ItemDefinition.inventory_text](../game/items/item_definition.gd) prints the identified sword's level. [The sword persistence test](../tests/sword_persistence_test.gd) explicitly expects `Level 3`. Both must change together. Keep the saved field and test it separately from the visible text. This correction needs no save migration.

[19.3](019-item-instances/step-3.md) owns this correction before adding more equipment displays. The known Iron sword should show +2 Strength. The unknown one should still conceal Oathkeeper, +4 Strength and +1 Dexterity. Neither should show a level. Preserve the short ground label. Add category, rarity color and description in the item details, then reuse the same disclosure rules in [22.2](022-equipment/step-2.md) and [24.2](024-consumables/step-2.md). Update [the preview instructions](../docs/items-and-loot.md#try-the-two-swords) with the fix.

### 2. Prepare the item and equipment records before 22.1

- [Inventory.Individual](../game/items/inventory.gd) accepts exactly four fields or five with a Unique ID. Its flat property dictionary cannot distinguish an inherent bonus from a magical one to the same stat. Change the reader, writer and fixed sword fixtures together in [19.4](019-item-instances/step-4.md).
- Keep the base or variant ID on the definition and the resolved values on the copy. Give inherent and magical properties distinct records. Preserve tier identity where it affects price or meaning. Create both swords in the current format. Restore them twice in the same build without drawing or changing a value. A fresh character is sufficient after a format change.
- Use [20.3](020-attributes/step-3.md) for stat totals and [22.1](022-equipment/step-1.md) for equipment eligibility. An inherent +12 Fire and rolled +18 Fire reach the per-item limit. Another +15 Cold fits. A further point of Fire does not. Count only the magical properties for ordinary rarity. Validate beneficial rolls on equipment. Keep signed weaknesses and the separate 75% and 90% defenses in [CharacterStats](../game/characters/character_stats.gd).
- Use the item instance ID for ownership and contributions. Two copies of one Unique ring can both work. Exclude temporary bonuses, self-support and circular support. Losing a requirement disables all of that item's benefits, including any granted ability, while preserving the slot. Map walking speed, sight, loot bonuses and ability effects to their consumers as those systems arrive.
- [Grave Watch](../game/combat/grave_watch_map.gd) and [Ashwick practice](../game/world/village/ashwick_layout.gd) supply fixed attacks. Define damage range and speed in 19.4, bind the weapon to normal attacks in [29.9](029-combat/step-9.md) and verify them in [32.3](032-death/step-3.md). Keep practice overrides scoped to the demonstration. Test two copies with different internal levels and identical base damage. There is no existing item-level damage multiplier to remove.

### 3. Add timed recovery in 24.1

[ResourcePools](../game/characters/resource_pools.gd) already accepts fractional gains. [24.1](024-consumables/step-1.md) should apply each dose over time and keep its remaining recovery and duration on [the player](../game/world/player_session.gd). Consume the unit and register the dose together. Save mid-overlap, travel, pause and restart. A pending dose must never reverse a final death. Reuse the clock for [24.3](024-consumables/step-3.md) and keep the duplicate policy of the test attribute effect separate.

### 4. Separate final rewards from practice and first access from loading

In [30.1](030-encounters/step-1.md) issue a fixed reward once per final outcome. The [practice zombie](../game/combat/practice_target.gd) can reach zero HP and be reset indefinitely. Repeating that cycle must never pay XP or items. Keep the source ID, run, floor, area level and source level available for milestone 31. Use randomness independent of the saved combat sequence.

[MapInstance](../game/world/map_instance.gd) can fill a temporary chest to validate stock, then fill the real one on placement. [Unlock](../game/world/chest.gd) can also create a [saved chest record](../game/world/world_changes.gd) before Open. Neither stock validation, spawning, an existing record nor an empty slot list proves a random draw occurred.

| Action | Required result for a random container |
| --- | --- |
| Validate, load, unlock, unload and reload | Still unresolved. No loot draw. Preserve authored stock and previously saved contents from this build. |
| First successful Open or destruction | Resolve once, including an empty result. Save resolution separately from the lock and contents. |
| Empty and reopen, or change Magic Find | No refill or reroll. |
| Withdraw a sword, deposit a quest item, leave one coin stack and break the chest | Exactly two loss rolls. Keep the withdrawn sword safe. Lose or keep all coins together. |
| Fail to place surviving loot and restart | Retain the same surviving copies for retry with one owner each. |

### 5. Extend storage and merchant saves when those features start

**Expanded storage.** [ItemSession](../game/items/item_session.gd) starts with 20 backpack and 16 stash slots. [WorldManager](../game/world/world_manager.gd) passes the live capacities into [snapshot validation](../game/world/world_snapshot.gd). A fresh session would reject larger saved arrays. Validate equipped bags and purchased stash upgrades first, derive capacities, then validate contents and ownership in one pass. Test an item in the last added slot on a cold start, a failed shrink and a duplicate ID across gear, storage and buyback. Keep the Asset Map locker independent.

**Merchant refresh.** The existing `expedition_committed` signal also fires on stairs between floors and run replacement. A shop listening to every autosave event would refresh too often. Record one successful dungeon-to-Ashwick return, including a portal or death, before saving. Use [26.6](026-dungeon-lifecycle/step-6.md) to record first visits. [35.3](035-trade/step-3.md) refreshes and expires buyback once on a return after one or more new floors in the instance. Test an all-revisit trip that leaves both unchanged. Stairs within the dungeon, a cancelled cast, a reload and grave arrival after an already processed death add no refreshes.

**Trade.** Store offers and buyback per merchant and character, separately from NPC combat data. Preserve exact copies and sale prices. Commit carried and stored gold with delivery. Failed gambling purchases must leave the offered copy hidden and unchanged. Cover buyback after restart and two identical-looking unidentified offers with different hidden rolls.

## Scheduled work and open decisions

[31](031-loot/index.md) owns weighted loot, [33](033-progression/index.md) owns progression, [34](034-abilities/index.md) owns acquisition and ranks, [35](035-trade/index.md) owns trade and [36](036-expedition/index.md) verifies the complete loop. See the [handoff](sections-12-13.md). [Open choices](../docs/economy.md) include bag sizes, manuscript identification, gambling odds and fixed supply bundle sizes.

## Verification at review

The following 15 suites passed 1,045 checks against the existing build. This includes the old sword text assertion. The proposed changes above still need their own acceptance tests.

```sh
godot --headless --script res://tests/run.gd -- item_instances sword_persistence inventory inventory_view personal_stash chest ground_items character_stats resource_pools combat_hit melee_attack dungeon_travel run_replacement world_snapshot save_exit
```
