# 21.2 · Resolve the agreed part of a mixed hit

[21 · Health, mana and damage](index.md)

**Depends on** — [21.1](../021-health-and-damage/step-1.md)

## Implementation

Accept an already connected hit with typed damage amounts. Support Physical, Fire, Cold, Lightning, Poison, Corruption, Holy and True. Validate the source and damageable target before applying anything. Only the player can supply Holy. Group by type. Subtract armor once from Physical down to zero. Read signed resistance totals before clamping, including reductions. Ordinary resistance caps at 75%. Explicit damage immunity starts at 90% and can be reduced. Keep condition immunity independent.

Keep mitigation free of side effects. Preserve each fractional contribution through a final incoming modifier stage. True stays fixed throughout. Commit the sum to [21.1](step-1.md) once and return the actual HP loss separately. Use a character and a destructible door as controlled targets. [29.2](../029-combat/step-2.md) adds rolls, penetration and block around these stages. [28.1](../028-light-and-madness/step-1.md) supplies madness to the same incoming modifier stage.

## Acceptance checks

- 40 Physical plus 20 Fire against 10 armor and 25% Fire resistance removes 45 HP. An 8 Physical hit against 10 armor removes zero.
- For 100 Fire, −25% yields 125, +100% yields 25 and +100% minus 40 points yields 40. Explicit Fire immunity yields 10. Reducing the exceptional 90% by 20 points yields 30 damage.
- Two contributions of 8 Physical against 10 armor deal 6 together. A 50% incoming penalty on 20 remaining Physical plus 40 True deals 70. Compare the calculated total with actual HP lost on a 5 HP target.
- Reject NPC Holy damage and damage to scenery without HP. Reloading a wounded actor or door never reapplies a hit.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- interaction_sim door world_changes world_snapshot
```

## Documentation

Record which stages now run and which are still planned. Update [combat.md](../../docs/combat.md), [architecture.md](../../docs/architecture.md).
