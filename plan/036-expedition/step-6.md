# 36.6 · Play Endless and keep personal depth records

[36 · Dungeon population and campaign integration](index.md)

**Depends on** — [36.5](step-5.md), [31.5](../031-loot/step-5.md)

## Implementation

Expose [Endless](../../docs/dungeon.md#campaign-and-endless) only with the shared unlock. Start a fresh attempt at Endless floor 1. Distinguish starting from resuming. Keep mode with the active dungeon and use its run ID as the attempt ID. Never silently replace a live run or let a campaign or previous attempt’s waypoint skip the start. Keep one active instance per character. Preserve campaign routes independently.

Update current and [best depth](../../docs/progression.md#1211-endgame-records) on successful floor arrival in the same checkpoint. Display both in play and retain personal best after the attempt. Save and Exit, stair travel and waypoint visits preserve a live attempt. Dungeon death or a successful Scroll of Escape ends it with the appropriate carried losses. Death in Ashwick preserves it. Keep each character’s records separate.

Increase danger with depth against bounded character growth. Test beyond the highest equipment band. Use documented provisional values for pressure, loot coverage and encounter rotation. Progress should eventually outstrip a sustained build through combat and resource pressure. No forced kill at a fixed depth. Validate routes, content, math and promised rewards even where survival is unlikely.

## Acceptance checks

- Enter with an earned campaign waypoint. Start at 1. Reach floor 8 and an optional area of level 12. The record is 8. Previewing a deeper floor, failing travel or returning upstairs cannot raise or lower the best.
- Return by waypoint, restart in town, then resume the same attempt. Check a frozen floor and the same record. Die in town on a separate trial. Compare a scroll escape and dungeon death from identical progress. Start again at 1 with a best of 8. Beat that record and resume twice.
- Switch characters. A second character with access has an independent best, gear, dungeon and campaign route history. A saved campaign can never become an Endless run by loading it after the unlock.
- Use reproducible early, late and extreme depths. Compare survival time, light use, sanity pressure and causes of defeat for different builds. Reject broken routes, missing encounter data, invalid calculations and empty promised loot pools. A legitimate defeat by escalating threats is a valid result.

## Verification

Add tests for attempt identity, depth, closure and restart. Capture starting, resuming, failing and beating a record on mouse and touch. Run the full suite.

```sh
godot --headless --script res://tests/run.gd
```

## Documentation

Document mode selection, records, persistence, the tested difficulty range and remaining balance work. Update [dungeon.md](../../docs/dungeon.md), [progression.md](../../docs/progression.md), [monsters.md](../../docs/monsters.md), [item-generation.md](../../docs/item-generation.md) and [world-plan.md](../../docs/world-plan.md).
