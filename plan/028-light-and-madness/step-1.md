# 28.1 · Calculate darkness, exposure and recovery

[28 · Light, darkness and madness](index.md)

**Depends on** — [20.1](../020-attributes/step-1.md), [21.2](../021-health-and-damage/step-2.md)

## Implementation

Track a character's madness from 0 to 100 and calculate exposure from area darkness, Willpower, temporary Fear and active protection. Use the existing fixture state for a fireplace and altar and support daylight recovery. Treat a fixture on another disconnected surface or behind an opaque barrier as outside the protected area.

Keep rates, range, overlap policy and damage amplification replaceable. Start with the strongest applicable protection as a test setting. Supply the increase once to the [incoming damage stage](../021-health-and-damage/step-2.md), after any block and before HP loss and elemental buildup. Exclude True. Leave the final curve open.

## Acceptance checks

- Compare equal simulated time in darkness at two depths and two Willpower values. Greater Willpower delays buildup even at depth. Fear accelerates exposure. Values stay within bounds.
- Approach, extinguish and relight a fireplace. Verify gradual recovery, faster recovery at a consecrated altar and recovery in daylight. A light across a ceiling gives no protection.
- Use the same supplied hit at low and high madness. At +50% incoming damage, 20 remaining Physical and 40 True deal 70. Compare results with rendering disabled. Restore a partially mad character without a free tick.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- furniture_hearth layered_world world_manager world_snapshot save_exit
```

## Documentation

Document simulation inputs, provisional tuning and the rule for sampling protection. Update [dungeon.md](../../docs/dungeon.md), [attributes.md](../../docs/attributes.md), [combat.md](../../docs/combat.md).
