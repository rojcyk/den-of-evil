# Character attributes and progression

**There is no class selection.** Players shape their character through equipment, learned abilities and [one tree for attributes and passives](progression.md#127-one-connected-passive-tree). A fighter can learn magic and a spellcaster can take up a heavy weapon if they meet its [requirements](#requirements).

The player and [NPCs](entities.md#npcs-and-relationships) use the same attribute and passive rules. NPCs have authored starting values, attacks and defenses. Only the player equips items.

## Read the Character panel

Select the hooded traveller below **Maps** or press **C**. The [Character window](platforms-and-ui.md#character-window) updates as your statistics change. It is read-only and leaves the game running.

The **gold number** beside each attribute is its current effective value. The line underneath shows the **Base** value and the totals from **Permanent** changes, **Gear** and **Temporary** effects. **For gear** shows how much counts toward [requirements](#requirements) before checking a particular item. Temporary effects never count. When checking an item, the simulation also excludes that item's own bonus.

For example, with 40 base Strength, a permanent +4 from training, a ring worth +10 and a temporary +7, you would see **61** and **For gear 54**. If the ring itself required Strength, only 44 would count toward it.

Use the mouse wheel or swipe up inside the panel. **Vitals & Armor** shows maximum HP, maximum mana and armor. **Resistances** lists Fire, Cold, Lightning, Poison and Corruption. A negative percentage means you take extra damage of that type.

Scroll farther for **Combat**, **Exploration** and **Loot**. Walking Speed at 100% means your normal pace. Sight Distance counts tiles. Light Radius and Light Duration show bonuses to a carried light. Magic Find and Gold Find show bonuses for future loot generation. See [which values affect play today](#which-values-affect-play).

Only active bonuses appear in the totals. Item levels and Item Quantity stay hidden. The panel has no controls for spending points or equipping gear. Open the backpack and [equip a piece from Bag](items-and-loot.md#equipment-slots) to see its effect in Character. Carrying a sword gives no bonus.

## Primary attributes

| Attribute | What it influences |
| --- | --- |
| Strength (STR) | Requirements for heavy weapons, armor and physical abilities only. No inherent stat bonus for now. |
| Dexterity (DEX) | Precision, evasion, critical strikes and requirements for weapons such as bows and daggers. |
| Vitality (VIT) | Maximum health, health regeneration and resilience to physical effects such as stun. |
| Intelligence (INT) | Maximum mana, **mana regeneration** and requirements for magical equipment and spells. |
| Willpower (WIL) | Mental resilience. Higher Willpower slows the buildup of [madness](#willpower-and-madness) in darkness. |

**Current design direction.** Attributes qualify the player to use equipment and abilities and supply the secondary benefits above. There is no automatic damage increase per attribute point or per-weapon attribute coefficient. A sword has the same base damage at 40 and 80 Strength. Dexterity can still affect how often attacks land or critically strike. Stronger [base items and rolled properties](item-generation.md#area-source-and-item-levels), ability ranks and passives provide paths to higher damage.

Charisma, Luck and Perception are excluded from the primary attributes. **Exploration has no Perception check.** In the [fireplace example](interactions.md#examine-and-discoveries), anyone who examines the extinguished fireplace can find the lever. Luck may come up again when designing loot tables.

## Secondary statistics

Secondary statistics describe what a character can do. Base values, attributes, equipment and [passives](combat.md#passives-and-effects) can contribute. The groups below describe the intended statistics. See [evasion and blocking](combat.md#evasion-and-blocking) for hit rolls.

| Group | Statistics |
| --- | --- |
| Resources | Maximum health and mana, health and mana regeneration |
| Offense | Physical and spell damage, attack and cast speed, accuracy, critical strike chance and multiplier |
| Penetration and recovery | Armor and resistance penetration, life steal and mana steal |
| Defense | [Armor](combat.md#armor-and-resistances), Fire, Cold, Lightning, Poison and Corruption resistances, evasion, block chance and block amount |
| Movement and abilities | Walking speed, sight distance, light radius and duration, cooldown reduction, area of effect, effect duration and crowd control resistance |
| Loot | **Magic Find** improves the odds of more properties or a Unique, **Gold Find** increases gold amounts and hidden [Item Quantity](item-generation.md#magic-find-and-quantity) affects the number of draws |

Magic Find applies to loot. It has no bearing on whether **Examine** reveals an action or a hidden item.

## Requirements

Equipment and abilities can require minimum attributes. Start with the base item's requirements and apply any properties that explicitly modify those requirements. Check the resulting thresholds against permanent attributes and qualifying bonuses from other **active** equipped items. Temporary effects never satisfy a requirement. An item's own attribute grants cannot qualify it. A group of items that can only qualify each other stays inactive.

For example, the [iron breastplate](../game/items/iron_breastplate.tres) requires 50 Strength. A `lighter` roll of 10 lowers that requirement to 40. A +10 Strength grant on the piece itself would leave the requirement at 50. An unidentified copy returns only a request to identify it.

**Example from the [equipment tests](../tests/equipment_test.gd).** Start with 40 Strength and 10 Dexterity. Equip a +10 Strength ring, then the unadjusted breastplate with +5 Dexterity. At 15 Dexterity, equip an [iron longsword](../game/items/iron_two_handed_sword.tres) with a +10 Strength roll.

Remove the ring. The breastplate and sword now depend on each other, so **both go inactive**. The breastplate keeps its slot and loses its 12 armor and Dexterity bonus. The sword still reserves both hands and loses its Strength bonus and attack values. The [simulation](architecture.md#equipment-commands) reports 40 of 50 Strength for the armor and 10 of 15 Dexterity for the sword. A temporary +10 Strength changes the effective number only. Re-equip the ring and both pieces contribute once again.

Every change and restore starts the check from independently qualifying sources. Slot order and prior activation have no effect. Newly equipped pieces must qualify in the final set. Retained pieces can stay inactive indefinitely, with all bonuses and ability grants suspended. Under the planned rules, [learned abilities](progression.md#125-learning-abilities) can also become unavailable without losing their ranks or assignments.

### Equipment swaps

Treat a direct replacement as one action. Keep the current HP and mana amounts, reducing them only if they exceed the final limits. Calculate those limits after checking the whole loadout. A rejected swap leaves all state untouched.

Start at **115 / 120 HP and 65 / 70 mana** with a ring adding 20 to both limits. Each row starts from that same state. Saving and restarting preserves the result.

| Action | HP | Mana |
| --- | --- | --- |
| Replace with another +20 ring, or refuse a swap | 115 / 120 | 65 / 70 |
| Replace with +30 | 115 / 130 | 65 / 80 |
| Replace with +10 | 110 / 110 | 60 / 60 |
| Remove the ring | 100 / 100 | 50 / 50 |
| Remove it, then equip +20 in a separate action | 100 / 120 | 50 / 70 |

## Statistics in the current build

The [traveller](../game/characters/traveller.tres) starts with 10 in each attribute and no modifiers. A [save from before version 17](architecture.md#upgrading-older-saves) gets the same defaults. The simulation calculates two values for each attribute.

- **Effective** adds permanent changes, equipment and temporary effects to the base.
- **Qualifying** adds permanent changes and equipment to the base. When testing an item, exclude its own contribution by instance ID. A temporary bonus or penalty has no effect on eligibility.

The [ten slots](items-and-loot.md#equipment-slots) hold identified individual items. Each active copy contributes its base armor and resolved inherent and magical properties once. Two copies of a Unique retain independent rolls. For each elemental resistance, the [30-point limit](item-generation.md#property-tiers) applies across all properties on one copy before combining sources.

### Provisional starting values

The [character definition](../game/characters/character_definition.gd) owns these starting values and coefficients. Add direct modifiers before applying the limits.

| Statistic | Current calculation |
| --- | --- |
| Maximum health | 50 + 5 × effective Vitality, at least 1. The traveller starts at 100. |
| Maximum mana | 20 + 3 × effective Intelligence, at least 1. The traveller starts at 50. |
| Armor | Starts at zero and cannot fall below zero. |
| Fire, Cold, Lightning, Poison and Corruption resistance | Add signed percentage points, then cap at 75%. Negative totals remain negative. [Explicit damage immunity](combat.md#immunities) starts at 90% and counts only reductions. |
| Accuracy and evasion | Each starts at 0%. Gain one percentage point in each per five full points of effective Dexterity above 10. |
| Critical chance | Starts at 5%. Gain one percentage point per ten full points of effective Dexterity above 10. |
| Walking speed | Starts at 100% of the actor’s normal rate, with a minimum of 1%. The traveller’s [walker](../game/world/grid_walk.gd) supplies the normal rate of four tiles per second. |
| Sight distance | Starts at eight tiles. Add whole tiles, with a minimum of zero. |
| Light radius, light duration, Magic Find, Gold Find and internal Item Quantity | Each starts at 0% bonus, with a minimum of zero. |

### Which values affect play

Only the player can deal [Holy damage](combat.md#damage-types). NPCs and destructible objects can resist it. The player has no Holy resistance or immunity. When you [load an older save](architecture.md#upgrading-older-saves), you keep every other bonus from a source that granted Holy resistance.

[Supplied hits](architecture.md#resolving-a-supplied-hit) and practice swings use the character’s combat values once. At 20 Dexterity, the traveller has 2% accuracy, 2% evasion and 6% critical chance. An attack or target may supply extra points for that hit. The panel shows your own totals. Strength affects requirements only.

Walking speed changes how soon you reach a tile. In the [timed walk](../tests/identified_gear_test.gd), four tiles take 60 simulation ticks at 100% and 43 at 140%. The sight check respects walls, closed doors and blocked corners. Even zero sight leaves **Examine** available under its usual approach rules. Sight does not change carried light. The visibility display, carried light effects and [loot rolls](item-generation.md#magic-find-and-quantity) are still planned.

The [HP and Mana meters](platforms-and-ui.md#health-and-mana-meters) start full at **100 HP and 50 mana** for a new traveller. A source change recalculates both limits immediately. Losing a bonus can bring the current amount down to a lower limit. Raising that limit again leaves the current amount unchanged. For example, removing a +20 HP bonus at 115 / 120 leaves 100 / 100. Restoring the bonus gives 100 / 120.

The [simulation](architecture.md#health-and-mana) can apply injury, healing and mana costs. [Repeating melee](combat.md#practice-in-ashwick) uses its own practice attack values while preserving [worn gear](ashwick.md#graveyard-sword-practice). [Equipped attacks](../plan/029-combat/step-9.md), potion use, effect timers, regeneration and leveling come later. A temporary source currently stays in the [player session](architecture.md#character-statistics) across travel and restart until explicitly removed.

## Allocation and redistribution

Each new character gets [two free +5 attribute choices](progression.md#1212-character-creation-and-saves). Each [level gained](progression.md#122-level-rewards) grants one skill point to spend on a passive or a +5 attribute node in the same tree. Players can keep unspent points and allocate them in the dungeon.

At a shrine, players can refund individual allocations or reset the allocation. Charge gold per refunded point at a rate influenced by character level. Only attribute and passive tree allocations are refundable. Keep learned ranks, discovered passives and automatic level gains. Preview the fee, affected equipment and unavailable abilities before confirmation. Invalidated equipment stays in its slots, inactive. Spending unspent points is free.

Keep character progress in the [player session](architecture.md#player-session-and-map-replacement) across map changes. [Save and Exit](world-plan.md#save-and-exit) must preserve progress, unspent points and allocations. After a paid redistribution, restore the new allocation and the deduction together. Rebuilding the character must never charge the fee again or apply a bonus twice.

## Willpower and madness

Willpower gives the player more time to explore between light sources. Fear temporarily accelerates madness gain. A player with low Willpower can compensate through preparation, better light, supplies, passives and expensive protective equipment. Test that this remains viable at depth. See [the dungeon](dungeon.md#madness-and-fear) for the consequences and how light protects the player.

## Mana and movement

**Mana is available to every character.** Physical and magical abilities can both use it. Each [ability](combat.md#what-a-skill-supplies) defines its own cost and cooldown. There are no rage or stamina pools. Players can keep running without exhausting a resource.

## Design TODO

- [ ] Test early equipment requirements against the number of accessible attribute nodes.
- [ ] Tune shrine costs against character level and available gold.
