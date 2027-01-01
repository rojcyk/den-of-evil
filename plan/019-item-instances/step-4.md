# 19.4 · Separate inherent and magical rolls on each copy

[19 · Individual items and persistence](index.md)

**Depends on** — [19.3](step-3.md)

## Implementation

Extend [the individual item record](../../docs/architecture.md#individual-items) before real equipment. Use stable base or variant IDs, authored damage, armor, speed and requirements. Preserve hidden level, identification, the optional Unique ID and the distinct resolved inherent and magical values, including tier IDs where meaningful. A single property can affect multiple stats. Derive ordinary rarity by count. Keep the compact stack format.

Change the current four or five field record and its reader together. Update the two fixed sword definitions and test fixtures directly. Keep saved results stable within a build. Distinguish an explicit requirement adjustment from granting a qualifying attribute.

## Acceptance checks

- Create both sample swords in different inventories, save and restore twice. Keep both identities, levels, rolls and public descriptions. Reject duplicate ownership and malformed new data before changing the session.
- Compare two mace variants with the same base range and different inherent effects. Changing hidden level never multiplies damage, armor, speed or requirements.
- An inherent +12 Fire plus magical +18 Fire and +15 Cold counts as two magical properties. Reject +19 Fire in that example. Apply the 30 point ceiling to each element across the entire copy, including Unique effects.
- Test counts 0, 1, 2, 3 and 6. An inherent effect alone remains Normal. One all-attribute property counts once. Reject a seventh ordinary property, repeated property IDs across tiers and harmful ordinary rolls. Keep NPC weaknesses valid.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- item_instances sword_persistence inventory personal_stash ground_items world_snapshot save_exit
```

## Documentation

Describe the saved fields, visibility, validation and the updated samples. Update [architecture.md](../../docs/architecture.md), [item-generation.md](../../docs/item-generation.md), [items-and-loot.md](../../docs/items-and-loot.md).
