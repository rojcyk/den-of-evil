# 29.2 · Resolve contact, rolls, penetration and block

[29 · Combat, skills and effects](index.md)

**Depends on** — [21.2](../021-health-and-damage/step-2.md), [29.1](step-1.md)

## Implementation

Extend the [supplied hit](../021-health-and-damage/step-2.md) at a single entry point. Carry stable source, target, attack ID, action kind, contact, typed amounts and eligibility flags. Reject non-player Holy at definition and execution boundaries. Expose a per-target result with miss reason, critical and block outcomes, contributions by final type, HP removed and depletion. Presenters and later effects must consume that same result.

Follow [hit order](../../docs/combat.md#resolving-a-hit). Check contact, then eligible evasion. Roll base and flat additions, group and add percentage increases. Roll one critical per eligible hit per target, apply any existing Smited mark, then mitigate. Use flat armor penetration down to zero and resistance penetration after caps. Roll block once for eligible components from any direction, then apply incoming modifiers. True stays fixed.

Accept a supplied mark and incoming modifier for now. [29.5](step-5.md) supplies the actual Smited state and [28.1](../028-light-and-madness/step-1.md) supplies madness. Use a dedicated Godot random stream with restorable state, independent of floor and loot generation. Inject boundary rolls in tests. Keep target order stable by identity. No random draws for invalid contact.

## Acceptance checks

- 20 evasion against 8 accuracy gives 12% evasion. Clamp to 0–75%. Spells bypass evasion. Objects, ticks and hazards neither evade nor block. A spell requires explicit permission to be blocked. Verify block chance caps at 75% and amount at 100%.
- Start at 5% critical chance and 150% damage. Cap chance at 100%. Check +20% and +30% combine to +50%, a mixed hit shares one roll and two victims roll separately. Test the eligibility table and a rear block.
- 100 Fire against 120% with 30 penetration deals 55. Against exceptional 90%, a 20-point reduction and 15 penetration deal 45. A second attacker without penetration deals 30.
- Reproduce the design example of 40 Physical + 20 Fire yielding 34 after block and 51 with +50% incoming damage. Add 40 True and get 91. Restoring immediately before the hit gives the same result and next roll.

## Verification

Add a deterministic hit suite, including capped, negative and exceptional defenses. Run the new or extended coverage alongside these regression suites.

```sh
godot --headless --script res://tests/run.gd -- character_stats world_snapshot world_manager save_exit door
```

## Documentation

Record the calculation order, random stream ownership and result fields. Update [combat.md](../../docs/combat.md), [attributes.md](../../docs/attributes.md), [architecture.md](../../docs/architecture.md).
