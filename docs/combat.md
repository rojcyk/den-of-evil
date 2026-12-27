# Combat and abilities

Combat combines **automatic basic attacks** with **manually activated abilities**. The player selects a target for basic attacks and decides when to use a skill. Combat shares the same grid, character collision and responsive command handling as exploration.

## What combat owns

The core combat system determines whether a target is valid, whether an attack is in range, when it can execute and how it affects the target. It owns damage resolution, attack timing, resource costs, cooldown rules, area targeting, status application and death. Character state supplies attributes. [Equipment](items-and-loot.md) can modify them.

Attacks and abilities can have different timings. Walking, running and rendering speed do not set the attack rate. A new command can replace a pending approach or attack. A resolved hit remains part of the world state.

## What a skill supplies

Skills, abilities and status effects are extensible content. For example, an area attack might specify a radius, damage type, health cost, cooldown and associated effects. Combat checks the cost, identifies valid targets in that radius, resolves damage and starts the cooldown. Other skills can reuse the same rules with different values.

If a skill needs a genuinely new mechanic, define that rule in the core so other skills can use it. A new combination of existing mechanics should require only a skill definition.

## Outcomes and feedback

The simulation determines the result. [Graphics](graphics.md) and [audio](audio.md) communicate it. A delayed or disabled effect cannot change who was hit, when damage occurred or whether an enemy died. On death, the [loot system](items-and-loot.md) handles any drop.

**Check the result.** Select an enemy, let basic attacks repeat, activate a manual ability and redirect the player. Repeat with enhanced effects off. Target legality, cooldowns and damage should follow the same rules in both runs.
