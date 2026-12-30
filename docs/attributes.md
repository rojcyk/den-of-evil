# Character attributes and progression

**There is no class selection.** Players shape their character through attribute points, equipment, abilities and passives. A fighter can learn magic and a spellcaster can take up a heavy weapon if they meet its [requirements](#requirements).

The player and [NPCs](entities.md#npcs-and-relationships) use the same attribute and passive rules. NPCs have authored starting values, attacks and defenses. Only the player equips items.

## Primary attributes

| Attribute | What it influences |
| --- | --- |
| Strength (STR) | Physical power and requirements for heavy weapons and armor. |
| Dexterity (DEX) | Precision, evasion, critical strikes and requirements for weapons such as bows and daggers. |
| Vitality (VIT) | Maximum health, health regeneration and resilience to physical incapacitation. |
| Intelligence (INT) | Magical power, maximum mana, **mana regeneration** and requirements for magical equipment. |
| Willpower (WIL) | Mental resilience. Higher Willpower slows the buildup of [madness](#willpower-and-madness) in darkness. |

Whether attributes increase weapon damage or change the power of an ability is a [separate decision](#design-todo).

Charisma, Luck and Perception are excluded from the primary attributes. **Exploration has no Perception check.** In the [fireplace example](interactions.md#examine-and-discoveries), anyone who examines the extinguished fireplace can find the lever. Luck may come up again when designing loot tables.

## Secondary statistics

Secondary statistics describe what a character can do. Base values, attributes, equipment and [passives](combat.md#passives-and-effects) can contribute. The groups below set out the intended range of statistics. Exact formulas and the use of hit rolls remain open.

| Group | Statistics |
| --- | --- |
| Resources | Maximum health and mana, health and mana regeneration |
| Offense | Physical and spell damage, attack and cast speed, accuracy, critical strike chance and multiplier |
| Penetration and recovery | Armor and resistance penetration, life steal and mana steal |
| Defense | [Armor and the six resistances](combat.md#armor-and-resistances), evasion, block chance and block amount |
| Movement and abilities | Movement speed, cooldown reduction, area of effect, effect duration, healing effectiveness and crowd control resistance |
| Loot | **Magic Find** for the chance of magical loot, **Gold Find** for the amount of gold and hidden [Item Quantity](item-generation.md#drop-tables) for the number of drops |

Magic Find applies to loot. It has no bearing on whether **Examine** reveals an action or a hidden item.

## Requirements

Equipment and abilities can require minimum attributes. Count permanent attributes and qualifying bonuses from other equipped items. Temporary effects never satisfy a requirement. An item cannot supply its own requirement.

For example, a breastplate requires 50 Strength. A character with 40 Strength can meet the requirement by wearing a ring that grants 10 Strength. A temporary bonus of 10 Strength from a potion would leave the character ineligible.

## Allocation and redistribution

Players can redistribute attribute and passive points **at a shrine for a fee**. The price and the number of points earned per level are undecided.

The working proposal is hybrid progression. Some base statistics could grow automatically, such as a gain in maximum HP on each level. The player would still decide where every attribute point goes. The leveling system remains open.

Keep character progress in the [player session](architecture.md#player-session-and-map-replacement) across map changes. [Save and Exit](world-plan.md#save-and-exit) must preserve progress, unspent points and allocations. After a paid redistribution, restore the new allocation and the deduction together. Rebuilding the character must never charge the fee again or apply a bonus twice.

## Willpower and madness

Willpower gives the player more time to explore between light sources. Fear temporarily accelerates madness gain. See [the dungeon](dungeon.md#madness-and-fear) for the consequences and how light protects the player.

## Mana and movement

**Mana is available to every character.** Physical and magical abilities can both use it. Each [ability](combat.md#what-a-skill-supplies) defines its own cost and cooldown. There are no rage or stamina pools. Players can keep running without exhausting a resource.

## Design TODO

- [ ] Decide **whether weapons and abilities scale with attributes at all**. Consider weapons and abilities separately before choosing any formulas.
- [ ] Decide how levels are earned, which values grow automatically and how attribute and passive points are awarded.
- [ ] Decide how to handle equipped items when removing a bonus or redistributing points drops the character below a requirement.
