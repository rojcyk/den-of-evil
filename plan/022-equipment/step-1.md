# 22.1 · Equip, swap and remove individual items

[22 · Gameplay equipment](index.md)

**Depends on** — [19.2](../019-item-instances/step-2.md), [20.1](../020-attributes/step-1.md)

## Implementation

Add head, body, pants, gloves, shoes, amulet, two rings and two hand positions to the player. A two-handed weapon has one owner and reserves both hands. Check requirements using the proposed final loadout. Exclude self-support and circular support. Plan every displacement before committing bag, slots and stat sources together.

Use fixed, identified items. Keep the response to a lost prerequisite isolated. For this increment, safely refuse a change that would invalidate retained gear and explain why. This conservative fallback is provisional until the long-term rule is chosen.

## Acceptance checks

- Equip two rings with different IDs. Exchange either without changing the other. Reject an incompatible slot or unmet requirement.
- Replace a sword and shield with a two-handed weapon. If displaced items cannot fit after the incoming slot is freed, preserve all item locations and bonuses.
- Save after a swap, restart and remove the two-handed weapon once. No duplicate item or stat contribution exists. Reject a saved ID owned by both backpack and equipment.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory world_manager world_snapshot save_exit
```

## Documentation

Show slot ownership, requirement checks and the provisional refusal case. Update [items-and-loot.md](../../docs/items-and-loot.md), [attributes.md](../../docs/attributes.md), [architecture.md](../../docs/architecture.md).
