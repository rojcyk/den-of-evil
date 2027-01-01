# 31.1 · Roll eligible bases and distinct equipment properties

[31 · Random loot and source tables](index.md)

**Depends on** — [19.4](../019-item-instances/step-4.md), [20.3](../020-attributes/step-3.md)

## Implementation

Build a data-driven roll using Godot Resources for authored ranges and weights and a dedicated random stream. Take area level, source level and an eligible equipment category as inputs. Use inclusive overlapping [base ranges](../../docs/item-generation.md#area-source-and-item-levels). Resolve the variant's inherent roll separately. Select an ordinary magical count directly, then distinct eligible properties, tiers and values. Persist the actual results using 19.4.

Prevent impossible combinations before drawing. Reject tables with gaps or insufficient compatible properties. Retire obsolete tiers as hidden item level rises. Use the provisional early and later distributions from [13.5](../../docs/item-generation.md#properties-and-rarity) as fixtures.

## Acceptance checks

- Validate the highest configured loot band and an area above it using an explicit test policy for [Endless](../../docs/dungeon.md#campaign-and-endless). Preserve legal guaranteed draws and bounded equipment values.
- Exercise every band boundary and an optional level 20 room. A Wooden Sword is excluded there while several stronger bases overlap. Change player level and keep the same results for the same inputs.
- Force zero properties in the early band and one through six later. Count each exactly once. Derive rarity, retain the base name and start magical copies unidentified.
- Every slot can roll HP or mana. Exercise movement, sight, a smaller all-five bonus, ability effects, a family bonus and a requirement adjustment. Reject ordinary penalties, arbitrary conditional bonuses and player Holy resistance.
- Check tier retirement, both ends of a range, the per-item elemental limit and impossible six-property pools. A save round trip preserves the next roll and the exact existing copy.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- item_instances sword_persistence character_stats world_snapshot save_exit
```

## Documentation

Publish the sample definitions, validator and replayable seeds. Update [item-generation.md](../../docs/item-generation.md), [architecture.md](../../docs/architecture.md).
