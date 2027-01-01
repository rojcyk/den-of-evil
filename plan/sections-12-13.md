# Sections 12 and 13 · Progression, items and trade

[Implementation plan](index.md) · [Changes to built systems](index.md#changes-to-built-systems) · [Progression](../docs/progression.md) · [Item generation](../docs/item-generation.md) · [Economy](../docs/economy.md)

## Next build

[Individual items](019-item-instances/index.md), [stat sources](020-attributes/index.md) and [equipment](022-equipment/index.md) are built. For consumables, start with [24.1 · Timed recovery](024-consumables/step-1.md). It unlocks both identification scrolls and the shared effect clock.

```text
$build-feature plan/024-consumables/step-1.md
Read plan/sections-12-13.md for context. Implement just the named step.
```

Use the [shared rules](index.md#shared-rules) and the step's own prerequisites. Only the milestone checklist records completion. New work can require a fresh character. Verify the current build's saves and recovery, including interrupted operations and repeated restores. Do not spend a step converting saves from a previous build.

## Suggested order

1. **Use the existing equipment.** The [smithy gear](../docs/items-and-loot.md#smithy-gear) exercises the Bag and Inventory windows, requirements and equipped bonuses. [29.9](029-combat/step-9.md) is ready to use the active weapon in ordinary attacks.
2. **Prepare the expedition.** After 24.1, [24.2](024-consumables/step-2.md) reveals existing rolls with a scroll. [24.3](024-consumables/step-3.md) supplies the clock for [26.4 · Escape](026-dungeon-lifecycle/step-4.md). [26.5](026-dungeon-lifecycle/step-5.md) already saves transitions. [26.6](026-dungeon-lifecycle/step-6.md) will distinguish a return to Ashwick from an ordinary transition. Follow the [combat route](section-11.md) with fixed rewards through 32.3.
3. **Give rewards a source and owner.** [18.4](018-discoveries/step-4.md) can separate first chest access from loading. [23.2](023-personal-stash/step-2.md) can test expanded saves, [31.1](031-loot/step-1.md) can generate equipment from fixed inputs and [33.1](033-progression/step-1.md) can isolate characters. Add live container and kill rewards once their outcomes exist. A final kill can award XP and an empty loot result. Retrying ground placement must never reissue XP.
4. **Build the character.** Wire [levels and the tree](033-progression/index.md) and [lessons and the loadout](034-abilities/index.md) into the same active sources. Test paid refunds after payment and eligibility previews exist.
5. **Close the economy loop.** Add [bag and stash expansion](023-personal-stash/index.md), [trade](035-trade/index.md) and the [integrated expedition](036-expedition/index.md). Compare two trips by stairs or waypoint in one dungeon and a third ending at the grave. Repeat the third trip with a Scroll of Escape. Record which things changed exactly once on each return.

## Coverage

| Design | Implementation and proof |
| --- | --- |
| 12.1–12.3 · XP, levels and attributes | [33.2](033-progression/step-2.md) applies each earned level. [20.3](020-attributes/step-3.md) keeps Strength free of automatic damage. |
| 12.4 · Weapons and off-hands | [19.4](019-item-instances/step-4.md) defines base damage and speed. [22](022-equipment/index.md) exposes the active weapon. [29.9](029-combat/step-9.md) will use it for ordinary attacks. |
| 12.5–12.6 · Learning and ranks | [34.1–2](034-abilities/index.md) separates permanent lessons, duplicate books, bonus ranks and temporary grants. |
| 12.7 and 12.10 · Passive tree and refunds | [33.3–4](033-progression/index.md) checks connectivity, fees and ineligible gear. |
| 12.8–12.9 · Slots and eligibility | [29.7](029-combat/step-7.md) tests interruptions. [34.3](034-abilities/step-3.md) uses real skills and backpack references. |
| 12.11–12.12 · Records and characters | [33.1](033-progression/step-1.md) isolates timelines. [36.3](036-expedition/step-3.md) tests earned records through death. |
| 13.1–13.5 · Bases, inherent rolls, properties, tiers and rarity | [19.4](019-item-instances/step-4.md) validates copies. [31.1](031-loot/step-1.md) rolls them. [31.5](031-loot/step-5.md) checks exact counts. |
| 13.6–13.8 · Sources, Uniques and loot bonuses | [31.2](031-loot/step-2.md) tests weights, guarantees, limits and restricted sources. [31.4](031-loot/step-4.md) consumes final kills. |
| 13.9 · Containers | [18.4](018-discoveries/step-4.md), [30.1](030-encounters/step-1.md) and [31.3](031-loot/step-3.md) test first access, whole-stack loss, deposits and failed placement. |
| 13.10–13.11 · Identification and manuscripts | [19.3](019-item-instances/step-3.md) hides item level. [24.2](024-consumables/step-2.md) reveals rolled copies. [34.2](034-abilities/step-2.md) consumes books. |
| 13.12–13.13 · Capacity and supplies | [23.2–3](023-personal-stash/index.md), [24.1](024-consumables/step-1.md) and [35.3](035-trade/step-3.md) cover bags, stash, overlapping recovery and tiered offers. |
| 13.14–13.15 · Trade and gold | [35](035-trade/index.md) covers separate prices, buyback, payment, stock and gambling. [32.1](032-death/step-1.md) separates carried loss and retained storage. |
| 13.16–13.17 · Persistence and scope | [36.4](036-expedition/step-4.md) compares interrupted and continuous play. [36.5](036-expedition/step-5.md) and [36.6](036-expedition/step-6.md) test the shared unlock and individual depth records. Leave [deferred systems](../docs/item-generation.md#deferred-work) outside the build. |

## Decisions that still need review

Use replaceable examples for bag count, sizes, safe removal, manuscript identification, gambling prices and odds, shrine funding, merchant supply bundles and achievement triggers. Keep final prices, weights, ability catalogs, starting kit, boss cadence and waypoint presentation open. Use [Section 14](../docs/npcs-and-quests.md) for social conditions and [37](037-quests/index.md) for the church bell.
