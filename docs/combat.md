# Combat and abilities

**Current build.** Try repeating melee attacks against [Ashwick's zombie](#practice-in-ashwick) or the patrolling skeleton in [Grave Watch](#play-grave-watch). The game tracks [health and mana](#health-and-mana-in-the-current-build), shows [character statistics](attributes.md#statistics-in-the-current-build) and resolves [supplied hits](#supplied-hits-in-the-current-build). Manual abilities, regeneration and final death remain planned. Numbers used for tuning are starting points.

The [Section 11 implementation plan](../plan/section-11.md) maps these rules to build steps, prerequisites and playable checks.

## Health and mana in the current build

The [meters](platforms-and-ui.md#health-and-mana-meters) show current and maximum HP and mana. Travel and loading a checkpoint preserve fractional amounts. In [simulation tests](architecture.md#health-and-mana), four losses of 0.25 remove exactly 1 HP. A hit for 500 against 5 remaining HP removes 5. Healing and mana restoration stop at the current maximum. An unaffordable cost spends nothing.

**Depletion** means HP just fell from a positive value to zero. The simulation reports it once. More damage at zero and restoring a checkpoint at zero report nothing. Healing above zero allows another crossing. Depletion alone leaves the owner in place and grants no rewards. [Death and destruction](#death-and-destruction) will resolve separately.

## Supplied hits in the current build

The [simulation](architecture.md#resolving-a-supplied-hit) resolves a supplied action against one or more targets in stable ID order. The caller says whether the attack made physical contact with each target. Without contact, the attack misses before any random draw. With contact, a successful evasion roll can still prevent the hit. An attack that connects but loses all its damage to armor or block still counts as a hit.

The [hit order](#resolving-a-hit) runs through HP loss. Each target gets independent damage rolls, one shared critical roll for eligible components and one eligible block roll from any direction. [True damage](#true-damage-and-fractional-health) stays fixed. The result records the final amounts by type and the HP actually lost. Use that result for feedback and later effects.

For example, an already rolled hit of 40 Physical and 20 Fire against 10 armor and 25% Fire resistance leaves 30 Physical and 15 Fire. The total is 45 even when the target has only 5 HP to lose.

The caller can supply an existing [Smited mark](#conditions) and a signed change to incoming damage. Projectiles, automatic condition tracking, madness and triggered effects come later.

## Practice in Ashwick

In the regular game, choose **M → Ashwick graveyard** or [walk there from the well](ashwick.md#graveyard-sword-practice). The iron practice sword appears automatically. Click or tap the zombie to start attacking. Select open ground to stop. Movement cancels preparation but leaves the next legal start time intact. Maps travel becomes available again when that delay expires.

**Practice tuning.** The sword rolls 9–15 Physical at 1.2 attacks per second. The stationary zombie starts with 100 HP and 2 armor. It never retaliates or grants rewards. At zero HP, right-click or hold and choose **Reset** to restore its health. Your bag and equipment stay unchanged.

**Save and Exit** preserves HP and [attack timing](architecture.md#player-and-world-snapshots). A saved wind-up can still connect once. A strike already in recovery never deals its damage again.

## Play Grave Watch

Launch the [isolated scene](../game/combat/grave_watch.tscn) from the project root.

```sh
godot --path . --scene res://game/combat/grave_watch.tscn
```

Grave Watch uses a separate save and a copy of Ashwick's commons. Here an unarmed skeleton patrols the graves in place of the zombie. It never strikes back. The traveller's clothing and sword are visual props. The encounter supplies the attack directly, with no change to inventory or equipment.

1. Choose **Retry** for a fresh encounter. From the starting tile (−10, −5), click or tap the watchman. The traveller approaches, turns, swings and repeats. Watch the HP bar and the amount actually lost. **Miss** means the swing lost contact. **Evaded** means the target avoided contact damage. **Blocked** includes any loss after the block. **No damage** means the blow connected but removed no HP.
2. Select open ground to cancel. To see the traveller follow, walk to (−8, −6), just east of the patrol. Attack while the skeleton pauses at (−9, −7). As it heads west to (−11, −7), the traveller must close the gap. A swing that loses reach during preparation can miss.
3. Right-click or long-press the watchman and choose **Examine**. Try the church door or locked church chest next. Their ordinary actions stay available. Choose **Attack** explicitly to damage them. At zero HP the target stops accepting attacks. It remains in place and grants no loot or other death effects.
4. Open Settings during a swing. Both actors pause. Choose **Save and Exit**, then relaunch the same scene. A wind-up can still land once. Recovery continues without a second hit. **Retry** resets the encounter, including its rolls.

**Preview tuning.** The [encounter](../game/combat/grave_watch_map.gd) rolls 6–22 Physical per swing against 100 HP, 9 armor, 15% evasion and a 20% chance to block half the remaining damage. The attack uses the [1.8 attacks per second example](#attack-timing). Contact falls 13/30 of the way through each swing. The [simulation](architecture.md#repeating-melee) drives the animation and feedback.

## What combat owns

Combat checks targeting, range, timing, costs, cooldowns, damage, effects and [death or destruction](#death-and-destruction). A shared rule should work for the player, [NPCs](monsters.md), traps and destructible objects wherever applicable. Only the player equips items. Each NPC definition supplies its attributes, one armor value, attacks and abilities independently of the model.

### Attack timing

1. Select a legal target. Approach it using the [normal movement rules](navigation.md#movement-rules), face it and start the wind-up.
2. At execution, check that the attack can still connect or launch. Resolve a melee strike or release a projectile. An arrow in flight can miss even after a valid release.
3. Recover before the next attack. Repeat on the same target, following it when it moves out of range. Stop on death, loss of a valid route or target, inability to act, or a new movement or targeting command. Never pick a replacement victim automatically.
4. **Planned.** A manual ability takes priority. Resume the original attack afterwards if the target is still valid and the player has issued no replacement command.

Movement can cancel a wind-up or interrupt the recovery animation. It cannot undo a released attack or advance the next legal attack time. Use [simulation time](navigation.md#timing) independently of walk speed, frame rate or animation playback.

Measure attack speed in attacks per second. Add speed bonuses before multiplying the base rate. At 1.2 attacks per second, +20% and +30% give 1.8 attacks per second, about 0.56 seconds between starts. Attack speed and casting speed are distinct.

## What a skill supplies

A skill supplies its target rules, reach, area, timing, [mana](attributes.md#mana-and-movement) cost, cooldown, damage components and effects. New combinations of existing rules need only a skill definition. [Learning a skill](progression.md#125-learning-abilities), its rank and the [current loadout](progression.md#128-controls-and-loadout) determine what the player can select. Check current requirements when using it. Attributes provide no automatic damage multiplier.

| Action | Interruption and cost |
| --- | --- |
| Basic attack or ordinary cast | Movement or stun cancels preparation. Ordinary damage alone lets it continue. |
| Channeled ability | Taking damage interrupts every channel. Movement rules belong to the ability. Pay mana as the channel runs. |
| Instant ability or potion | Executes immediately if the character can act. Drinking a [potion](economy.md#potions) starts gradual recovery with no wind-up or cooldown. |
| [Scroll of Escape](dungeon.md#getting-back-to-ashwick) | Movement, damage or stun cancels the cast. On success spend one scroll and retire the dungeon together. |
| [Change an active ability slot](progression.md#128-controls-and-loadout) | Movement, damage or stun cancels the three-second preparation. Keep the old assignment on cancellation and preserve ability cooldowns on success. |
| Open a chest | Taking damage leaves the interaction intact. Normal access and distance rules still apply. |

Check resources before execution. For an ordinary ability, deduct mana and start its cooldown once at execution. A cancelled wind-up costs nothing. A miss, evasion or ineffective hit after release earns no refund.

Use actual action restrictions, such as Stunned or Silenced, for gameplay. No general in-combat flag is required for V1. Music may respond to engagement separately.

## Reach, projectiles and areas

**All melee attacks have one tile of reach**, including polearms and two-handed weapons. Check the nearest occupied part of a target's footprint. Include all eight adjacent tiles with an unobstructed connection. No strikes through closed boundaries, blocked diagonal corners or a ceiling.

A normal shot follows its launch trajectory. A moving target can step clear and another eligible target can intercept it. Check the path between successive simulation positions so even a fast arrow cannot skip an intervening door or character. Walls, closed doors, solid obstacles and elevation affect line of sight. A balcony shot can reach an exposed enemy below.

- **Ordinary shots.** Define speed and maximum travel distance. A hit stops the projectile unless it can pierce or chain. Piercing continues along the path. Chaining redirects to up to a stated number of additional targets.
- **Homing shots.** Explicitly support steering toward a target while respecting obstacles and distance. No bouncing, separate projectile radius or time-based chain duration. A projectile ends on a stopping collision or at its range limit.
- **Ammunition.** Ordinary ammunition is unlimited. Special ammunition is consumable. A released special shot spends its ammunition even if it misses.
- **Targeting shapes.** Support single target, self, circle, cone, line, arc, ring, chain and persistent ground area. An impact ability can have its own area of effect independently of the projectile path.

**Committed attacks.** A dead actor cannot begin another attack. A released projectile, an applied effect or an authorized death reaction can resolve after the source dies. Preserve source, attribution, release values and the original trigger chain. Check the recipient and location at impact. A projectile stays on its [own floor](dungeon.md#one-active-dungeon) and freezes while that floor is inactive. Retiring a run discards its pending floor effects. Player-bound effects keep their own lifetimes.

**Predictive aiming.** Automatic ranged attacks lead a moving target using its motion and the projectile's speed at release. An ordinary arrow continues along that trajectory even if the target turns. Only a homing shot can steer after launch. Test a target walking across a corridor, changing direction and stepping behind cover.

### Collateral damage

Against an ally or neutral villager, choose **Attack** in the interaction menu first and then select the target. Leave it out of normal conversation and trade actions. Selecting an enemy starts the repeating attack. A destructible object retains its explicit Attack action. Once an attack is released, apply its actual path and area consistently. A villager caught in a blast takes damage. Any player-caused HP loss immediately turns a surviving victim hostile, even if accidental. Close their services and retain hostility after travel, return from death and restart. Witnesses do not join in. If the victim dies, resolve final death once. A door or chest in the affected area takes its own hit using its defenses. Resolve [broken chests](interactions.md#breaking-doors-and-chests) once, including any lost contents. Ordinary scenery and items without damageable state remain unaffected.

## Evasion and blocking

For an eligible attack, roll evasion once per target after checking physical contact. Effective evasion is the defender's evasion minus attacker accuracy, limited to 0–75%. Hit chance is the remainder. With 20% evasion and 8% accuracy the attack has an 88% chance to hit. With zero evasion an otherwise valid attack connects.

| Source | Evasion check | Default block |
| --- | --- | --- |
| Basic melee or ranged weapon attack | Yes | Yes |
| Direct weapon ability | Usually | Yes if blockable |
| Magical projectile or area spell | No | No |
| Hazard, environmental damage or periodic tick | No | No |
| Attack against a door or chest | No | No |

Stepping out of a projectile's path avoids contact before a statistical roll. A spell can miss that way too.

Block is automatic from any direction, with no stamina cost. Roll **Block Chance** once per eligible hit, capped at 75%. **Block Amount** removes a percentage of the eligible damage left after defenses, up to 100%. A shield with 30% chance and 50% amount halves qualifying hits when the roll succeeds. A specific shield or passive can also permit blocking spells. Blocking grants no life or mana.

## Critical strikes

Start with 5% chance and a 150% multiplier. Add bonuses to each statistic. Effective chance stops at 100%, with no extra critical tiers. Roll once per hit against each target. Apply the same result to all eligible components of a mixed hit. Each victim of an area attack gets an independent roll.

Basic attacks, melee and ranged abilities, direct spells and direct area hits can critically strike. Periodic damage and environmental hazards require an explicit skill or passive to allow critical strikes. [True damage](#true-damage-and-fractional-health) stays fixed even in a mixed critical hit.

## Damage types

An attack can carry several types of damage. Combine contributions of the same type within a hit and resolve each type separately. Physical is one type across all weapons.

| Damage type | Defense | Related conditions |
| --- | --- | --- |
| Physical | Armor | Bleeding, Stunned, Crippled, Weakened, Armor Broken |
| Fire | Fire resistance | Burning |
| Cold | Cold resistance | Chilled |
| Lightning | Lightning resistance | Shocked |
| Poison | Poison resistance | Poisoned |
| Corruption | Corruption resistance | Corrupted |
| Holy | Target's Holy resistance | Smited |
| True | Bypasses armor and resistances | None by default |

**Only the player deals Holy damage.** The [player's five resistances](attributes.md#statistics-in-the-current-build) cover Fire, Cold, Lightning, Poison and Corruption. NPCs and destructible objects can also resist Holy. For example, a Human NPC with +50% Holy resistance takes 50 damage from a player's 100 Holy hit before other modifiers.

The proposed [family defenses](monsters.md#proposed-starting-defenses) make Undead and Demons take extra Holy damage and Humans, Beasts, Constructs and Spirits take less. Apply this through the target's defense once, without an additional family multiplier.

## Armor and resistances

Characters and damageable objects start with zero armor and resistances unless their definitions or effects supply defenses. Stacking has no diminishing returns.

- **Armor** subtracts a flat amount from the Physical component of each hit, down to zero. With 20 armor, a hit for 15 Physical deals zero and a hit for 50 deals 30. Apply flat armor penetration to the current armor, stopping at zero.
- **Resistances** add as signed percentages. Against 100 Fire damage, +25% leaves 75 damage and −25% leaves 125.
- **Reduction** changes the target's defenses for all attackers. Apply it alongside bonuses before the ordinary resistance cap of 75%. Starting from +100%, a curse worth −40 percentage points leaves +60%, so a 100 Fire hit deals 40.
- **Penetration** changes only that attack. Subtract it after the cap. A target with +120% Fire resistance is capped at 75%. A hit with 30 points of Fire penetration sees 45% and deals 55 out of 100. Against +20% the same penetration produces −10%, so the hit deals 110.

## Immunities

Explicit damage immunity starts an elemental resistance at **90%**. Ignore ordinary positive points for that type. Subtract each weakness or reduction, whether authored on the target or supplied by a modifier. Ordinary stacking alone still caps at 75%. A 100 Poison hit against 90% Poison resistance deals 10 before other modifiers. Display the actual percentage to avoid promising complete protection.

**Both resistance reduction and penetration work against the 90% exception.** A curse worth −20 percentage points lowers 90% to 70% for all attackers. A hit with another 15 points of penetration faces 55% and deals 45 out of 100. With no curse, that same hit faces 75% and deals 25. Never apply the ordinary 75% cap to the exceptional resistance first.

**Condition immunity gives a 90% chance to resist an application.** First check whether the target can suffer the condition at all. A door or a bare skeleton cannot bleed. For a target that can bleed, an otherwise successful application still has a 10% chance to get through Bleeding immunity.

Keep damage resistance, condition resistance and control duration separate. Fire resistance changes the damage taken. It does not shorten Burning or supply the 90% condition check. Damage penetration never bypasses condition resistance.

## Resolving a hit

1. Validate the target, contact and evasion. An area can affect several targets. Resolve each independently.
2. Roll base and added flat damage. Group by type. Apply applicable percentage increases additively. Two bonuses of +20% and +30% give +50%. Omit bonuses gated by a low-health threshold.
3. Apply the critical result and any existing [Smited mark](#conditions). Resolve each component against its effective defenses. Apply armor only once to any remaining Physical damage in this hit.
4. Check block and apply its reduction to eligible components. Apply incoming damage modifiers such as [madness](dungeon.md#madness-and-fear). Keep [True damage](#true-damage-and-fractional-health) fixed throughout.
5. Deduct health. Resolve eligible conditions, recovery and triggered effects. Check [death or destruction](#death-and-destruction) before granting rewards.

**Example.** A critical hit at 150% turns 40 Physical and 20 Fire into 60 and 30. The victim has 20 armor and 45% Fire resistance. With 10 armor penetration and 5 points of Fire penetration, the attack faces 10 armor and 40% Fire resistance. That leaves 50 Physical and 18 Fire. A successful 50% block leaves 34 damage. A further 50% increase to damage received makes that 51. Including 40 True in the same hit brings the total to 91.

### True damage and fractional health

**True damage is fixed once a hit connects with a valid, damageable target.** It bypasses armor, resistances, blocking and all incoming damage modifiers, including protective passives, Shocked and madness. A hit for 40 True always deals 40 before limiting health loss to the target's remaining HP.

If a mixed hit has 20 Physical left after defenses plus 40 True, a 50% madness penalty gives 30 Physical plus 40 True, for 70 total.

Keep fractional damage, HP and recovery inside the simulation. Test death using the actual HP value. For a living character, round displayed current HP up to a whole point. At 0.2 HP show 1 HP. Show zero only when no health remains. Four ticks of 0.25 damage must remove exactly 1 HP.

## Conditions

Each elemental damage type has one associated condition for V1. A condition is a [passive](#passives-and-effects). A successful damage roll and a successful condition application are distinct.

| Condition | Effect |
| --- | --- |
| Bleeding | Periodic Physical damage. |
| Stunned | Prevents movement and actions. |
| Crippled | Reduces movement speed. |
| Weakened | Reduces Physical damage dealt. |
| Armor Broken | Reduces armor. |
| Burning | Periodic Fire damage. |
| Chilled | Slows movement, attacks and casting. |
| Shocked | Increases damage received. |
| Poisoned | Periodic Poison damage. |
| Corrupted | Reduces applicable resistances. |
| Smited | Turns the player's Physical hits against the marked target into Holy damage. |
| [Fear](dungeon.md#madness-and-fear) | Accelerates madness accumulation. |
| Silenced | Prevents spellcasting. |
| Rooted | Prevents movement. |
| Blinded | Reduces accuracy. |
| Slowed | Reduces movement speed. |
| Exhausted | Reduces attack and casting speed. |

**Smited marks a target.** While marked, the Physical part of subsequent hits from the player resolves as Holy. Check Holy resistance once in place of armor for that component. Leave all other damage types, the hit that applied the mark and every NPC attack unchanged. This is a specific rule for Smited. No general damage conversion system is planned.

For example, the player hits a marked Undead for 40 Physical and 10 Fire. With −25% Holy resistance and no Fire resistance, it takes 50 Holy and 10 Fire. An allied NPC's Physical attack against the same target still goes through armor.

**Control.** After a successful application, crowd control resistance reduces the duration of applicable disabling effects. At 25% control resistance, a two-second stun lasts 1.5 seconds. A boss may have individual resistances, 90% condition immunity or temporary protection after a disabling effect. No universal diminishing returns.

### Elemental buildup

Each eligible player or NPC definition supplies a positive threshold as a percentage of **maximum HP**. World objects must opt in explicitly. Keep unspent progress in damage points when maximum HP changes. Use the current threshold on the next eligible hit. Track progress separately on each target for Fire → Burning, Cold → Chilled, Lightning → Shocked, Poison → Poisoned, Corruption → Corrupted and Holy → Smited. Physical conditions remain specific to attacks and abilities. True damage contributes nothing.

1. Add the direct damage actually taken from each element after mitigation and incoming modifiers. A fully blocked hit adds zero. Periodic ticks cannot feed buildup. Count each component once under its final damage type. On overkill multiply each final component by actual HP lost divided by the total hit after mitigation. Include all components in the denominator, even Physical and True, but only eligible elements build progress. Zero total damage adds nothing.
2. Each full threshold earns one attempt to apply the corresponding condition. Spend that amount even if the target resists. Carry the remainder forward, including when a single hit crosses several thresholds. There is no additional roll per hit.
3. Check condition eligibility and [condition immunity](#immunities) independently for each attempt. A target with Burning immunity has a 90% chance to resist each Burning application. Damage penetration can increase buildup by increasing damage dealt, but cannot bypass that separate check.
4. Each successful application has fixed strength per stack. A larger hit earns more attempts without making individual stacks stronger. Follow the condition's [reapplication policy](#passives-and-effects).
5. After a period without damage contributing to that element, gradually decay its unspent progress toward zero. Other elements do not restart its timer. Active stacks have their own durations.

**Mixed overkill.** A hit of 30 Fire and 10 Cold against 8 HP credits 6 Fire and 2 Cold. With 40 additional True the credit falls to 3 Fire and 1 Cold. True accounts for the remaining 4 HP lost and grants no buildup.

**Example.** A monster with 200 maximum HP and a 10% threshold needs 20 Fire damage per Burning application. Before decay, twenty hits of 1, four hits of 5 and one hit of 20 each earn one attempt. A hit dealing 45 Fire after mitigation earns two attempts and leaves 5 toward the next. With 90% Burning immunity, either, both or neither attempt can succeed. The remainder is still 5.

The percentages, inactivity delay and decay rate are tuning values. Advanced conditions such as Scorched from Burning or Frozen from Chilled can wait.

## Recovery

Life and mana steal use actual HP removed by an eligible hit after mitigation, limited by the victim's remaining health. A 500 damage hit against a monster with 5 HP restores 0.5 HP at 10% life steal. Mana steal does not require the victim to have mana.

All monster families qualify, including Undead, Spirits and Constructs. Direct weapon attacks and weapon abilities qualify. Spells must explicitly allow stealing. Periodic damage, environmental damage and attacks against world objects never grant it. Avoid using destructible objects to farm any on-hit recovery.

Support flat life and mana gained on hit or kill and natural regeneration per second. Omit recovery on block and bonuses to healing received. Ending an encounter gives no automatic refill. Each health or mana potion adds an independent timed recovery effect. Concurrent doses add their rates and expire separately. Potions and recovery skills should cost meaningful gold or mana.

## Passives and effects

An **effect** is one change, such as restoring HP, modifying armor or preventing movement. A **passive** applies one or more effects automatically. It can help, harm or do both. **Keystone passives** can exchange a fundamental benefit for a drawback.

Players, NPCs and world objects can have passives. Equipment grants its passives only while worn and [eligible](attributes.md#requirements). Consuming an item can grant a temporary or permanent passive. Drinking a [potion](economy.md#potions) is instant and starts gradual recovery.

Each repeatable passive defines what happens on reapplication. Choose the policy for each condition later.

| Policy | Example with two seconds left and a new five-second application |
| --- | --- |
| Refresh | Reset to five seconds. |
| Extend | Add five seconds for seven seconds total. |
| Stack | Add a stack. Specify a limit if needed and whether stacks share an expiry or expire individually. |

**Lifetimes.** Support permanent, while equipped, timed, within a specified number of tiles, until consumed, until death and until leaving the dungeon. A trip back to Ashwick ends a dungeon-only passive even if the instance remains active. Stairs within that dungeon and Save and Exit preserve it. Conditional lifetimes remain open. Avoid low-health thresholds and omit a while-channeling lifetime for now.

Use the gameplay clock for active timers. A pause or time offline advances nothing. Track timed sources and pending ticks so changing maps, removing gear or restoring a character cannot apply a bonus twice.

### Preventing infinite effect chains

**Finite chain reactions are allowed.** For example, a Volatile monster dies and its explosion kills a second Volatile monster. The second explosion breaks a nearby door. Each monster explodes once, the door breaks once and each reward is granted once.

- Give each initial attack or independent event its own origin. Track each trigger by its source instance and effect within the chain. Two monsters can share the same passive definition and still trigger separately. If A triggers B and B tries to trigger A again on the same branch, stop before the second A. A later independent attack can trigger a repeatable passive again.
- Periodic damage cannot activate ordinary on-hit effects. Burning ticks cannot apply new Burning stacks. A delayed follow-up cannot bypass the rule by starting on a later tick.
- Bound projectile chains by the allowed number of targets. Death rewards and triggered destruction belong to a single resolved outcome.
- Test the two-monster example, a self-trigger, a cycle involving two different passives, a delayed cycle across save and restore, and a valid second attack. Each chain must end without duplicating a reward or suppressing an independent hit.

## Death and destruction

At zero HP check death prevention first, then any explicitly authored phase change or resurrection. Otherwise resolve final death, death effects, rewards, quest progress and removal or remains exactly once. There is no separate downed state. A stun temporarily restricts actions while the target remains alive. A monster that rises again cannot pay twice for the same encounter.

Named village deaths persist for that character. Final death closes the NPC’s services and [fails their unfinished personal quests](npcs-and-quests.md#149-death-of-a-quest-npc) once. A dungeon reset does not revive villagers.

Destructible doors and chests use the same damage and defense rules. They can have passives and destruction effects but cannot evade, block, bleed, experience fear or grant steal. [Player death](dungeon.md#death-and-the-grave) costs the backpack everywhere. Only death in the church dungeon retires the run. Resolve [simultaneous boss and player deaths](dungeon.md#boss-encounters) before applying level gains, travel or rewards.

## Outcomes and feedback

The simulation determines results. [Graphics](graphics.md) and [audio](audio.md) communicate them. Camera angle, frame rate or disabled effects cannot change who was hit. Show when an attack misses, is evaded, is blocked or deals zero through defenses.

For [Save and Exit](world-plan.md#save-and-exit), restore the actor, target and source identities within the correct map, instance and floor. Preserve fractional resources, cooldowns, committed attack timing, in-flight shots, passive stacks and timers, each target's elemental buildup and remaining decay delays, outstanding triggered effects and already resolved outcomes. Restoring an arrow in flight must neither fire a second shot nor charge the mana and ammunition again. Scene unloading must not reset combat.

## Later design and exclusions

**Later design.** Tune condition values, stacking policies and advanced conditions later. Leave conditional passive lifetimes and bonuses against particular conditions open. [Dual wielding and quick weapon-set switching](progression.md#124-weapons-and-off-hands) are outside V1.

**Excluded.** No executions below an HP threshold or thorns. Keep general damage conversion, reflection, pulls, knockback, shared damage, summoning, pets, corpse consumption, corpse explosion, dodge rolls, manual parrying, durability and PvP out of V1. A monster's own one-time death effect is distinct from an ability that detonates an existing corpse.
