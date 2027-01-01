# Section 13 · Review of the implementation so far

[Implementation plan](index.md) · [Item generation](../docs/item-generation.md) · [Supplies, storage and trade](../docs/economy.md)

The original review followed [29.3 · Repeating melee attacks](029-combat/step-3.md). The sword disclosure, item records, stat sources and equipment changes identified there have shipped. The [roadmap](index.md#entry-points) lists the remaining work that can start now.

**Playable today.** [Try the two swords](../docs/items-and-loot.md#try-the-two-swords) to check item details or take the [smithy gear](../docs/items-and-loot.md#smithy-gear) to equip real copies in Ashwick. Both use fixed items. Scroll identification, ordinary equipped attacks and weighted generation have separate steps.

## What already works

| Completed steps | Reuse for Section 13 |
| --- | --- |
| [17.1–2](017-entities/index.md), [18.1–3](018-discoveries/index.md) | Stable placements, optional actions, a one-time discovery, a key, a letter and a lever. Keep authored discoveries independent of random draws. |
| [19.1–4](019-item-instances/index.md), [23.1](023-personal-stash/index.md) | Copies of one base keep separate IDs, hidden levels, inherent and magical rolls, identification states and owners across transfers, drops, storage and restart. |
| [20.1–3](020-attributes/index.md), [21.1–2](021-health-and-damage/index.md) | Separate stat sources, equipment bonuses, requirements, signed resistances, fractional health and mana, and mixed damage. |
| [22.1–2](022-equipment/index.md) | Bag and Inventory show carried and equipped copies separately. Equipping, swapping and removal update ownership, active bonuses and the traveller together. |
| [26.1–3 and 26.5](026-dungeon-lifecycle/index.md) | Run identity, two-way church travel, explicit replacement from Ashwick and transition autosaves. Walking home preserves the run. The planned Scroll of Escape closes it and depends on 24.3 and 26.5. |
| [29.1–3](029-combat/index.md) | Player Holy resistance removed, saved combat rolls and playable repeating attacks in Grave Watch. Grave Watch and [Ashwick practice](../docs/ashwick.md#graveyard-sword-practice) use fixed attacks. |

## Rules to preserve

- **Disclosure.** [19.3](019-item-instances/step-3.md) keeps the saved level out of public details. The [sword preview](../docs/items-and-loot.md#try-the-two-swords) shows the identified sword’s inherent +5% Damage separately from its magical +2 Strength. The unknown sword conceals Oathkeeper, +4 Strength and +1 Dexterity. Keep the short ground label. [24.2](024-consumables/step-2.md) must reveal the same copy without rerolling it.
- **Rolls.** [19.4](019-item-instances/step-4.md) stores the resolved values and tier IDs on each copy. Preserve the same rolls through repeated restores. Only magical properties count toward ordinary rarity. In [31.1](031-loot/step-1.md), an inherent +12 Fire and rolled +18 Fire reach the per-item limit. Another +15 Cold fits. A further point of Fire does not. Keep signed weaknesses and the separate 75% and 90% defenses in [CharacterStats](../game/characters/character_stats.gd).
- **Eligibility.** [20.3](020-attributes/step-3.md) and [22.1](022-equipment/step-1.md) use the item instance ID for ownership and contributions. Two copies of one Unique ring can both work. Exclude temporary bonuses, self-support and circular support. Inactive gear keeps its slot and loses its benefits. Apply this to [ability grants](034-abilities/step-2.md) too. Connect walking speed, sight and loot bonuses as those systems arrive.
- **In play.** [22.2](022-equipment/step-2.md) supports Equip and drag-and-drop. Remove the smithy Strength ring to disable the breastplate and sword. Restore it and check each bonus returns once. A two-handed weapon still owns one copy across both hands. Check the same IDs after travel and restart.

## Remaining work

### Use equipped attacks in 29.9

[29.9](029-combat/step-9.md) can now bind ordinary attacks to the active weapon. Test two copies with different internal levels and identical base damage. Switch to a different weapon and check range and speed. Keep practice overrides scoped to the demonstration. Verify the result in [32.3](032-death/step-3.md).

### Add timed recovery in 24.1

[ResourcePools](../game/characters/resource_pools.gd) already accepts fractional gains. [24.1](024-consumables/step-1.md) should apply each dose over time and keep its remaining recovery and duration on [the player](../game/world/player_session.gd). Consume the unit and register the dose together. Save mid-overlap, travel, pause and restart. A pending dose must never reverse a final death. Reuse the clock for [24.3](024-consumables/step-3.md) and keep the duplicate policy of the test attribute effect separate.

### Separate final rewards from practice and first access from loading

In [30.1](030-encounters/step-1.md) issue a fixed reward once per final outcome. The [practice zombie](../game/combat/practice_target.gd) can reach zero HP and be reset indefinitely. Repeating that cycle must never pay XP or items. Keep the source ID, run, floor, area level and source level available for milestone 31. Use randomness independent of the saved combat sequence.

[MapInstance](../game/world/map_instance.gd) can fill a temporary chest to validate stock, then fill the real one on placement. [Unlock](../game/world/chest.gd) can also create a [saved chest record](../game/world/world_changes.gd) before Open. Neither stock validation, spawning, an existing record nor an empty slot list proves a random draw occurred.

| Action | Required result for a random container |
| --- | --- |
| Validate, load, unlock, unload and reload | Still unresolved. No loot draw. Preserve authored stock and previously saved contents from this build. |
| First successful Open or destruction | Resolve once, including an empty result. Save resolution separately from the lock and contents. |
| Empty and reopen, or change Magic Find | No refill or reroll. |
| Withdraw a sword, deposit a quest item, leave one coin stack and break the chest | Exactly two loss rolls. Keep the withdrawn sword safe. Lose or keep all coins together. |
| Fail to place surviving loot and restart | Retain the same surviving copies for retry with one owner each. |

### Extend storage and merchant saves

**[Expanded storage](023-personal-stash/step-2.md).** [ItemSession](../game/items/item_session.gd) starts with 20 backpack and 16 stash slots. [WorldManager](../game/world/world_manager.gd) passes the live capacities into [snapshot validation](../game/world/world_snapshot.gd). A fresh session would reject larger saved arrays. Validate equipped bags and purchased stash upgrades first, derive capacities, then validate contents and ownership in one pass. Test an item in the last added slot on a cold start, a failed shrink and a duplicate ID across gear, storage and buyback. Keep the Asset Map display chests independent.

**Merchant refresh.** The existing `expedition_committed` signal also fires on stairs between floors and run replacement. A shop listening to every autosave event would refresh too often. Record one successful dungeon-to-Ashwick return, including a portal or death, before saving. Use [26.6](026-dungeon-lifecycle/step-6.md) to record first visits. [35.3](035-trade/step-3.md) refreshes and expires buyback once on a return after one or more new floors in the instance. Test an all-revisit trip that leaves both unchanged. Stairs within the dungeon, a cancelled cast, a reload and grave arrival after an already processed death add no refreshes.

**Trade.** Store offers and buyback per merchant and character, separately from NPC combat data. Preserve exact copies and sale prices. Commit carried and stored gold with delivery. Failed gambling purchases must leave the offered copy hidden and unchanged. Cover buyback after restart and two identical-looking unidentified offers with different hidden rolls.

## Scheduled work and open decisions

[31](031-loot/index.md) owns weighted loot, [33](033-progression/index.md) owns progression, [34](034-abilities/index.md) owns acquisition and ranks, [35](035-trade/index.md) owns trade and [36](036-expedition/index.md) verifies the complete loop. See the [handoff](sections-12-13.md). [Open choices](../docs/economy.md) include bag sizes, manuscript identification, gambling odds and fixed supply bundle sizes.

## Verification at review

At the original review, 15 suites passed 1,045 checks with the old sword text assertion. [Sword persistence](../tests/sword_persistence_test.gd) now checks that item levels stay hidden. See the [Plan 22 verification results](architecture-review.md#build-order-and-verification) for the later full run. To recheck the affected systems, run the following suites.

```sh
godot --headless --script res://tests/run.gd -- item_instances sword_persistence inventory inventory_view equipment equipment_view personal_stash chest ground_items character_stats resource_pools combat_hit melee_attack dungeon_travel run_replacement world_snapshot save_exit
```
