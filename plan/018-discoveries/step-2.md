# 18.2 · Find a church key and read the letter

[18 · Examination and discoveries](index.md)

**Depends on** — [18.1](../018-discoveries/step-1.md)

## Implementation

Place a readable prayer book and a separate locked chest in Ashwick's church using compatible existing art. On the first successful examination, grant the matching key. Let the player unlock the chest and read a short letter about the missing bell. The letter can be read in place. Keep this discovery independent of the later bell quest and leave the storage cellar unchanged.

Record the discovery by map, placement and discovery ID. Publish the reward and changed text together. Reuse the key catalog and chest save rules. If the bag cannot take the key, leave discovery available for another attempt.

## Acceptance checks

- Show the complete book → key → chest → letter sequence. A second examination gives changed text and no extra key.
- Fill the bag, try, free a slot and retry. A cancelled action or failed transfer neither consumes the discovery nor grants the key.
- Save immediately after discovery, after moving the key and after opening the chest. Reload each twice and cross a region boundary. No key, chest contents or quest progress duplicates.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- interaction_sim keys chest world_changes world_snapshot save_exit ashwick_journey
```

## Documentation

Document a reproducible church walkthrough and full-bag behavior. Update [ashwick.md](../../docs/ashwick.md), [interactions.md](../../docs/interactions.md).
