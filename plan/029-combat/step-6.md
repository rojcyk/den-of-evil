# 29.6 · Resolve recovery and distinguish final death

[29 · Combat, skills and effects](index.md)

**Depends on** — [29.5](step-5.md)

## Implementation

Use the same hit outcome for life and mana steal, flat gains per hit and per kill, and the zero-HP decision. Base steal on actual HP removed. Direct weapon attacks and abilities qualify against every monster family. Require explicit permission for spells. Exclude objects, environmental damage and periodic ticks from steal. Apply fractional natural regeneration per gameplay second. Keep mana regeneration tied to Intelligence and cap both pools.

After per-hit effects, check prevention, then an authored phase change or resurrection. Consume each one-time source exactly once. Otherwise produce one final outcome identified by the target instance and encounter. Only final death releases kill rewards, kill recovery and until-death expiry. Queue the appropriate reaction through 29.4. Implement a test recipient for [NPC and object outcomes](../030-encounters/step-1.md) and [player loss](../032-death/step-1.md) without wiring either into live play yet.

## Acceptance checks

- A 500 damage hit against 5 remaining HP at 10% steal restores 0.5. Mana steal works on a manaless target. Repeat across families, permitted and ordinary spells, blocked hits and periodic damage. A door grants no recovery. No gains on block.
- Vary Vitality and Intelligence independently. Check the configured HP and mana regeneration respectively, including fractional ticks at both caps. Repeated practice hits and resets must not supply campaign recovery, trigger rewards or advance objectives. Recheck with the real consumers when integrated.
- End an encounter wounded. Only configured regeneration changes pools. Pause, change maps and restore without receiving a bonus tick.
- Exercise prevention, an authored second phase and a final lethal hit. No preliminary kill reward or until-death removal. Resave after the phase, resume, finish it and submit the same final result twice. One death trigger and one kill gain occur.
- Verify an active potion cannot heal a finally dead actor on a later tick. The resettable practice zombie cannot pay kill recovery or XP.
- Resolve two lethal hits in one tick deterministically. Stun alone never produces a death or a separate downed state.

## Verification

Add recovery and lifecycle tests with a recording outcome recipient. Run the new or extended coverage alongside these regression suites.

```sh
godot --headless --script res://tests/run.gd -- character_stats world_manager world_changes world_snapshot save_exit
```

## Documentation

Explain hit versus kill attribution, regeneration timing and the final outcome consumed by later steps. Update [combat.md](../../docs/combat.md), [attributes.md](../../docs/attributes.md), [architecture.md](../../docs/architecture.md).
