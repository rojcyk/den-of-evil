# World implementation plan · #16

This plan tracks the completed foundation for region streaming, dungeon instances and [Save and Exit](settings-and-debug.md#save-and-exit). [V1](dungeon.md) uses Ashwick as its surface hub. The [larger open world](world.md#planned-world) is reserved for expansions. Travel between successive dungeon floors and [saving a descent](dungeon.md#saving-a-descent) extend the work below.

## Milestone 1 · World state and saving

| Step | Work | Acceptance check |
| --- | --- | --- |
| 16.1 | [x] Generalize authored map definitions. Give maps, placements and entrances stable IDs. | Load two layouts through the same game code. Reordering objects preserves their identities. Reject duplicate IDs. |
| 16.2 | [x] Identify locations by map, instance, walkable surface and tile. | Identical tile coordinates on different floors or in different instances stay independent. |
| 16.3 | [x] Separate the player session from loaded maps. Give the world manager responsibility for their lifetime. | Replace a map without replacing the bag or leaving a stale interaction or duplicate actor behind. |
| 16.4a | [x] Track changes independently of scene nodes. | Remove and recreate the yard. A looted chest stays empty and locked doors stay locked. |
| 16.4b | [x] Write and restore a versioned player and world snapshot. | Restart the process and restore the same player, inventory, objects and location. Loading twice has the same result. |
| 16.4c | [x] Implement **Save and Exit** and recovery. | Interrupt writes, exhaust storage and damage the newest save. Verify the failure and recovery behavior below. |

### Save and Exit

**Development policy.** A new build may require a fresh character when its data format or content changes. Skip migrations and cross-build compatibility tests. Keep current-build saves reliable across scene changes, restarting, interrupted writes and recovery. Update test fixtures directly when the format changes. Mark an incompatible format clearly and use the fresh-start flow. Historical upgrade paths below describe the current reader.

1. **Finish the current operation.** Accept the command once and block new gameplay input. Complete an accepted transfer or other indivisible action. Cancel an uncommitted drag. At a safe simulation boundary, pause gameplay and capture a consistent snapshot. If travel is in progress, use a complete departure or arrival state with a valid standing tile. Never save half a transition.
2. **Capture player and world together.** Include inventory, progression, location, dungeon instance and return point, plus changes to loaded and unloaded areas. Track changes as gameplay happens so a region can release its assets before the player saves. Preserve spawned and removed objects, explicit empty containers and changed locks. Store one record per object even when it spans regions.
3. **Commit safely.** Write a new version separately, finish and verify the writes, then publish the complete save as one unit. Keep the previous good save available through the commit. If unchanged regions reuse earlier data, retain every record needed by either save. Serialize save requests so an older write cannot replace a newer one.
4. **Protect unsaved progress.** Show progress while saving. On failure, keep the current session and previous save intact, explain the failure and offer **Retry** or **Return to game**. On desktop, also offer **Save elsewhere…** and **Quit without saving**. Verify the alternate save before switching folders. Require a separate confirmation to discard progress. A repeated click or close request must never bypass the save or confirm discarding progress.
5. **Restore before resuming play.** Validate the format, content IDs and locations before replacing live state. Reject unsupported data safely and explain when a fresh start is needed. If the latest write is incomplete or corrupt, offer recovery from a verified previous save when available. Never silently start over or overwrite the only copy.

Use the authored map as the starting point and apply saved changes before objects become interactive. Rebuild navigation, collision and views for nearby content. Leave distant regions unloaded. Discard ordinary walk and interaction commands, open container access and animation playback on restore. Keep [player settings](settings-and-debug.md) separate.

The [version 25 checkpoint](architecture.md#player-and-world-snapshots) preserves the [Ashwick zombie's](ashwick.md#graveyard-sword-practice) HP and the player's practice attack. Existing version 24 Ashwick saves start with a healthy zombie and no pending attack. Version 24 [Grave Watch](combat.md#play-grave-watch) saves keep their patrol and attack. Versions through 23 have no melee command. Version 23 retains its combat rolls.

Restore the approach or remaining wind-up, or continue recovery after a committed strike. Keep the next legal start time even if movement canceled the swing. Restoring twice must never repeat an HP loss.

**First end-to-end check.** Collect the [chest key](items-and-loot.md#yard-keys), unlock the yard chest and open it. Use **Take All**, close and lock it, then choose **Save and Exit**. Restart and confirm the bag contains 100 coins and both keys and the chest is locked and empty. Repeat after unloading the chest's region. If a save is interrupted, recovery must produce one complete checkpoint. The bag and chest must never come from different checkpoints.

## Milestone 2 · Surface streaming

| Step | Work | Acceptance check |
| --- | --- | --- |
| 16.5 | [x] Split the surface into regions using stable world coordinates. Load a small set together first. | Walk across boundaries without seams or duplicated objects. A building spanning two regions keeps one state. |
| 16.6 | [x] Attach and detach local navigation data. Distinguish unloaded tiles from blocked ones. | Cross a boundary, reverse direction and route around a locked door without rebuilding unrelated regions. |
| 16.7 | [x] Stream assets in the background and [batch creation and removal](architecture.md#removing-objects) with #14. | Save during loading or unloading. A stale completion cannot change the saved position or resurrect a removed object. |
| 16.8 | [x] Measure frame times, memory, live objects and save costs over repeated journeys. | Memory stabilizes after warm-up. Saving and restoring do not instantiate every visited region. |

## Milestone 3 · Multiple surfaces and dungeons

| Step | Work | Acceptance check |
| --- | --- | --- |
| 16.9 | [x] Connect walkable surfaces through authored stairs, ramps and other legal routes. | Save on a bridge and beneath it at the same coordinates. Restore each on the correct surface with correct picking and routing. |
| 16.10 | [x] Add independent dungeon instances and entry and return transitions. | Save inside a changed dungeon, restart there and exit to the correct surface location after its region unloaded. A second instance retains its own contents. |

## Saving an active run

[Step 26.1](../plan/026-dungeon-lifecycle/step-1.md) adds one active [run ID](world.md#dungeon-run-identity) to the [version 19 checkpoint](architecture.md#player-and-world-snapshots). Save the ID in town even when every dungeon floor is unloaded. Versions 1–18 resume with no active run. A missing or foreign run reference on a floor must fail validation before the live world changes.

Run `godot --headless --script res://tests/run.gd -- dungeon_run dungeon_travel world_location world_changes world_snapshot world_manager save_exit`. The [run checks](../tests/dungeon_run_test.gd) reuse a chest name on two floors in two runs. Opening one chest changes only its own record. The checks also restore separate piles above and below a bridge and reopen a town save twice in a fresh process. The entrance finds the same run and the emptied chest stays empty without loading floor views.

For [step 26.2](../plan/026-dungeon-lifecycle/step-2.md), follow the [church route](world.md#descend-through-the-church). Empty the archive chest, drop the rope, lock the door and take the southern arch to the lower hatch. Save and restart in the burial vault. Climb back, check the unchanged archive and repeat after saving in Ashwick. A save during preparation must resume on the departing side.

Run `godot --headless --script res://tests/run.gd -- church_descent dungeon_preparation dungeon_travel layered_world world_manager region_stream save_exit ashwick_journey`. The [church checks](../tests/church_descent_test.gd) cover canceled and failed arrivals, retries, repeated crossings, cleanup and restoration.

### Checking run replacement

Run `godot --headless --script res://tests/run.gd -- run_replacement` for [step 26.3](../plan/026-dungeon-lifecycle/step-3.md). The [isolated suite](../tests/run_replacement_test.gd) uses the church stairs, empties both chests and drops a rope. It replaces the run in Ashwick and restores the checkpoint twice in a fresh process. Both floors start clean. The prayer book discovery, carried loot, exact unidentified sword in the stash and two test route unlocks survive.

The [replacement checks](architecture.md#replacing-a-dungeon-run) also cover a pending descent, stale requests and a reduced coin stack limit. If the burial vault's thirteen coins no longer fit, the old run stays playable and no replacement signal fires. Restoring the limit permits one successful retry.

The [checkpoint](architecture.md#player-and-world-snapshots) keeps earned routes separate from floor changes, as introduced in version 20. Versions 1–19 start with no route unlocks. Version 19 keeps the current run. Replacing a run clears [health and mana](architecture.md#health-and-mana) records for its floors. The player and village retain their current amounts.

### Checking expedition autosaves

Run `godot --headless --script res://tests/run.gd -- expedition_autosave` for [step 26.5](../plan/026-dungeon-lifecycle/step-5.md). The [isolated suite](../tests/expedition_autosave_test.gd) restarts after church entry, descent, ascent, return to Ashwick and run replacement. Check the exact landing, run ID, chest contents and route out. Loading the checkpoint must leave the file list unchanged.

The suite also checks the [gameplay clock](architecture.md#expedition-autosaves), preview isolation, canceled trips, streaming gaps, failed and overlapping writes, scene removal and alternate folder warnings. A later manual save must win. Interrupted publication and a damaged newest file must offer recovery from a verified checkpoint.

## Planned expedition checks

These checks extend the two fixed floors and their [autosaves](dungeon.md#saving-a-descent) to generated runs and future gameplay events.

| Scenario | Expected result |
| --- | --- |
| Empty a chest and kill a monster on floor 4. Descend to floor 5, return upstairs, visit Ashwick by stairs or waypoint and restart. | On each visit to floor 4 the layout is unchanged, the chest is empty and the monster remains dead. |
| [Unlock a deferred chest](../plan/018-discoveries/step-4.md), restart, open it and find nothing. | Unlock leaves it unresolved. The empty result persists after the next restart. |
| [Expand storage](../plan/023-personal-stash/step-2.md) and save a weapon in the final added slot. | A fresh process restores capacities before slots and finds one owner for each item. |
| [Trade and return](../plan/035-trade/step-3.md) after reaching floors 1 and 2, revisit both, then die on the first visit to floor 3. | Two total restocks. The middle trip preserves buyback. Death consumes the new visit before retiring the instance. Grave playback and reload add no refresh. |
| Confirm a final campaign victory, interrupt the unlock write and restart with a different character. | Recover the shared Endless unlock from committed completion. No second grant, transferred victory or change to the other character’s run. A failed kill cannot unlock the mode. |
| Reach Endless floor 8, visit a higher-level room, take a waypoint home, resume, die and retry. | The same attempt resumes after town. The new attempt starts at 1 with a best of 8. Another character has separate records. Campaign shortcuts never supply an Endless skip. |
| [Switch characters](../plan/033-progression/step-1.md) after a level gain, lesson and sale. | Each timeline restores its own gains, spent copies, prices, village and run. No transfer or bonus is repeated. |
| Discover a shortcut, unlock a waypoint and then generate a different layout. | Both routes still work in the new instance. Old enemies and container records cannot overwrite the new floor. |
| Wound a boss, interrupt a Scroll of Escape and save mid-fight. Resume, escape and restart in town. | Interruption preserves the scroll and wound. Success spends one scroll, retains carried loot, closes the run and awards no victory. The next instance has a fresh boss. |
| Kill the boss and die on the last cast tick. Restart at the grave. | No successful cast. Award victory, XP and permanent routes once. Lose the backpack including the unused scroll and retire the run. No revival on level gain. |
| Revisit an inactive floor after spending time on another. Repeat with a released shot after its shooter died. | No off-floor ticks or catch-up. Resume the shot with its original attribution and remaining path once. |
| Die in Ashwick or the cottage cellar while a church run exists. | Lose backpack contents. Retain equipped bags, equipment, XP, storage, world state and dungeon. Attackers return home, the grave remains clear and there is no restock. |
| Equip one item, deposit another and carry a third with some gold. Die underground and restart after the death save. | The player returns at the Ashwick grave with all experience and equipped gear. The deposit remains safe. The closed instance, backpack item and carried gold cannot be recovered. Loading again must not repeat the loss. |
| Carry a story item, store it, move it into a dungeon chest and lose it on destruction. Repeat with a permanently failed objective. | A surviving accessible copy prevents another grant. An eligible unfinished objective permits replacement in a fresh instance after loss. Completed and permanently failed quests cannot reissue it. |
| Sell an item to a merchant, kill them before restock and restart during loot placement. | Restore the death, failed personal quests and actual unsold and buyback copies once. A fresh dungeon cannot revive the merchant. |
| Save midway through a descent and restart after a long break. | The floor, route out, encounters, rolled loot, light, madness and fear resume without offline changes. |
