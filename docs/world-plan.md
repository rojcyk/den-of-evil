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

1. **Finish the current operation.** Accept the command once and block new gameplay input. Complete an accepted transfer or other indivisible action. Cancel an uncommitted drag. At a safe simulation boundary, pause gameplay and capture a consistent snapshot. If travel is in progress, use a complete departure or arrival state with a valid standing tile. Never save half a transition.
2. **Capture player and world together.** Include inventory, progression, location, dungeon instance and return point, plus changes to loaded and unloaded areas. Track changes as gameplay happens so a region can release its assets before the player saves. Preserve spawned and removed objects, explicit empty containers and changed locks. Store one record per object even when it spans regions.
3. **Commit safely.** Write a new version separately, finish and verify the writes, then publish the complete save as one unit. Keep the previous good save available through the commit. If unchanged regions reuse earlier data, retain every record needed by either save. Serialize save requests so an older write cannot replace a newer one.
4. **Protect unsaved progress.** Show progress while saving. On failure, keep the current session and previous save intact, explain the failure and offer **Retry** or **Return to game**. On desktop, also offer **Save elsewhere…** and **Quit without saving**. Verify the alternate save before switching folders. Require a separate confirmation to discard progress. A repeated click or close request must never bypass the save or confirm discarding progress.
5. **Restore before resuming play.** Validate the format, content IDs and locations before replacing live state. Migrate supported older versions on a copy. Preserve incompatible saves and explain the problem. If the latest write is incomplete or corrupt, offer recovery from a verified previous save when available. Never silently start over or overwrite the only copy.

Use the authored map as the starting point and apply saved changes before objects become interactive. Rebuild navigation, collision and views for nearby content. Leave distant regions unloaded. Discard pending commands, open container access and animation progress on restore. Keep [player settings](settings-and-debug.md) separate.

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

## Planned expedition checks

These extend the completed foundation. The [church dungeon](dungeon.md) and its [autosaves](dungeon.md#saving-a-descent) are planned. Each character has one active save timeline with recovery backups. The periodic save interval remains open.

| Scenario | Expected result |
| --- | --- |
| Empty a chest and kill a monster on floor 4. Descend to floor 5, return upstairs, visit Ashwick and restart. | On each visit to floor 4 the layout is unchanged, the chest is empty and the monster remains dead. |
| Discover a shortcut, unlock a waypoint and then generate a different layout. | Both routes still work in the new instance. Old enemies and container records cannot overwrite the new floor. |
| Wound a boss, interrupt a portal cast with damage and save mid-fight. Resume, escape by portal and restart in town. | The interrupted cast spends nothing and the boss resumes wounded. The successful escape spends one scroll, restores the boss to full health and grants no victory or return portal. |
| Equip one item, deposit another and carry a third with some gold. Die underground and restart after the death save. | The player returns at the Ashwick grave with all experience and equipped gear. The deposit remains safe. The closed instance, backpack item and carried gold cannot be recovered. Loading again must not repeat the loss. |
| Lose the church bell on death before delivery. Defeat its boss in the next instance. Repeat with a bell in storage and after completing the quest. | Only the first case grants a replacement. Reloading never duplicates the bell or grants a second quest reward. |
| Save midway through a descent and restart after a long break. | The floor, route out, encounters, rolled loot, light, madness and fear resume without offline changes. |
