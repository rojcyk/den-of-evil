# Item generation

The design below covers how an item comes into existence. [Inventory, loot bags and ground placement](items-and-loot.md) handle the resulting item. The current playable chests have fixed contents. The [sword preview](items-and-loot.md#try-the-two-swords) uses two fixed copies to exercise identified and unidentified items. Random equipment generation and identification scrolls are planned.

## Area, source and item levels

1. **Area level** describes the danger of a place. It generally increases with dungeon depth and can also apply to a surface area. A [dangerous side room](dungeon.md#what-changes-with-depth) can have its own level. The player's level never changes it.
2. **Source level** belongs to the monster, chest or other lootable object. The area's level informs this value. A monster's [rank](monsters.md#variants-levels-and-ranks) is independent of its level.
3. **Item level** comes from the source that produced the item. Start with the source's level as the item level. A level 9 monster and a level 9 chest can therefore produce level 9 items from different tables.

Each base item has predetermined values. Apply the item level multiplier to the base values designated to scale. For example, a weapon with 12–20 base damage and a multiplier of 1.25 deals 15–25 damage before rolled properties. The curve and rounding are open.

[Requirements](attributes.md#requirements) determine who can equip the item, usually through attributes. Item level does not automatically impose a player level requirement. Attribute scaling of weapons and abilities remains a [separate decision](attributes.md#design-todo).

## Drop tables

Use the source's drop table to determine what is available and how often the player gets a chance at it. A chest can favor supplies while a monster of the same level favors weapons. A monster's visible gear has no bearing on the result.

**Proposed order**

1. Resolve guaranteed quest outcomes separately. The [missing bell](dungeon.md#quest-todo) cannot be lost to a failed loot roll.
2. Make the source's allowed draws from a weighted table. A draw can yield nothing, gold, supplies, a category of equipment or an eligible authored Unique. An equipment category leads to a weighted choice of base item.
3. Set item level from the source. Calculate the base values once. For ordinary generated gear, roll the number of properties, then choose the properties and their values. A Unique uses its own definition.
4. Preserve the result, even if the player leaves it behind. A [broken chest](interactions.md#breaking-doors-and-chests) can lose some contents. Resolve those losses once against the same contents the player would have found by opening it.

**Item Quantity** is hidden and controls how much drops. **Magic Find** improves the chance of magical loot. **Gold Find** affects the amount of gold. As a starting rule, let Item Quantity affect the number of ordinary draws and Magic Find affect the chance of a first property. Neither changes item level. Decide separately whether Magic Find affects Unique eligibility or odds.

## Properties and rarity

Each base item defines its eligible properties. Each entry has a relative weight and a value range. Stronger properties can appear less often, and two copies of the same property can roll different values. Pick from the remaining eligible pool after each selection so mutually exclusive properties cannot appear together. The property list and ranges are a later design task.

**Proposal for review.** Skip a separate rarity roll. Use color and a label to summarize the number of rolled properties. Count each property once even if it changes two statistics. Ignore the item's built-in values.

| Rolled properties | Label | Color |
| --- | --- | --- |
| 0 | Normal | White |
| 1–2 | Magic | Blue |
| 3–6 | Rare | Yellow |
| Authored item | Unique | Antique gold, for example `#C7B377` |

This leaves one authored category in V1, **Unique**. There is no Legendary tier. [Unique monsters](monsters.md#variants-levels-and-ranks) use orange.

### Example for testing drop frequency

Start with a 20% chance of the first property on an ordinary equipment drop. After each success, give the item a one-in-three chance of another property. Stop on failure, when the eligible pool is empty or at six. With six compatible choices available and no bonuses, the example gives these results.

| Result | Chance per ordinary equipment drop |
| --- | --- |
| At least three properties | 2.22% (1 in 45) |
| Exactly three properties | 1.48% (about 1 in 68) |
| Exactly six properties | 0.082% (1 in 1,215) |

Six properties are 18 times rarer than exactly three. At two such equipment drops per minute, a Rare averages once every 22½ minutes. These numbers illustrate pacing, with no guaranteed timer. Measure actual drops and useful upgrades per hour across area levels, combat speeds, chest routes and Magic Find bonuses before choosing rates. A good combination of properties and high rolls can still make a three-property item more valuable than one with six.

## Names and identification

Use the base name for Normal, Magic and Rare items. Show rolled properties separately after identification. Only Uniques and future Set items have individually authored names. An ordinary **Longsword** keeps that name whether it has one property or six.

**In the preview**, Inventory and open containers show an identified item's name, level and signed property values in their saved order. An identified Unique shows its personal name first and the base name beneath it. For an unidentified copy, only the base name and **Unidentified** appear. The level, values and Unique identity stay hidden through transfers, drops and reloads. Ground labels and pickup messages use the visible name. [Examine](interactions.md#examine-and-discoveries) adds a short description and leaves statistics to Inventory.

**Planned identification.** All magical gear starts unidentified, including Magic, Rare and Unique items. Use one identification scroll to reveal an item's existing properties. No village identification service is planned for V1.

**Proposed presentation.** Show the base name, color and **Unidentified** before using the scroll. Reveal a Unique's personal name along with its properties. Decide whether unidentified equipment can be worn before implementing equipment.

## Saving generated items

The [fixed examples](../game/items/sword_samples.gd) already carry resolved values. The level 3 sword has +2 Strength. The unidentified level 7 sword has +4 Strength, +1 Dexterity and the Unique ID `oathkeeper`. These values illustrate storage and display. The [version 16 checkpoint](architecture.md#player-and-world-snapshots) keeps each copy with its current owner, including a chest or ground slot outside the loaded area.

**For future generation**, preserve the resolved drop against the stable source and dungeon instance, including an empty result. Carry the [individual item record](architecture.md#individual-items) through equipment and [personal storage](items-and-loot.md#personal-storage) as those systems become available.

On [Save and Exit](world-plan.md#save-and-exit), restore the result and its current owner together. A failed bag placement keeps the original result available. Reloading must never roll another item, refill an emptied chest, duplicate a transferred item or change an identified roll. Consume the scroll and reveal the item as one action.

## Deferred work

Defer player-improved quality, sockets and their contents, Set items, durability and crafting. If introduced, quality can improve a weapon's damage separately from item level. Decide on the specific property list, weighting, ranges and exclusions after the generation rules are settled.

## Design references

Diablo II uses descriptive affixes for Magic items and separately generated names for Rares. Den of Evil keeps the base name for both. See [Blizzard's Magic and Rare items guide](https://classic.battle.net/diablo2exp/items/magic.shtml). Weighted source tables, empty results and separate property selection draw on [this breakdown of Diablo II item generation](https://asukawang.com/blog/under-the-hood-diablo-ii-item-generation/). The proposed rates and level multiplier above are specific to Den of Evil.

The suggested antique gold sits between [Diablo II's gold](https://classic.battle.net/diablo2exp/items/) and [Diablo IV's tan](https://mythicdrop.com/guide/diablo-4-item-rarity) for Unique items. The swatch is a starting point for our UI.
