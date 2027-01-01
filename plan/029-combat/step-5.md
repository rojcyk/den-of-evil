# 29.5 · Apply conditions from damage and explicit effects

[29 · Combat, skills and effects](index.md)

**Depends on** — [29.3](step-3.md), [29.4](step-4.md)

## Implementation

Implement the [condition table](../../docs/combat.md#conditions) using 29.4. Bind physical and general conditions to explicit applications, including movement, spell, speed and accuracy restrictions. Expose Fear to the madness calculation. Give each elemental type its specified condition. Use editable sample durations, decay and reapplication policies.

On each eligible target track six independent progress amounts and delays. Use each eligible actor’s authored percentage of maximum HP. Objects require explicit eligibility. Keep accrued points through maximum HP changes. Validate a positive threshold. Allocate actual HP removed in proportion to all final components including Physical and True, then credit only eligible direct elemental damage. Skip zero totals. Spend every full threshold, check eligibility, then condition resistance separately on each attempt. Keep the remainder even on resistance. Decay only unspent progress after inactivity. Track active stacks and their fixed strength separately. Exclude True, fully mitigated components and periodic ticks.

Smited affects subsequent player Physical hits only. Use Holy defenses once for that portion. Reduce applicable control duration after a successful application. Keep the data for 90% condition resistance separate from damage defenses.

## Acceptance checks

- At 200 maximum HP and 10%, 20 × 1, 4 × 5 and 1 × 20 Fire each produce one attempt. A single 45 after mitigation earns two and leaves 5 whether zero, one or both succeed. Test a second target with a different threshold.
- Prove 90% resistance with rolls on both sides of the boundary. An ineligible skeleton cannot bleed. Damage penetration never overrides condition resistance. A two-second stun at 25% control resistance lasts 1.5 seconds.
- On a marked Undead with −25% Holy defense, 40 player Physical + 10 Fire yields 50 Holy + 10 Fire. Neither the marking hit nor an NPC attack converts. Credit only the final types.
- Test Vitality against an explicitly applied physical control effect, separately from elemental defenses. Document the provisional formula. Test [mixed overkill](../../docs/combat.md#elemental-buildup) on a target with 8 HP. A 30 Fire + 10 Cold hit credits 6 and 2. Add 40 True and expect 3 and 1. Check a phase change, saved fractional remainder and changed maximum HP.
- Table-test every condition. A Burning tick cannot feed itself. Save midway through decay and a stack, hit with a different element and compare against uninterrupted play.

## Verification

Add condition, control and buildup coverage, including multiple crossings in a single hit. Run the new or extended coverage alongside these regression suites.

```sh
godot --headless --script res://tests/run.gd -- character_stats interaction_sim world_changes world_snapshot save_exit
```

## Documentation

Record each implemented effect, its provisional values and the saved buildup fields. Update [combat.md](../../docs/combat.md), [monsters.md](../../docs/monsters.md), [attributes.md](../../docs/attributes.md).
