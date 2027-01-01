# 35.3 · Refresh stock on returning from newly visited floors

[35 · Gold and merchants](index.md)

**Depends on** — [23.3](../023-personal-stash/step-3.md), [26.6](../026-dungeon-lifecycle/step-6.md), [31.2](../031-loot/step-2.md), [32.1](../032-death/step-1.md), [33.2](../033-progression/step-2.md), [34.2](../034-abilities/step-2.md), [35.2](step-2.md)

## Implementation

Generate initial stock once. Refresh limited stock for living merchants on the first successful return following one or more newly visited floors in the current instance. Use the committed 26.6 return facts for stairs to Ashwick, portals, waypoints and death. Expire the same merchant’s buyback in that commit only. Keep the last processed return, resolved offers and prices with the character even when the merchant is unloaded. Never restock a dead merchant.

Use the [four assortments](../../docs/npcs-and-quests.md#145-merchant-inventories). Ordinary potions, light, portal and identification scrolls stay unlimited. Limit equipment, manuscripts and gambling offers. Offer stronger, more expensive supplies with character level, magical equipment and an occasional exceptional Rare. Test bags and a permanent stash upgrade. Purchased upgrades cannot be charged twice. Do not apply player loot bonuses to stock.

## Acceptance checks

- First visit floors 1 and 2, then walk home. One refresh. Sell an item, revisit both and take a waypoint home. Keep identical stock and buyback. First visit floor 3 and die. One more refresh and expiry, with none on grave arrival. Exercise a death on revisits only.
- From separate saves escape by scroll with and without a first visit. Both close the run. Only the former refreshes stock. Check the same stock and buyback after a death in town or the cottage cellar.
- Stairs between floors, the cellar, cancelled travel, run replacement in town, a panel reopen, a level gain in town and reload cannot reroll stock. Restart during the return and compare stock IDs and prices.
- Compare two character levels with fixed seeds. Higher tiers cost more. Buy the last manuscript, then buy basic supplies repeatedly. Only the book runs out. Check no duplicate buyback, capacity upgrade or charge when the shop refreshes.
- Walk straight down and back repeatedly. Only the first actual floor visit qualifies. Start a new instance and verify a new first visit can qualify even below personal record depth. A new run alone earns nothing.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- dungeon_travel run_replacement expedition_autosave personal_stash inventory_view item_instances world_snapshot save_exit
```

## Documentation

Publish merchant fixtures, tier and price examples and evidence for each refresh boundary. Update [economy.md](../../docs/economy.md), [dungeon.md](../../docs/dungeon.md), [world-plan.md](../../docs/world-plan.md).
