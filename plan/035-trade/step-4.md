# 35.4 · Purchase an unidentified offer and reveal it once

[35 · Gold and merchants](index.md)

**Depends on** — [24.2](../024-consumables/step-2.md), [35.3](step-3.md)

## Implementation

Give a merchant a distinct gambling offer. Resolve the actual item privately when stocking it. Use a configured offer price independent of hidden rolls. Store the identity and result through saves. At purchase, take the payment and transfer that copy already identified in the same commit, without spending a scroll. Keep ordinary unidentified sales and buyback separate.

Every unpaid offer [looks like a basic item](../../docs/npcs-and-quests.md#146-buyback-and-gambling). Hide rarity, color and identifying details across icons, text, comparisons, sorting and accessible labels. Preserve ordinary rarity colors on found unidentified gear. Keep price and odds configurable.

## Acceptance checks

- Compare two offers with identical public data and different rarities and secret rolls. Check price, selection, comparison text and cancellation. Nothing reveals the hidden roll or internal level.
- With insufficient funds, a full backpack or an invalidated interaction, observe the same hidden offer and balances. Reload and retry. A successful purchase grants precisely the originally rolled copy with its correct name and properties.
- Save immediately after delivery and repeat the confirmation. One charge, no scroll used and no copy remaining in stock. Revisit after a legitimate refresh to see new offers.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory_view inventory item_instances sword_persistence personal_stash world_snapshot save_exit
```

## Documentation

Describe the reveal point and provisional offer settings. Update [economy.md](../../docs/economy.md), [item-generation.md](../../docs/item-generation.md).
