# 31.2 · Resolve drop tables, loot bonuses and authored Uniques

[31 · Random loot and source tables](index.md)

**Depends on** — [31.1](step-1.md)

## Implementation

Resolve an explicit source table with area, source level, eligible categories, guaranteed draws and caps. Use [13.6–13.8](../../docs/item-generation.md#drop-tables). Decide Unique eligibility before the ordinary count. Author the Unique's identity and defining properties with variable spans. Make global, restricted and boss-specific eligibility explicit. Include limited supplies, coins, equipment, manuscripts by minimum source level and empty outcomes. Use test manuscript IDs until 34.2.

Snapshot the earning character's bonuses at source resolution. Apply Magic Find to eligible Uniques and higher ordinary counts, Gold Find to successful coin amounts and hidden Item Quantity to ordinary draws within limits. Keep guaranteed quest outcomes separate.

## Acceptance checks

- Force empty, supply, jewelry, weapon and armor outcomes. A visible NPC weapon never chooses a drop. Compare the same named Unique rolled twice with different values and instance IDs.
- A Unique monster guarantees at least one equipment piece. A Boss supplies several within its configured five-to-seven drop ceiling. Neither guarantees a Rare or Unique item. Test a separate fixed quest award.
- Force the last eligible and first ineligible roll for each Unique source. Magic Find can improve a boss-specific chance but never unlock a prohibited source. Gold Find never changes prices. Quantity cannot duplicate guarantees or exceed the cap.
- A qualifying high-level source can grant a manuscript with no item level. A low-level one cannot. No change to layout or combat random sequences.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- item_instances inventory combat_hit ground_items world_snapshot
```

## Documentation

Document the order of rolls, caps and eligibility examples. Update [item-generation.md](../../docs/item-generation.md), [economy.md](../../docs/economy.md).
