# 35.2 · Buy, sell and recover the same item from a merchant

[35 · Gold and merchants](index.md)

**Depends on** — [19.4](../019-item-instances/step-4.md), [25.4](../025-villagers/step-4.md), [35.1](step-1.md)

## Implementation

Give one live villager a Trade capability using [25.4](../025-villagers/step-4.md). Offer to buy any sellable item independent of specialization. Approach and revalidate the NPC, relationship, reach, availability and stock on every confirmation. Close access on departure, death, lost eligibility or unloading. Keep fixed offers and buyback records per character and merchant, independent of NPC combat equipment.

Use configurable [price rules](../../docs/economy.md#1314-merchants) and unlimited merchant buying funds. Unidentified sales use visible information only. Return a sold copy to this merchant's inventory at the actual sale price. Retain buyback records for the test across closing, travel and restart. Buyback expires only when stock actually refreshes. A return without a first visit retains the exact item and price.

## Acceptance checks

- Sell a known sword valued at 400 for a test price of 100. Reload and buy back that exact ID for 100. Verify rolls and identification survive. A different merchant cannot offer the same copy.
- Offer two indistinguishable unknown items with different rolls. Quotes match and leak nothing. Sell one and buy it back still unidentified. Show no level, including comparisons and receipt.
- Test full bag, insufficient room for sale proceeds, unavailable NPC, stock removed during selection and a repeated click. No lost item, revealed roll, unpaid delivery or duplicate ID.
- Work through a complete trade by mouse and touch. Merchant travel and a restore leave one owner for every copy. Test death transfer in [35.5](step-5.md).

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory inventory_view item_instances personal_stash interaction_sim region_stream world_snapshot save_exit
```

## Documentation

Document available offers, pricing examples, buyback ownership and approach rules. Update [economy.md](../../docs/economy.md), [entities.md](../../docs/entities.md), [interactions.md](../../docs/interactions.md), [items-and-loot.md](../../docs/items-and-loot.md).
