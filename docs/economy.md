# Supplies, inventory and the Ashwick economy

**Section 13 · V1 design.** [Item generation](item-generation.md) covers drops and identification. This page covers what the player can use, carry, buy and sell. See [Items and loot](items-and-loot.md) for what works in the current build. Prices, stack limits and examples below are starting values for playtesting.

[Implementation steps](../plan/sections-12-13.md) cover capacity, supplies, payments, stock and buyback. [Section 14](npcs-and-quests.md) covers access, shop specializations, replenishment and permanent merchant death.

## 13.11 Manuscripts

Manuscripts have **no item level**. A particular manuscript can have a minimum source level. Once eligible, a copy from a bookshelf and one from a high-level enemy teach the same rank increment. An ability can be learned before its requirements are met.

| Source | Intended availability |
| --- | --- |
| Ordinary monsters | Very rare |
| Magic and Rare monsters | Rare |
| Unique monsters and Bosses | Better chances or individually authored rewards |
| Bookshelves and hidden libraries | A reason to search, including guaranteed opportunities in authored rooms |
| Merchants | Limited copies of selected basic manuscripts per stock refresh |
| Quests, NPCs and spirits | A manuscript or a direct lesson |

Keep [learning and ranking up](progression.md#126-ability-ranks) independent of the source. Reading a manuscript consumes one copy. Surplus copies at learned rank 10 remain sellable. Direct lessons need no physical book. Unique weapons can temporarily grant abilities.

**Open decision.** Test whether some manuscripts should need an identification scroll before reading. Compare the cost of discovering an unknown ability with the cost of identifying equipment. Keep the final choice open.

## 13.12 Carrying capacity

Start with **20 backpack slots and 16 personal stash slots**. Keep the [ten combat equipment slots](items-and-loot.md#equipment-slots). Give the character separate bag slots. Equipping a smaller bag adds its slots to the accessible backpack. Expand personal storage separately. There is no weight limit.

| Item | Initial maximum per slot |
| --- | ---: |
| Individual equipment | 1 |
| Gold | 9,999 |
| Health or mana potions of the same kind and tier | 5 |
| Identification scrolls | 20 |
| Scrolls of Escape | 3 |
| Torches | 3 |
| Lanterns | 2 |
| Special ammunition of one type | 20 |
| Identical manuscripts | 10 |
| Keys and quest items | Defined by item, usually 1 |

Keep item identity and quantities through bag changes. **Proposed handling.** Permit a smaller bag or removal only when everything fits in the resulting space. Show how many slots are missing before committing. Do not silently drop overflow. Confirm the bag count, sizes, sources and shrink behavior before implementing expansion.

**Death everywhere.** Equipped bags retain their identity and capacity. [Lose the contents](dungeon.md#death-and-the-grave) of all backpack slots, including additional slots, carried coins, unequipped bags and quick-slot supplies. A quick-slot reference grants no protection.

## 13.13 Supplies and prices

Health and mana potions, light, Scrolls of Escape and identification scrolls give gold recurring uses. Keep potion drops scarce enough to reward buying supplies before leaving Ashwick. As the character levels, merchants offer more powerful and more expensive supplies. The character's level affects merchant offerings while [dungeon sources](item-generation.md#area-source-and-item-levels) retain their own levels.

| Purchase | Initial gold price |
| --- | ---: |
| Torch | 5 |
| Lantern | 12 |
| Minor health potion | 10 |
| Minor mana potion | 12 |
| Identification scroll | 5 |
| Special ammunition, per unit | 2 |
| Scroll of Escape | 250 |
| Basic weapon | 40–100 |
| Basic armor | 50–150 |
| Basic manuscript | 300–500 |
| First capacity increase through a bag | 2,500 |
| First personal stash expansion | 5,000 |

Five minor health potions, three minor mana potions, three torches and five identification scrolls cost 126 gold. Including one Scroll of Escape raises this to 376. Measure pickup choices, time to fill available slots, identification spending, sales of unidentified items, net gold and useful upgrades on the same trips. Compare both trips with actual sale proceeds and [the cost of walking back](dungeon.md#getting-back-to-ashwick). Repeat the comparison at higher levels with stronger potions. Tune merchant unlock levels and costs against supplies consumed per trip.

### Potions

**Drinking is instant. Recovery takes time.** Consume one potion and start its recovery together. There is no potion cooldown. Each additional drink adds its own recovery rate and remaining duration. Overlapping doses work simultaneously and expire independently. Health and mana have separate limits. Use the unpaused gameplay clock and preserve fractional progress across travel and restart.

| Example health potion | Total HP restored over time | Gold |
| --- | ---: | ---: |
| Minor | 50 | 10 |
| Lesser | 100 | 25 |
| Greater | 250 | 75 |
| Superior | 500 | 180 |

For a five-second test duration, a 50 HP potion restores 10 HP per second. Take a second dose two seconds later. Recovery rises to 20 HP per second for three seconds, then returns to 10 for the final two seconds. With enough missing HP the two doses restore exactly 100 HP. Resuming at second four must preserve one second of the first dose and three of the second.

Give mana potions equivalent tiers with separately tuned totals, durations and prices. Consider resistance potions later. Their effects and stacking rules remain open.

## 13.14 Merchants

Ordinary merchants buy any sellable item with unlimited funds. The blacksmith, provisioner, scholar and rarities dealer have [distinct assortments](npcs-and-quests.md#145-merchant-inventories). Basic potions, torches, lanterns, identification scrolls and Scrolls of Escape remain available for gold without a quantity limit. Equipment, including ordinary gear, manuscripts and gambling offers are limited. A particularly good Rare should be exceptional.

| Transaction | Rule |
| --- | --- |
| Buy ordinary stock | Start at 100% of calculated value. Consider base value, internal level, properties, tiers, actual rolls and Unique identity for known goods. |
| Sell an identified item | Start at 25% of calculated value. |
| Sell an unidentified item | Offer less, using only visible information. Two otherwise indistinguishable items must get the same offer regardless of hidden rolls. |
| Buy back an item | Put the exact sold copy in that merchant's inventory at the amount the player received. Preserve its identification state and properties until the next actual restock. |
| Buy from the gambling merchant | The offer looks like a basic item with no rarity color or hidden value cues. Pay and receive that exact item already identified. The reveal is part of the purchase and consumes no scroll. |

For example, a merchant pays 100 gold for a known sword valued at 400. The seller can buy that same sword back for 100. Keep buyback entries distinct from other stock, including gambling offers. If payment or delivery fails, preserve gold, ownership, the offer and its hidden information. A completed purchase transfers the gold and item once.

**Refresh limited stock only on a return to Ashwick following a first visit to at least one floor in the current instance.** Walking home, a Scroll of Escape, waypoint travel and dungeon death use the [same test](npcs-and-quests.md#when-stock-changes). Multiple new floors earn a single refresh. Repeated short trips to known floors keep the same stock and buyback. Use the character’s level at restock. Only an actual refresh expires buyback.

Players may deliberately start fresh runs to see new offers. Visiting floor 1 for the first time in each new instance qualifies the return even if the character has reached much greater depths. Creating the instance alone grants nothing. The player still pays for purchases.

Keep resolved offers, buyback ownership, prices and the last processed return per character and merchant. A [dead merchant](npcs-and-quests.md#143-permanent-death) drops all remaining limited goods, including buyback, plus a small fixed bundle of basic supplies. Leave exact bundle sizes, prices, gambling odds and tier thresholds for balancing.

## 13.15 Stored gold and recovery

**Ashwick merchants can draw directly from personal storage.** Support purchases using carried gold, stored gold or both. Commit the deductions and delivery together. A merchant in the dungeon accepts only carried gold. Players can still move coins manually. Death anywhere loses carried gold and leaves deposited coins intact.

### Recovery TODO

**The character continues if every merchant is dead.** Test an empty backpack, no stored supplies or gold and an already searched floor. Rely on existing skills, retained equipment, personal storage and dungeon finds. No automatic replacement services, free emergency supplies or forced new character. Measure the difficulty and possible dead ends. Keep the [floor 50 challenge](progression.md#1211-endgame-records) as a future achievement idea.

Compare the same route with a fully staffed village and with no shops. See [loot persistence and deferred work](item-generation.md#saving-generated-items) for Sections 13.16–13.17.
