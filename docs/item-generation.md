# Item generation

**Section 13 · V1 design.** Area level determines which base items can appear. A hidden item level influences their properties. See [supplies and the economy](economy.md) for manuscripts, carrying capacity, consumables, gold and trade (13.11–13.15). [Inventory and ground placement](items-and-loot.md) handle the resulting items. The current playable chests and [sword preview](items-and-loot.md#try-the-two-swords) use fixed examples.

## Area, source and item levels

**13.1 · Base selection.** Use three values for different decisions.

1. **Area level** selects base items within their inclusive minimum and maximum drop levels. Use the local area's level, including a [dangerous side room](dungeon.md#what-changes-with-depth). The player does not change it.
2. **Source level** belongs to the monster, chest or other source and is informed by that area. The source's table determines the categories and weights. [Rank](monsters.md#variants-levels-and-ranks) is separate.
3. **Item level** comes from the source level and stays internal. Use it for property counts, available properties and the probability of stronger value ranges. Never multiply base damage, armor, attack speed or requirements by item level. Never display it to players.

In [Endless](dungeon.md#campaign-and-endless), difficulty can outgrow equipment strength. Keep eligible bases and property pools available for promised drops even above the highest designed loot band. A final capped loot band is one option to test. Do not silently drop guaranteed rewards or multiply base damage by depth.

The following sword definitions illustrate how the ranges overlap.

| Base item | Eligible area levels | Fixed Physical damage | Base Strength required |
| --- | --- | ---: | ---: |
| Wooden Sword | 1–8 | 3–6 | 10 |
| Short Sword | 5–22 | 8–14 | 15 |
| Iron Sword | 15–35 | 12–20 | 25 |
| Steel Sword | 20–50 | 16–24 | 35 |

At area level 20 the last three swords are eligible. A level 22 monster and a level 20 chest here can both yield an Iron Sword with 12–20 base damage. Their property tables can favor different rolls. Validate overlap and coverage at both ends of each range and at the deepest supported area. The values above are a partial example.

The base specifies [attribute requirements](attributes.md#requirements). A property can explicitly modify a requirement. For example, a roll lowering the required Strength by 5 lets the wielder use the Iron Sword at 20 Strength. A grant of +5 Strength from the sword itself cannot qualify it. No player level gate follows from item level.

## Inherent weapon properties

**13.2 · Inherent properties.** The variant determines the property every copy has. Roll its magnitude within the allowed range. Two iron mace variants can share the same weapon category and have different inherent properties.

| Example base variant | Guaranteed property | Example range |
| --- | --- | --- |
| Flanged Iron Mace | Increased single-target damage | 10–15% |
| Broad Iron Mace | Increased area damage | 8–12% |

The [variant tests](../tests/item_instances_test.gd) give `flanged_iron_mace` and `broad_iron_mace` the same 12–20 damage range but different inherent properties. These maces are test fixtures. The playable preview uses swords. An area damage bonus increases damage dealt by eligible area attacks. It does not increase their radius. Keep the variant ID and its resolved value on each copy. An 11% Broad Iron Mace remains an 11% Broad Iron Mace after identification, transfer or reload. Roll additional magical properties separately. The inherent property alone does not make the item magical.

Match the bonus to the attack's defined shape, independent of how many targets happen to be present. A sweep that hits one skeleton is still an area attack. Define eligibility by component for attacks with both a direct strike and a separate blast. A single component receives at most one of these two bonuses.

## Property pools

**13.3 · Eligible properties.** Each base definition has a weighted pool of properties. Every equipment slot can roll maximum HP and maximum mana. Add options for exploration alongside combat. Use the following as a starting catalog.

| Equipment | Other examples |
| --- | --- |
| Weapons | Damage, penetration, speed, critical strikes, steal, damage against a creature family |
| Shields | Block chance, block amount, armor, resistances |
| Wands and staves | Spell damage, cast speed, mana regeneration, skill ranks |
| Books, talismans and focuses | Ability ranks, elemental damage, area or duration |
| Helmets | Sight distance, light radius, attributes, crowd control resistance |
| Body armor | Armor, resistances, regeneration, reduced madness accumulation |
| Gloves | Attack or cast speed, accuracy, critical damage |
| Boots | Walking speed, evasion, resistances |
| Rings | Attributes, resistances, resources, Magic Find, Gold Find |
| Amulets | Ability bonuses, light duration, attributes, utility |

Allow individual attributes and a rarer, smaller bonus to all five. Ability rolls can improve a skill, an ability group, area, duration, cooldown or mana cost. Distinguish how far a player can see from the radius of a light source. Sight distance never gates Examine or bypasses a wall.

Roll beneficial effects only. No stat penalties or conditional equipment bonuses except targeting a particular creature family. Trade-offs in the [passive tree](progression.md#127-one-connected-passive-tree) remain separate. Include no player Holy resistance. Allow each magical property once per item, regardless of tier. A guaranteed inherent property may contribute to the same stat. No other mutually exclusive pairs are defined yet.

### Fixed property targets

The current simulation accepts [fixed identified copies](architecture.md#fixed-gear). Each [property](architecture.md#individual-items) selects one kind of target. Its positive integer roll belongs to the individual copy. `CharacterStats` combines only active sources. See [starting values and limits](attributes.md#provisional-starting-values).

| Target | Unit | Consumer |
| --- | --- | --- |
| Any of the five attributes | Points per listed attribute | Requirements and derived statistics. A single roll listing all five counts as one property. |
| `reduces_requirement` | Points off one minimum, down to zero | This copy’s eligibility check only. |
| `max_health`, `max_mana` | HP or mana points | Resource limits and meters. |
| `armor`, five [player resistances](attributes.md#read-the-character-panel) | Flat Physical reduction or resistance percentage points | Hit defenses. Each item contributes at most 30 points per element. |
| `accuracy`, `evasion`, `critical_chance` | Percentage points | [Supplied hits](architecture.md#resolving-a-supplied-hit) and practice attacks. |
| `walking_speed`, `sight_distance` | Percentage points of normal speed or tiles | Fixed-step walking and the same-floor visibility check. Rendering sight is pending. |
| `light_radius`, `light_duration` | Percentage bonuses to the light’s own radius or burn time | Panel totals. Carried light simulation is pending. |
| `magic_find`, `gold_find`, `item_quantity` | Percentage bonuses to Unique odds and higher property counts, gold amounts or ordinary draws | [Loot generation](#magic-find-and-quantity) is pending. Only the first two appear in the panel and inspection. |
| `ability` | Ranks for one named ability | `stats.ability_ranks(id)`. Skill use is pending. |
| `damage_percent`, `single_target_damage_percent`, `area_damage_percent`, `family` | Percentage increase to eligible damage | `stats.attack_bonus(area, family)`. [Equipped attacks](../plan/029-combat/step-9.md) are pending. |

The attack query adds common damage, one shape and any matching family bonus. For example, +8% area damage and +20% against Undead give +28% to an area component against one skeleton. Practice swings keep their own weapon values. A dormant copy grants neither ranks nor damage bonuses.

## Property tiers

**13.4 · Value ranges.** Each property has multiple ranges. Higher internal item levels unlock stronger ranges, increase their relative weights and progressively retire obsolete ranges. Once a property is selected, pick its eligible tier by weight, then roll within that range. Weights below are examples for one resistance.

| Hidden item levels | +3–7% | +8–12% | +13–18% | +19–24% | +25–30% |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1–9 | 100 | — | — | — | — |
| 10–19 | 60 | 40 | — | — | — |
| 20–34 | 15 | 50 | 35 | — | — |
| 35–49 | — | 20 | 50 | 30 | — |
| 50–74 | — | — | 25 | 55 | 20 |
| 75+ | — | — | — | 35 | 65 |

**One item can provide at most 30 percentage points per element**, including inherent, rolled and Unique properties together. A ring may grant +30% Fire and +15% Cold. If it already gives +12% Fire, at most another 18 points of Fire can roll. Choose a valid range or remove that candidate. Retain the separate [character resistance limit](combat.md#armor-and-resistances) after combining equipment and other sources.

## Properties and rarity

**13.5 · Count first.** For ordinary equipment, roll a property count from zero to six. Select that many distinct properties from the eligible pool, rechecking ranges and remaining capacity after each selection. Classify the result by actual magical property count. There is no separate rarity bonus or rarity roll. A property that affects several stats counts once. Inherent properties do not count.

| Magical properties | Label | Color |
| --- | --- | --- |
| 0 | Normal | White |
| 1–2 | Magic | Blue |
| 3–6 | Rare | Yellow |
| Individually authored | Unique | Antique gold, for example `#C7B377` |

Normal equipment is common in the first few levels. After that introductory band, ordinary generated equipment always has at least one magical property. Tune the transition by hidden item level. A test could use 20%, 50%, 75% and then 100% chance to receive at least one property at levels 1, 2, 3 and 4+. Higher item levels can also shift weight toward additional properties. Validate that every eligible base supports the minimum and that the tables used for six-property drops have enough compatible choices.

### Example for testing drop frequency

These are **exact counts**. A six-property drop counts only in the six-property row. The targets are long-run averages with no bad-luck protection. Measure ordinary non-Unique equipment drops, whether or not the player picks them up. Track early levels, guaranteed special rewards and characters with Magic Find separately.

At two ordinary equipment drops a minute, a two-hour sample contains 240 rolls. A direct count table can meet all four targets after the introductory levels. The split between one and two is a starting proposal that keeps a one-in-three chance of reaching at least two properties.

| Exact properties | Weight out of 240 | Chance | Target mean interval |
| ---: | ---: | ---: | --- |
| 1 | 160 | 66.667% | — |
| 2 | 65 | 27.083% | — |
| 3 | 8 | 3.333% | 15 minutes |
| 4 | 4 | 1.667% | 30 minutes |
| 5 | 2 | 0.833% | 60 minutes |
| 6 | 1 | 0.417% | 120 minutes |

At this reference rate, 15 of 240 ordinary pieces are Rare on average, or one Rare every eight minutes. The chance of **no** six-property item in 240 independent rolls is about 36.7%. A two-hour maximum wait would require a separate guarantee. Do not schedule drops, track dry streaks or adjust rolls to an individual player's speed in V1.

With these weights held fixed, the number of eligible drops changes the waiting time.

| Ordinary pieces per minute | Mean wait for exactly six properties | Chance of at least one in two hours |
| ---: | ---: | ---: |
| 1 | 240 minutes | 39.4% |
| 2 | 120 minutes | 63.3% |
| 4 | 60 minutes | 86.5% |

For tuning, divide the desired drops per hour for a count by the measured ordinary equipment drops per hour. Recheck the whole distribution when equipment becomes more or less common. Track useful upgrades alongside property count. Three strong, complementary rolls can outperform six unrelated rolls.

## Drop tables

**13.6 · Sources.** Resolve guaranteed quest outcomes separately from random draws. A source specifies its weighted choices and any guaranteed equipment. Each draw can yield nothing, coins, a supply, a manuscript or an equipment category. Use the local area's eligible bases and the source's weights within each category. A monster's visible weapon, gear or family never selects its loot automatically. NPCs have no equipment inventory. A [dead merchant’s stock](npcs-and-quests.md#143-permanent-death) is a transfer of real finite copies plus a fixed supply bundle. Keep that transfer separate from random reward draws and loot bonuses.

- Normal, Magic and Rare enemies can use increasing draw counts. A kill can yield nothing.
- Guarantee at least one piece of equipment from a Unique monster and several from a Boss. Limit a Boss to an authored maximum of **five to seven drops**, including guaranteed equipment. Do not guarantee Rare or Unique equipment. Account for guaranteed quest rewards separately when designing the encounter.
- Reduce potion drops so preparation in Ashwick matters. Rings and amulets should be less common than ordinary weapons and armor. Tune the actual weights by source.
- **Test example.** For a basic Skeleton's single draw, try 65% empty, 20% coins, 10% equipment, 1% potion, 3% other supplies and 1% manuscript. Within equipment, try 3% rings and 1% amulets. These weights are provisional.

## Unique items

**13.7 · Individually authored equipment.** A Unique has a personal name, fixed base stats, eligible sources and a designed set of properties. Use its hidden item level to select authored property options and spans. Roll each magnitude within its allowed range, including the special properties. Preserve its identity and defining effects. Players can find better rolls of the same Unique without a base damage multiplier.

- A **global** Unique can appear from any eligible equipment source, including an ordinary barrel.
- A **restricted** Unique has specified sources or environments.
- A **boss-specific** Unique comes from its designated encounter.

Resolve an eligible Unique before generating ordinary properties. Use the authored definition instead of the ordinary property count table. A Unique monster and a Unique item are independent. There is no Legendary tier. [Unique monsters](monsters.md#variants-levels-and-ranks) use orange.

Allow duplicate Uniques, including wearing two copies of the same Unique ring at once. Each copy owns its rolls and contributions. Observe [effect chain limits](combat.md#preventing-infinite-effect-chains) by source instance. Tune Unique odds in playtests.

## Magic Find and quantity

**13.8 · Loot bonuses.** The current build tracks the three bonuses. Fixed chests and sword samples keep their authored contents. When [loot generation](../plan/031-loot/index.md) arrives, evaluate bonuses at final death for a monster or first resolution for a container. Once resolved, later changes to the player's gear do not affect that source.

| Statistic | Effect |
| --- | --- |
| Magic Find | Improve the chance of eligible Unique drops, including boss-specific ones, and higher property counts on ordinary gear. Remain useful after the first property is guaranteed. |
| Gold Find | Increase the size of a successful gold drop. Merchant prices and fixed quest payouts stay unchanged. |
| Item Quantity | Hidden. Increase ordinary draws subject to the source's limits. A fractional draw gives a chance of one extra draw. Do not duplicate guaranteed rewards. |

Magic Find cannot unlock a prohibited source, increase base stats or item level, reveal a hidden object or improve a guaranteed quest reward. Tune its count weights and Unique odds separately. For example, move weight from one-property items to higher counts after the introductory levels. Scope loot bonuses to loot generation, separate from merchant stock and buyback.

## Containers and discoveries

**13.9 · First access.** Barrels and crates are often empty, but can contain weapons, armor or an eligible Unique. Give every ordinary loot-bearing container a path to eligible Unique equipment. Favor manuscripts in bookshelves, weapons on racks, armor on stands and jewelry or relics in sarcophagi. Use mixed tables for chests. Give a deliberately hidden, dangerous or locked reward area at least one worthwhile find or discovery, such as a manuscript, equipment, gold or a shortcut.

Generate contents on the first successful opening, destruction or other interaction exposing them. If destroyed unopened, resolve the same contents an opening would have yielded, then apply losses. If already opened, use the actual remaining inventory. [Chest destruction](interactions.md#breaking-doors-and-chests) rolls once per item or whole stack, including deposits and quest items. Removed belongings are safe. Save surviving copies without rerolling. A guaranteed quest award can still be lost after it enters the world.

## Names and identification

**13.10 · Identification.** Use the base name for Normal, Magic and Rare items. Only Uniques and future Set items have individual names. An ordinary **Longsword** keeps that name whether it has one property or six. **Item level is always internal**, including after identification, in comparisons, on the ground and at merchants.

Newly generated Magic, Rare and Unique equipment starts unidentified. Show the base name, category, rarity color, short description and **Unidentified**. Keep exact stats, inherent rolls, magical properties, granted abilities, passives and Unique identity hidden. [Examine](interactions.md#examine-and-discoveries) stays brief. The player can [sell](economy.md#1314-merchants) an unidentified copy but cannot equip it.

Consume one identification scroll per item of any magical rarity, including inside the dungeon. Reveal the existing rolls and any Unique name. Display inherent and magical properties separately. No village identification service. An unpaid [gambling offer](npcs-and-quests.md#146-buyback-and-gambling) looks like a basic item. Conceal even its rarity until payment. The purchase reveals the exact item without a scroll. [Manuscript identification](economy.md#1311-manuscripts) remains open.

**Current preview.** [Try the two fixed swords](items-and-loot.md#try-the-two-swords). The identified Magic sword shows **Inherent · +5% Damage** and **Magical · +2 Strength** on separate blue lines. The unidentified Unique shows its base name, Weapon category, description and **Unidentified** in antique gold. An unidentified Magic copy has the same text in blue. Neither inspection nor [Examine](interactions.md#examine-and-discoveries) reveals an item level.

**Playable equipment.** The [smithy gear](items-and-loot.md#smithy-gear) includes identified and unidentified examples. Move an identified piece from **Bag** to a compatible [Inventory slot](items-and-loot.md#equipment-slots) to equip it. An unidentified copy stays in Bag if you try to equip it.

**Planned work.** [24.2](../plan/024-consumables/step-2.md) adds identification scrolls. [31.1](../plan/031-loot/step-1.md) generates equipment using the same copy format as these fixed samples.

## Saving generated items

**13.16 · Persistence.** The [fixed samples](../game/items/sword_samples.gd) share the `iron_sword` base. These are the saved values, including the hidden level and tier IDs.

| Instance ID | Level | Inherent roll | Magical rolls | Identification |
| --- | ---: | --- | --- | --- |
| `sample_iron_sword_1` | 3 | `edge` (`base`) +5% Damage | `strength` (`minor`) +2 | Identified Magic |
| `sample_iron_sword_2` | 7 | `edge` (`base`) +7% Damage | `strength` (`greater`) +4, `dexterity` (`minor`) +1 | Unidentified Unique `oathkeeper` |

The [checkpoint](architecture.md#player-and-world-snapshots) keeps each copy with its current owner, including a chest or ground slot outside the loaded area. [Validation](architecture.md#individual-items) checks the tier and magnitude of each roll before accepting the copy. A single **+2 All attributes** roll counts once. An inherent **+12% Fire Res.** and magical bonuses of **+18% Fire Res.** and **+15% Cold Res.** count as two magical properties. Raising the magical Fire bonus to 19 would exceed the per-item limit, even on a Unique.

Preserve each resolved result, even an empty draw, under the source, map, run and floor. Keep the exact base variant, hidden item level, rolled properties and values, identification state, unique identity, losses and surviving owners. Carry the [individual item record](architecture.md#individual-items) through equipment, storage, sale and buyback. Resolve a fresh run's ordinary loot independently. Preserve permanent discoveries and completed quest rewards.

On [Save and Exit](world-plan.md#save-and-exit), restore the result and its current owner together. A failed bag placement keeps the original result available. Reloading must never roll another item, refill an emptied chest, duplicate a transferred item or change an identified roll. Consume the scroll and reveal the item as one action.

## Deferred work

**13.17 · Later work.** Keep bad-luck protection, player-improved quality, sockets, Set items, crafting, reforging, salvaging, enchantment, durability and account-wide storage out of V1. [Gambling](economy.md#1314-merchants) is part of the merchant design.

- [ ] Design a loot filter later. Consider rarity, category and always showing keys or quest items. Keep internal item levels hidden.
- [ ] Expand each base item's property pool, sight and movement bonuses, requirements, tier ranges, weights and Unique odds. Test low and high area levels and characters with Magic Find.
- [ ] Measure equipment drops per hour, exact property counts, empty results, useful upgrades, supply costs and [recovery after losing everything](economy.md#recovery-todo).

## Design references

Diablo II uses descriptive affixes for Magic items and separately generated names for Rares. Den of Evil keeps the base name for both. See [Blizzard's Magic and Rare items guide](https://classic.battle.net/diablo2exp/items/magic.shtml). Weighted source tables, empty results and separate property selection draw on [this breakdown of Diablo II item generation](https://asukawang.com/blog/under-the-hood-diablo-ii-item-generation/). The example tables and pacing targets are specific to Den of Evil.

The suggested antique gold sits between [Diablo II's gold](https://classic.battle.net/diablo2exp/items/) and [Diablo IV's tan](https://mythicdrop.com/guide/diablo-4-item-rarity) for Unique items. The swatch is a starting point for our UI.
