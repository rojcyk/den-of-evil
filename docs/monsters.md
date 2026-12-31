# Monsters

Monsters follow the same [NPC rules](entities.md#npcs-and-relationships) as villagers. The model shows what the player faces. Define the attributes, one armor value, attacks, damage and abilities separately to match that appearance. Changing a model cannot change combat or [what drops](item-generation.md).

## Families

Use family for target selection and damage rules. An attack can deal extra damage to Undead, or an effect can reduce damage received from Demons. A family can suggest starting defenses. Leave movement, skills, behavior and elite modifiers to the individual monster.

### Proposed starting defenses

These are examples at one early area level, open for tuning. Use a family as a starting point when authoring a monster. A variant can replace any suggested value. Store one resulting defense profile on the definition so the family bonus cannot be applied twice.

| Family | Suggested defenses and weaknesses |
| --- | --- |
| Human | Zero armor and resistances by default. |
| Beast | −15% Fire resistance. |
| Undead | Immune to Poison damage, Poisoned and Bleeding. −25% Holy resistance. |
| Demon | +25% Fire resistance and −25% Holy resistance. |
| Construct | 12 armor. |
| Spirit | 8 armor to represent a weapon passing through it. −25% Holy resistance. |

Unlisted values start at zero. A 20 Physical hit deals 20 to a Human, 12 to a Spirit and 8 to a Construct. The same 8 armor stops an 8 Physical hit entirely but leaves 72 from an 80 Physical hit. This uses the existing [flat armor rule](combat.md#armor-and-resistances) without a seventh resistance. True damage bypasses both defenses.

[Damage and condition immunity](combat.md#immunities) are separate. A skeleton cannot bleed in the first place. Bleeding immunity also protects an Undead creature whose body could otherwise bleed. A variant that should take Poison damage can omit that immunity. Elite resistance bonuses still add to the variant's signed values before the 75% cap.

## Variants, levels and ranks

- **Variant** describes the recognizable opponent and its normal attacks. A Skeleton Archer and a Skeleton Priest are both Undead.
- **Level** places it in progression and supplies the level for its drops. The [area](item-generation.md#area-source-and-item-levels) influences this independently of rank.
- **Rank** indicates whether this is an ordinary opponent, a combination of modifiers or an individually designed encounter.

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
| Defensive | **Armored** increases armor. **Resilient** increases maximum HP. **Regenerating** restores HP over time. **Thorned** returns part of the damage from melee hits. |
| Resistance | **Fire Resistant**, **Cold Resistant**, **Lightning Resistant**, **Poison Resistant**, **Corruption Resistant** and **Holy Resistant** each raise only the named resistance. |
| Added damage | **Fire Enchanted**, **Frost Enchanted**, **Lightning Enchanted**, **Venomous**, **Corrupted** and **Consecrated** add Fire, Cold, Lightning, Poison, Corruption and Holy damage respectively. An effect such as Shock can accompany the damage if specified. |
| Special | **Volatile** explodes on death. **Reanimating** rises once. **Summoning** calls allies. **Cursed** inflicts a curse. **Splitting** divides on death. **Enraged** grows stronger when wounded. **Soul Bound** shares damage with linked allies. |

**Terrifying** is the single modifier for [madness](dungeon.md#madness-and-fear). Nearby players accumulate madness faster while exposed to darkness. A working torch still prevents buildup. The modifier needs no separate attack that inflicts Fear or drains light.

## Individual encounters

Each dungeon floor has its own Unique. A Boss appears at an interval still to be decided. Both have a dedicated model, personal name and authored combat values. Assign the encounter's level directly and omit automatic rank multipliers. A [boss fight](dungeon.md#boss-encounters) gates first passage and can have a guaranteed [quest outcome](dungeon.md#quest-todo) alongside random loot. A successful portal escape ends the attempt and restores the undefeated boss to full health.

**Open production question.** A near-endless dungeon and a dedicated new character on every floor require a plan for what happens beyond the last authored encounter. Decide how much content a first release covers and whether encounters can return on later descents.

## Saving encounters

Keep the monster's identity within its map or dungeon instance and floor. Preserve its definition, level, rank, rolled modifiers and values, remaining HP, spent one-time effects, death and [loot outcome](item-generation.md#saving-generated-items) across unloading and [Save and Exit](world-plan.md#save-and-exit). A Rare monster that already rose once stays spent. Loading a defeated Boss cannot issue a second quest reward.
