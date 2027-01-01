# 36.5 · Complete the campaign and unlock Endless

[36 · Dungeon population and campaign integration](index.md)

**Depends on** — [32.3](../032-death/step-3.md), [36.3](step-3.md)

## Implementation

Give a finite campaign a designated final boss. Use the existing encounter, credited final death, travel, reward and save paths. Defeating that boss earns a playable ending and [Endless access](../../docs/dungeon.md#campaign-and-endless). A repeatable test route can be short. Leave the production length, story, boss cadence and final presentation open. The missing bell and any single village service must remain optional for completion.

Keep the victory, reward, ending presentation state and campaign routes with the winning character. Share only the Endless unlock across all current and future characters in the local game. Record durable proof of victory with the character before publishing the shared unlock. Make publishing idempotent and recover any interruption before character selection, even when resuming another character first. An older personal checkpoint must never revoke an earned shared unlock. Test profiles cannot grant access in normal play.

## Acceptance checks

- Before the first victory, escape by scroll and die on separate attempts. Retry the campaign with lasting progress. Neither action, reaching the boss, defeating an ordinary gate boss nor an intermediate phase unlocks Endless.
- Win and see the ending. Confirm that existing and newly created characters gain access. Another character keeps their own active campaign, XP, gear, routes and journal without receiving a victory.
- Kill the final boss and die on the same tick. Preserve the ending, XP, unlock and permanent progress once alongside the grave return and backpack loss. No revival or duplicate grant.
- Interrupt before the victory commit, after it but before publishing access, and during the ending. Restart twice and switch characters. Only a committed victory grants access. Unfinished presentation can resume safely. A completed ending never replays automatically on loading.

## Verification

Add completion, interrupted-write and shared unlock tests. Record the playable path, ending, recovery and character selection on mouse and touch. Run the full suite.

```sh
godot --headless --script res://tests/run.gd
```

## Documentation

Document the ending trigger, shared unlock, current-build recovery and unresolved content decisions. Update [dungeon.md](../../docs/dungeon.md), [progression.md](../../docs/progression.md), [world-plan.md](../../docs/world-plan.md) and [architecture.md](../../docs/architecture.md).
