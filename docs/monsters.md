# Monsters

Monsters follow the same [NPC rules](entities.md#npcs-and-relationships) as villagers. The model shows what the player faces. Define the attributes, one armor value, attacks, damage and abilities separately to match that appearance. Changing a model cannot change combat or [what drops](item-generation.md).

Each monster definition sets its [elemental buildup threshold](combat.md#elemental-buildup) as a percentage of maximum HP. This lets two monsters with the same health require different amounts of damage to inflict a condition. A boss with a large health pool can use a smaller percentage.

## Families

Use family for target selection and damage rules. An attack can deal extra damage to Undead, or an effect can reduce damage received from Demons. A family can suggest starting defenses. Leave movement, skills, behavior and elite modifiers to the individual monster.

### Proposed starting defenses

Use a family as a starting point when authoring a monster. The agreed Holy resistance defaults are 50% for Humans and 90% for Constructs and Spirits. Other numbers below are tuning examples at one early area level. A variant can replace a starting value. Store one resulting defense profile on the definition so the family bonus cannot be applied twice.

| Family | Suggested defenses and weaknesses |
| --- | --- |
| Human | +50% Holy resistance. |
| Beast | −15% Fire resistance and +25% Holy resistance. |
| Undead | 90% Poison resistance, 90% chance to resist Poisoned and Bleeding where applicable, −25% Holy resistance. |
| Demon | +25% Fire resistance and −25% Holy resistance. |
| Construct | 12 armor and 90% Holy resistance. |
| Spirit | 8 armor to represent a weapon passing through it and 90% Holy resistance. |

Unlisted values start at zero. A 20 Physical hit deals 20 to a Human, 12 to a Spirit and 8 to a Construct. The same 8 armor stops an 8 Physical hit entirely but leaves 72 from an 80 Physical hit. This uses the existing [flat armor rule](combat.md#armor-and-resistances) without a seventh resistance. True damage bypasses both defenses.

Only the player deals Holy damage. Before penetration, a 100 Holy hit deals 125 to Undead and Demons, 75 to Beasts, 50 to Humans and 10 to Constructs and Spirits. The last two use the [90% exception](combat.md#immunities) to the ordinary 75% cap. With 20 points of Holy penetration, that same hit deals 30 to either one.

[Damage and conditions](combat.md#immunities) are separate. Against the example Undead, 100 Poison damage deals 10 before penetration. If Poisoned would apply, it has a 10% chance to get through the separate condition defense. A bare skeleton cannot bleed in the first place.

## Variants, levels and ranks

- **Variant** describes the recognizable opponent and its normal attacks. A Skeleton Archer and a Skeleton Priest are both Undead.
- **Level** places it in progression and supplies the level for its drops. The [area](item-generation.md#area-source-and-item-levels) influences this independently of rank.
- **Rank** indicates whether this is an ordinary opponent, a combination of modifiers or an individually designed encounter.

Each definition supplies base [kill XP](progression.md#121-experience-and-levels). The defeated NPC's level and rank modify the award. These XP multipliers are separate from combat statistics. Unique and Boss combat values remain individually authored.

| Rank | Color | Name and creation |
| --- | --- | --- |
| Normal | White | Variant name and base abilities. |
| Magic | Blue | Variant name with a short list of rolled modifiers. |
| Rare | Yellow | Variant name with more rolled modifiers. |
| Unique | Orange | Individual name, model, abilities and values. |
| Boss | Red | Individual name, model, abilities and values. |

**Proposed counts.** Start with 1–2 modifiers for Magic and 2–4 for Rare. Display the labels separately. A level 9 Rare **Skeleton Archer** could show **Frenzied · Cold Resistant · Terrifying** under its name. Changing one modifier leaves the name and level intact.

### Skeleton variants

The [Asset Map](ashwick.md#asset-map) shows the models in their rigged rest poses. Attacks here illustrate the planned differences in play.

| Variant | Visible distinction | Example attack or ability |
| --- | --- | --- |
| Skeleton | Empty hands, bare ribs, forward lean | Rakes at close range. |
| Skeleton Guard | Sword and shield | Blocks and bashes with the shield. |
| Skeleton Archer | Drawn bow | Fires a piercing shot. |
| Skeleton Warrior | Two-handed mace | Winds up an overhead strike that can stun. |
| Skeleton Knight | Heavy plate and greatsword | Commits to a broad cleave. |
| Skeleton Mage | Staff and spellcasting pose | Casts a Corruption bolt or a curse. |
| Skeleton Priest | Ceremonial headdress and ringed staff | Heals an ally or raises a fallen skeleton. |

## Elite modifiers

Mix independent labels on Magic and Rare monsters. A modifier supplies effects to the combat rules. It does not need to fit a grammatical prefix or suffix. Choose compatible effects and avoid duplicates or wasted rolls such as adding Poison resistance to an immune target.

| Group | Examples |
| --- | --- |
| Offensive | **Brutal** increases Physical damage. **Frenzied** increases attack speed. **Precise** improves accuracy. **Deadly** increases critical chance. **Vampiric** steals life. **Mana Burn** drains mana on hit. **Crushing** penetrates armor. |
| Defensive | **Armored** increases armor. **Resilient** increases maximum HP. **Regenerating** restores HP over time. |
| Resistance | **Fire Resistant**, **Cold Resistant**, **Lightning Resistant**, **Poison Resistant**, **Corruption Resistant** and **Holy Resistant** each raise only the named resistance. |
| Added damage | **Fire Enchanted**, **Frost Enchanted**, **Lightning Enchanted**, **Venomous** and **Corrupted** add Fire, Cold, Lightning, Poison and Corruption damage respectively. |
| Special | **Volatile** explodes on death. **Reanimating** rises once. **Cursed** applies a specified harmful passive. |

**Terrifying** is the single modifier for [madness](dungeon.md#madness-and-fear). Nearby players accumulate madness faster while exposed to darkness. A working torch still prevents buildup. The modifier needs no separate attack that inflicts Fear or drains light.

## Detection and pursuit

For V1, a hostile monster can engage the player directly. No threat ranking, summons or pets are needed. Check detection radius and clear line of sight. A carried light increases visibility to enemies. Test the trade-off between a torch's reach, a lantern's duration, a candle's limited protection and moving in darkness. Use the [gameplay light state](dungeon.md#simulation-and-presentation) so graphics settings cannot change detection. Hearing and automatic alerts to nearby allies are outside V1.

1. **Idle, wander or patrol.** Follow the behavior assigned to the individual monster until it detects a target.
2. **Pursue, reposition or attack.** Move into a valid attack position. An archer can move to clear a blocked shot. Refresh the last known position while the target remains perceptible.
3. **Lose contact.** Pursue the last known position for the monster's memory duration. Reacquiring the target resumes pursuit. There is no separate pursuit distance limit. Once memory expires, return to the original area. [Permanent hostility](npcs-and-quests.md#142-provocation-and-hostility) survives loss of contact. Omit investigation and fleeing.
4. **Return wounded.** Retain remaining HP. Only actual regeneration restores health. Killed companions remain dead. After a player dies outside the dungeon, surviving attackers return to their positions and leave the grave clear. Hostility persists.

Stun can temporarily interrupt behavior. [Final death](combat.md#death-and-destruction) ends it. Save the actual pursuit state, last known position, remaining memory and home location with a surviving monster.

## Individual encounters

Each campaign floor has its own Unique. The final Boss grants the [ending and Endless access](dungeon.md#campaign-and-endless) on confirmed victory. A Boss appears at an interval still to be decided. Both have a dedicated model, personal name and authored combat values. Assign the encounter's level directly and omit automatic rank multipliers. A [boss fight](dungeon.md#boss-encounters) gates first passage and can have a guaranteed [quest outcome](dungeon.md#quest-todo) alongside random loot. Escaping by scroll retires the run. In a fresh instance the boss starts at full health in its first phase and must be defeated again on foot. An earned waypoint beyond the gate can bypass the fight.

**Open production question.** Decide how many floors lead to the final boss and how Endless draws from authored encounters as danger rises. Keep dedicated names and models for individual encounters. No fixed boss interval or rotation is assumed.

## Saving encounters

Keep the monster's identity within its map or dungeon instance and floor. Preserve its definition, level, rank, rolled modifiers and values, remaining HP, elemental buildup and decay timers, spent one-time effects, death and [loot outcome](item-generation.md#saving-generated-items) across unloading and [Save and Exit](world-plan.md#save-and-exit). A Rare monster that already rose once stays spent. Loading a defeated Boss cannot issue a second quest reward.
