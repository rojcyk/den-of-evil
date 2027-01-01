# 32.1 · Resolve death inside and outside the dungeon

[32 · Player death and expedition integration](index.md)

**Depends on** — [22.1](../022-equipment/step-1.md), [23.1](../023-personal-stash/step-1.md), [26.6](../026-dungeon-lifecycle/step-6.md), [29.6](../029-combat/step-6.md)

## Implementation

Accept a confirmed final death for the current character and location. Determine [the loss and return](../../docs/dungeon.md#death-and-the-grave) from the actual place of death. A loaded cellar and the existence of an active run do not imply a death in the church dungeon. Give the outcome a stable identity. Cancel pending actions, including any portal or container transfer. Stage the destination in Ashwick and a single replacement snapshot. Use a valid test arrival until [32.2](step-2.md) supplies the grave.

Everywhere, remove all backpack contents including coins, unequipped bags and quick-slot supplies. Retain equipped copies and equipped bags with their capacity, stash, XP, permanent world changes, quest progress and earned routes. Expire until-death effects. Prevent stale attacks from targeting the revived player. No corpse recovery.

- **Church dungeon.** Share the validated retirement operation with [escape](../026-dungeon-lifecycle/step-4.md). Keep the public test replacement command limited to Ashwick. Discard old floor contents, pending attacks and effects. Expire dungeon-only effects. Capture first visits before retirement and use [26.6](../026-dungeon-lifecycle/step-6.md) to commit one return. Only a trip with new visits qualifies for [restock](../035-trade/step-3.md).
- **Ashwick, cellar and other locations outside the run.** Keep all world and run records, including dropped items, wounds, NPC deaths, hostility and visit history. End pursuit and send surviving attackers back to their positions. Never emit a dungeon return, change merchant stock or expire buyback.

Save the loss, any applicable run changes and pending grave arrival together through 26.5. Grave playback never commits another death or return. Serialize overlapping saves. On failure retain a coherent retryable state and last valid checkpoint. Use configurable viable arrival values for HP, mana, light and madness.

## Acceptance checks

- In the church dungeon, test identical swords in backpack, equipment and stash plus coins in two locations. Lose only carried supplies, bag items and carried gold. Keep gear and storage IDs, modifiers, XP and route IDs. Check that the new descent cannot reach old loot.
- When present, include expanded backpack contents, quick references, pending doses and purchased stash upgrades. Remove carried items exactly once, clear stale quick access and prevent late healing. Keep stash upgrades. Verify equipped bag IDs and capacity survive while unequipped bags and all slot contents are lost.
- Repeat in Ashwick and the cottage cellar after leaving a damaged monster and loot in the church dungeon. Compare the entire run before and after restart. No return or refresh. Recheck attackers in 32.3 and real buyback in 36.4.
- Include an inactive equipped item. It keeps its slot and grants no benefits on return. Use [progression](../../docs/progression.md#1212-character-creation-and-saves) test records to check that a learned rank survives while an unread copy in the backpack is lost.
- Prevention or a phase change costs nothing. Submit final death twice, reload twice and deliver a delayed old hit. Only one loss and one pending arrival exist. A failed portal cannot duplicate travel.
- Fail destination preparation, a checkpoint write and an overlapping periodic save. Recover either the complete previous state or the complete grave state. Retry without mixed ownership, duplicate characters or a second closed run.
- Re-run the Ashwick replacement checks. A stale run ID and the ordinary reset command used underground still fail safely.

## Verification

Add a transaction suite using isolated profiles, injected failures and a fresh process. Run the new or extended coverage alongside these regression suites.

```sh
godot --headless --script res://tests/run.gd -- run_replacement dungeon_run dungeon_travel personal_stash item_instances equipment inventory world_changes world_snapshot save_exit
```

## Documentation

Record the commit boundary, recovery behavior and provisional arrival values. Update [dungeon.md](../../docs/dungeon.md), [items-and-loot.md](../../docs/items-and-loot.md), [world-plan.md](../../docs/world-plan.md), [architecture.md](../../docs/architecture.md).
