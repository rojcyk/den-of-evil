# 37.3 · Transfer quest items and grant each reward once

[37 · Quests and the journal](index.md)

**Depends on** — [31.3](../031-loot/step-3.md), [31.4](../031-loot/step-4.md), [34.2](../034-abilities/step-2.md), [35.5](../035-trade/step-5.md), [37.2](step-2.md)

## Implementation

Use real inventory copies for ordinary and dedicated quest items. Allow drops, deposits and normal chest losses. Dedicated story items are unsellable by default. Require a carried copy for delivery. Recheck all actual owners, including unloaded placements, stash, pending loot and any eligible merchant records, when considering a later replacement.

Commit consumption, completion, dialogue consequences, changes to Ashwick, rewards and the autosave together. Keep the prior state if receipt fails. Let the same ability be taught directly or awarded as a physical manuscript, with exactly one application of the selected reward. Leave the repeatable quest policy open.

## Acceptance checks

- Store an objective item. Show its known location if supported. Reject delivery without the item and block replacement while it remains retrievable, even in an unloaded area. Withdraw, drop, recover and hand in the same ID.
- Destroy the deposited copy or lose it when the run closes. Only a new eligible source in a fresh run can reissue it for an available unfinished quest. Test completed and permanently failed quests, a surviving pending drop and escape by scroll with the copy carried versus left underground. Only the carried copy survives closure.
- Exercise a full pack and unreachable drop placement. Test a final hand-in that frees precisely enough space. On failure keep both the objective and item. On success save once with a single reward.
- Compare a direct lesson with receiving the same skill as a book. One applies immediately, the other only when read. Test gold, gear, a permanent discovery, a service unlock, storage and a village change separately. No quest XP or duplicate reward on restart.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory item_instances ground_items chest personal_stash world_changes expedition_autosave world_snapshot save_exit
```

## Documentation

List supported reward types and how to verify ineligible replacements. Update [npcs-and-quests.md](../../docs/npcs-and-quests.md), [items-and-loot.md](../../docs/items-and-loot.md), [progression.md](../../docs/progression.md), [world-plan.md](../../docs/world-plan.md).
