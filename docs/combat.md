# Combat and abilities

Combat combines **automatic basic attacks** with **manually activated abilities**. The player selects a target for basic attacks and decides when to use a skill. Combat shares the same grid, character collision and responsive command handling as exploration.

## What combat owns

The core combat system determines whether a target is valid, whether an attack is in range, when it can execute and how it affects the target. It owns damage resolution, attack timing, resource costs, cooldown rules, area targeting, effects and [death or destruction](entities.md#health-and-lifecycle). [Equipment](items-and-loot.md#item-functions) can modify the player's attributes. [NPC definitions](monsters.md) supply their own attributes, one armor value, attacks and abilities independently of the model.

Attacks and abilities can have different timings. Walking, running and rendering speed do not set the attack rate. A new command can replace a pending approach or attack. A resolved hit remains part of the world state.

## What a skill supplies

Skills, abilities and passives are extensible content. Every character has [mana](attributes.md#mana-and-movement). For example, an area attack might specify a radius, damage type, mana cost, cooldown and associated effects. Combat checks the cost, identifies valid targets in that radius, resolves damage and starts the cooldown. Other skills can reuse the same rules with different values.

If a skill needs a genuinely new mechanic, define that rule in the core so other skills can use it. A new combination of existing mechanics should require only a skill definition.

## Damage types

Resolve each part of a mixed hit separately. The attack or ability specifies which additional effects it can apply. Fire damage alone does not guarantee burning.

| Damage type | Defense | Possible additional effects |
| --- | --- | --- |
| Physical | Armor | Bleeding, stun |
| Fire | Fire resistance | Burning |
| Cold | Cold resistance | Chill, freeze |
| Lightning | Lightning resistance | Shock, paralysis |
| Poison | Poison resistance | Poisoned |
| Corruption | Corruption resistance | Decay, corruption |
| Holy | Holy resistance | Smite, purification |
| True | Bypasses armor and resistances | — |

Physical is a single damage type for all weapons. True damage still requires a valid target that can take damage.

## Armor and resistances

Characters and damageable objects start with zero armor and zero resistance unless their definitions or modifiers supply defenses. Stacking has no diminishing returns.

- **Armor** subtracts a flat amount from the physical part of each hit, down to zero. With 20 armor, a hit for 15 physical damage deals zero and a hit for 50 deals 30.
- **Resistances** add as signed percentages. Positive values reduce damage and negative values increase it. Against 100 fire damage, +25% fire resistance leaves 75 damage and −25% leaves 125.
- **The effective resistance cap is 75%.** Apply the cap after adding bonuses and penalties. A character with +100% fire resistance takes 25 damage from 100 fire damage. A curse subtracting 40 percentage points leaves +60% resistance, so the same hit now deals 40.

**Mixed hit example.** A sword deals 35 physical and 20 fire damage. Against 10 armor and 25% fire resistance, the physical part deals 25 and the fire part deals 15. The target loses 40 HP.

## Immunities

Immunity is explicit and separate from the resistance cap. It can cover a damage type, a condition, a particular ability, an item or group of weapons, or an environmental hazard. A target can take fire damage while immune to burning.

For each effect, first check whether it can apply to this target. Then check whether the target currently has immunity. Bleeding requires a target that can bleed. A door or skeleton fails the first check. A human wearing a ring that prevents bleeding passes the first check and is protected by the second.

## Passives and effects

An **effect** is one change, such as restoring HP, increasing armor, granting immunity or preventing movement. A **passive** applies one or more effects automatically. It can help, harm or do both. Beneficial and harmful passives share the same rules.

Passives can belong to players, NPCs and world objects. Equipment can grant them to the wearer. Consumables can grant temporary or permanent passives. An instant heal applies an effect directly. Regeneration over time is a passive.

| Example passive | When it applies | Effects |
| --- | --- | --- |
| Thick skin | Always | Increases armor |
| Poisoned | For a limited time | Deals damage periodically |
| [Fear](dungeon.md#madness-and-fear) | For a limited time | Accelerates the buildup of madness |
| Bloodlust | While health is low | Increases attack speed |
| Berserk | For a limited time | Raises damage and lowers armor |
| Volatile | When the object is destroyed | Damages nearby targets once |

**Keystone passives** can change a fundamental rule in exchange for a drawback. For example, a keystone could double spell damage while halving maximum health.

Specific stacking rules, repeat applications and how temporary passives expire during travel or after a restart remain open. See [character attributes and progression](attributes.md) for requirements, redistribution and the open decisions on scaling.

## Outcomes and feedback

The simulation determines the result. [Graphics](graphics.md) and [audio](audio.md) communicate it. A delayed or disabled effect cannot change who was hit, when damage occurred or whether an enemy died. On death, the [loot system](items-and-loot.md) handles any drop.

**Check the result.** Select an enemy, let basic attacks repeat, activate a manual ability and redirect the player. Repeat with enhanced effects off. Target legality, cooldowns and damage should follow the same rules in both runs.
