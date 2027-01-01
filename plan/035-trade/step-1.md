# 35.1 · Pay from carried and stored coin stacks

[35 · Gold and merchants](index.md)

**Depends on** — [23.1](../023-personal-stash/step-1.md), [33.1](../033-progression/step-1.md)

## Implementation

Use the existing currency item. Plan withdrawals and delivery together against the final inventory state. An Ashwick merchant can accept carried coins, stored coins or a combination. A dungeon merchant has access only to carried coins. Keep the permitted funding sources explicit for other services. Never open remote stash access to other items.

Keep the command independent of the shop view. Revalidate balances, ownership, price and capacity at commit. A failed operation must leave both inventories and the offered item untouched. Publish a single coherent result to observers.

## Acceptance checks

- Pay a 100 gold price with 40 carried and 60 stored in Ashwick. Repeat with only stored gold. Fail both insufficient carried cases underground even with a full stash.
- Spend the final stack to free a delivery slot. Repeat when no slot becomes free. Reject a stale quote, moved stack or duplicate confirmation without losing gold.
- Save from the first notification and restore twice. Both the exact payment and delivery are present once or neither changed. Verify character isolation and no forced withdrawal of unrelated deposits.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory inventory_view personal_stash item_instances world_snapshot save_exit
```

## Documentation

Explain eligible funding sources and transaction failure behavior. Update [economy.md](../../docs/economy.md), [architecture.md](../../docs/architecture.md), [items-and-loot.md](../../docs/items-and-loot.md).
