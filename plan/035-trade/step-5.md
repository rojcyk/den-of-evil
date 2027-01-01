# 35.5 · Drop the actual remaining merchandise on permanent death

[35 · Gold and merchants](index.md)

**Depends on** — [30.1](../030-encounters/step-1.md), [35.4](step-4.md)

## Implementation

Subscribe to the single final NPC outcome. Close trading, invalidate pending offers and transfer every remaining finite copy, including unexpired buyback and gambling offers, to the dead merchant's loot. Include one small fixed supply bundle. No unlimited funds or infinite stock become loot. Preserve hidden rolls and states. Unpaid gambles follow ordinary ground identification rules. Keep this transfer independent of Magic Find, Quantity and ordinary random draws.

Use the existing ground placement and retry mechanism. Split across multiple bags if needed. Commit death, stock removal and the new owners together. Pending drops remain recoverable without a second payout. A dead merchant cannot be restocked.

## Acceptance checks

- Sell a sword, kill the merchant before refresh and pick up the exact same ID while keeping the proceeds. Include an unidentified item. Repeat after expiry and after a buyback. Previously retired or player-owned copies cannot drop.
- With the same seed and stock history, kill the merchant before ever opening the shop and just after inspecting it. Compare the finite copies, hidden rolls and fixed supplies. A visit to the shop cannot create or reroll a death reward.
- Kill the seller during a pending purchase and after a successful purchase. Exactly one owner per copy, no stale charge, no free gambling identification and one fixed supply bundle.
- Force more than one bag of finite stock and block placement. Restart during retry, clear landing space and collect all items. No rerolls, truncation or duplicate ownership.
- Replace the dungeon and return after visiting new floors. The merchant stays dead and stock cannot repopulate. Check the same case after the last living merchant dies.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory item_instances ground_items personal_stash world_changes run_replacement world_snapshot save_exit
```

## Documentation

Document finite ownership, death ordering and ground overflow handling. Update [npcs-and-quests.md](../../docs/npcs-and-quests.md), [economy.md](../../docs/economy.md), [items-and-loot.md](../../docs/items-and-loot.md), [architecture.md](../../docs/architecture.md).
