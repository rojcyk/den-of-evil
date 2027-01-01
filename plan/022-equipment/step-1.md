# 22.1 · Equip, swap and remove individual items

[22 · Gameplay equipment](index.md)

**Depends on** — [19.4](../019-item-instances/step-4.md), [20.3](../020-attributes/step-3.md)

## Implementation

Add head, body, pants, gloves, shoes, amulet, two rings and two hand positions to the player. A two-handed weapon has one owner and reserves both hands. Check requirements using the proposed final loadout. Exclude self-support and circular support. Plan every displacement before committing bag, slots and stat sources together.

Prepare a direct swap without editing live slots or individual stat sources. Compute final item locations, active contributions, capacities and limits from that candidate. Recheck ownership and requirements at commit. Publish the entire equipment contribution set in one change so [ResourcePools](../../game/characters/resource_pools.gd) clamps current HP and mana once. No temporary loss of a supporting bonus, no extra healing and no intermediate state visible to effects, saves or the UI. Separate player commands still take effect separately.

Use fixed items. Reject unidentified equipment before evaluating hidden properties. Enforce [requirements](../../docs/attributes.md#requirements) on newly equipped pieces, including explicit changes to an item's requirements. Allow the removal of a supporting item, then recompute which retained pieces are active. Start from independent qualifying sources. Preserve ownership and slot reservations of inactive gear, suppress all its contributions and report missing requirements. Recheck dependent pieces together. Restore contributions once when qualified again. Never count temporary effects or a previously cached active state as proof.

Use the resolved copies from 19.4 and sources from 20.3. Apply known inherent and magical contributions once per active instance. Use the authored weapon base and speed. Leave real attack selection to [29.9](../029-combat/step-9.md) and random rolls to [31.1](../031-loot/step-1.md).

## Acceptance checks

- Equip two rings with different IDs. Exchange either without changing the other. Reject an incompatible slot or unmet requirement.
- Equip two identified copies of the same Unique ring. Keep their rolled values and contributions independent. Reject an unidentified copy without revealing its requirements or replacing the worn copy.
- Give a fixed item +12 Fire inherently and +18 Fire and +15 Cold as two magical properties. Count two properties, enforce [30 points per element](../../docs/item-generation.md#property-tiers) on this item and leave other sources independent. Reject an extra point of Fire.
- Equip a wand and book, then substitute a talisman or magical focus. Reject a second weapon. Keep a single active weapon set. Stored and equipped copies share the item disclosure rules from 19.3.
- Check a property that directly changes an item's requirement separately from a Strength bonus that cannot qualify its own item.
- With 40 Strength and a +10 ring, equip a breastplate requiring 50. Remove the ring. The breastplate stays in place and provides no armor or bonuses. A dependent item also goes inactive. A temporary +10 cannot reactivate either. Re-equip the ring and recover each contribution once.
- Test self-support and two items that can only support one another. Restart with inactive gear in a different slot evaluation order. Item IDs, occupied slots and active sources match. A requirement loss never forces a backpack transfer.
- Replace a sword and shield with a two-handed weapon. If displaced items cannot fit after the incoming slot is freed, preserve all item locations and bonuses.
- Test [direct replacements](../../docs/attributes.md#equipment-swaps) starting at 115 / 120 HP with a +20 ring. A different +20 ring leaves 115 / 120, a +30 ring leaves 115 / 130 and a +10 ring leaves 110 / 110. A separate removal clamps to 100 / 100 and later re-equipping leaves 100 / 120. Repeat with mana, a dependent item and a rejected swap. Verify each result after restart. Rebuild active sources before validating saved pools. Reject conflicting records and never apply a saved bonus twice.
- Save after a swap, restart and remove the two-handed weapon once. No duplicate item or stat contribution exists. Reject a saved ID owned by both backpack and equipment.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory item_instances sword_persistence character_stats personal_stash world_manager world_snapshot save_exit
```

## Documentation

Show slot ownership, requirement checks and loss and recovery of active bonuses. Update [items-and-loot.md](../../docs/items-and-loot.md), [attributes.md](../../docs/attributes.md), [architecture.md](../../docs/architecture.md).
