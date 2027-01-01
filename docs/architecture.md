# Architecture

Den of Evil uses Godot 4 and ships its own modules with defined interfaces. Plugins are internal initially. Community modding, downloadable code and a public plugin API are outside the initial scope.

## Project layout

Open `project.godot` at the repository root. The game starts in `game/main.tscn`. Organize runtime files by feature under `game/`, keeping each feature's scenes, scripts and assets together. Keep [editable Blender sources](graphics.md#blender-to-godot) in `art/blender/` and automated tests in `tests/`.

### Automated tests

Run the [test runner](../tests/run.gd) from the repository root with Godot 4.8. The first command runs all suites. The second selects suites by filename without `_test.gd`.

```sh
godot --headless --script res://tests/run.gd
godot --headless --script res://tests/run.gd -- terrain inventory
```

The runner imports assets once, then runs each suite in a separate process. An import failure stops the run. If Godot still marks a corrected asset invalid, select it in the editor and click **Reimport**. The import and each suite have a 120-second timeout.

The runner prints diagnostics for failed suites, continues with the remaining suites and reports totals. It exits with `0` on success or `1` for unknown suites, import failures, timeouts, Godot errors, failed or skipped checks, empty runs or inconsistent reports.

To add a suite, place a `SceneTree` script named `<name>_test.gd` directly in `tests/`. Print one `PASS` or `FAIL` line per check with a description, then exactly one matching summary such as `Inventory tests: 3 passed, 0 failed`. Call `quit(1)` on failure and `quit(0)` on success.

Automation uses `--fixed-fps 60` and starts suites in English so UI assertions work across system locales. The [translation suites](translations.md#check-the-result) load in-memory translations in their own processes. Elapsed times measure the test run only. For real-time debugging after import, run a suite directly with `godot --headless --script res://tests/terrain_test.gd`.

## Where a feature belongs

- **Core** owns the rules the game relies on. Navigation and combat are core systems even when their implementation is split into modules.
- **Extensible content** uses those rules to add variety. A skill can supply a radius and a cooldown when combat already understands both.
- **Optional features** can be disabled while the game remains playable. Disabling an effect must leave the underlying action and its consequences intact.

| System | Core | Extensible content or behavior | Optional features |
| --- | --- | --- | --- |
| [Grid](grid-and-occupancy.md) | Coordinates, occupancy, elevation | Tile properties | Grid overlay |
| [Navigation](navigation.md) | Pathfinding, movement, collision | Movement modifiers | — |
| [Interactions](interactions.md) | Action execution, range, interruption | New action types | — |
| [Combat](combat.md) | Targeting, damage resolution, attack execution | Skills, passives, effects | — |
| [Inventory](items-and-loot.md) | Storage, capacity, transfers, stacking | Item types, special containers | — |
| [Equipment](items-and-loot.md) | Equipping, validation, stat application | Weapons, armor, modifiers | — |
| [Loot](items-and-loot.md) | Dropping, spawning, placement | [Source tables, property weights and ranges](item-generation.md) | — |
| [Characters](entities.md#npcs-and-relationships) | Lifecycle, attributes, movement, relationships | Creature families, ranks, NPC behavior | — |
| [World](world.md) | Region streaming, instance lifetime, transitions, persistence, [V1 dungeon generation](dungeon.md#generating-a-floor) | Surface regions, dungeon pieces, encounters, locations | — |
| [Game saves](world-plan.md#save-and-exit) | Consistent player and world snapshots, storage and recovery | State owned by each gameplay system, [shared Endless access and personal records](progression.md#1211-endgame-records) | — |
| [Rendering](graphics.md) | Base rendering and visual representation | Materials, shaders, visual effects | Enhanced graphics |
| [Camera](controls-and-camera.md) | Following, rotation, zoom | Camera behaviors | Camera shake |
| [Audio](audio.md) | Playback infrastructure | Sounds, music, ambience | Advanced audio effects |
| [Settings](settings-and-debug.md) | Configuration and persistence | Module preferences | Debug tools |
| [UI](platforms-and-ui.md) | Input handling, responsive layout | Panels and components | Additional overlays |

Optional entries describe where these features belong if added. They do not commit the first prototype to delivering them.

## How the parts communicate

1. **Input and UI** turn a mouse or touch gesture into a gameplay command, such as taking an item. Both devices use the same command rules.
2. **Simulation** owns the world state. It validates targets, routes the player, executes actions and resolves their consequences. It can run without drawing a scene or playing sound.
3. **Presentation** reads state and responds to events. Rendering, animation, audio and UI can show a successful pickup only once the simulation has accepted the transfer. Resolve [translated text](translations.md) here. Keep commands, authored definitions and saved IDs independent of the display language.
4. **Infrastructure** handles saves, settings and debug tools. A debug override affects the rule it names. For example, disabling character collision leaves terrain collision intact.

## Map data and live state

The [map catalog](../game/world/maps.tres) holds stable IDs, file paths and [dungeon links](world.md#link-a-dungeon). [MapInstance](../game/world/map_instance.gd) loads the [authored definition](world.md#author-a-map) synchronously for startup, restoration and direct map changes. [Stair travel](#dungeon-travel) reads the destination definition in the background. Both paths verify its ID. A dungeon also checks the return against its origin's definition. Unknown or duplicate map IDs stop startup.

The [Windows preset](../export_presets.cfg) exports game resources and excludes editor tools such as the translation parser. For selective exports, include the registered translation catalogs, every definition listed in [maps.tres](../game/world/maps.tres), including those under `game/world/previews/`, its terrain and any scenes loaded by string paths. Check [scripted placements](ashwick.md#edit-the-kit), the [equipment catalog](../game/world/previews/equipment_catalog.gd) and the [fitting figure](../game/characters/fitting_figure.gd) for additional models. The [historical catalog](world.md#historical-test-fixtures) belongs to test processes only.

The main game builds the region index and groups placements and model paths by owner before [loading nearby content](#world-streaming). Each instance has independent doors, chests and inventories. Treat the shared definition as read-only. Standalone maps such as the [yard fixture scene](../tests/fixtures/test_yard.tscn) load all regions up front. Views appear in `_ready()`. A manager can use an existing `MapInstance` child named `Map` as its starting layout. A resumed checkpoint takes precedence.

Pair `definition.map_id` with a local placement ID to identify authored content across edits. Use `placements[id]` for its authored placement, `entrances[id]` for an arrival tile, `targets_by_id[id]` for a live interactive placement and `ids_by_target[target]` for the reverse lookup. [Removing a target](#removing-objects) clears both live lookups and leaves the authored placement intact.

### Chest definitions and placements

For a `MapPlacement.Kind.CHEST`, leave `chest_definition` empty to use the [standard chest](../game/world/iron_bound_chest.tres). To add a type, create a [ChestDefinition](../game/world/chest_definition.gd) Resource with a stable, nonblank `id` and optional `name` and `description`. Assign the same Resource to each copy. A map rejects distinct chest resources with the same ID. Treat shared resources as read-only during play.

For example, give two chests the same definition named **Coffer**. On `vestry_box`, set `name_override` to **Bell Keeper's Chest** and `description_override` to “Initials mark the lid.” Leave both blank on `spare_box`. Each field uses the first nonblank value from the placement, the definition and finally the standard chest. Set [locks and starting stock](#keys-and-locks) separately on each placement.

[World changes](#world-changes) still save locks and slots by map, dungeon instance where applicable and placement ID. The saved kind for chests remains **5**. Reloading reads the display text from authored data. Run `godot --headless --script res://tests/run.gd -- entity_identity` for [independence, validation and checkpoint compatibility](../tests/entity_identity_test.gd).

### Surface regions

[MapGround](../game/world/map_ground.gd) owns each region's base terrain and its [raised pieces](graphics.md#raised-terrain). `ground.height_at(point, layer)` interpolates the baked triangle at world X/Z on that floor. Omitting the layer selects the base. The player, route line, ground items and their interaction hints follow the relevant surface.

Use `map.create_simulation()` to pass the same [region index](../game/world/map_region.gd) to navigation and object registration. `ground.bounds` encloses all regions and can include gaps. Check `world.grid.contains(tile)` for base coverage, `world.grid.is_loaded(tile, layer)` for attached navigation and `world.grid.has_floor(tile, layer)` for available floor. The [tile state table](#regional-navigation) describes the base.

The [tollhouse fixture](world.md#walk-the-east-road) has one placement across two regions. Each wall segment belongs to the region containing its interior tile. The doors keep the map-wide IDs `tollhouse_west` and `tollhouse_east`. Region IDs stay out of location and save keys, so a change in region order preserves object state and existing saves.

### Regional navigation

The main game's [WorldSimulation](../game/world/world_simulation.gd) starts with navigation for the visible arrival area. Query `world.grid.is_region_loaded(id)` before using a region. A ground node or registered target can exist while an area is still loading or leaving play.

To change navigation alone, call `world.detach_region(id)` or `world.attach_region(id)` between ticks. Both leave terrain, views and registered targets in memory. Attachment requires resident content. Unknown IDs, repeated requests, nested changes and calls during a tick, a streamed graph update or after shutdown return `false`. [Try it in the yard](world.md#try-regional-navigation).

| `world.grid.tile_state(tile)` | Meaning | Yard fixture example |
| --- | --- | --- |
| `GridGraph.TileState.OUTSIDE` | No authored region covers this tile | (33, 1) |
| `UNLOADED` | Authored but navigation is detached | (33, 2) with `toll_approach` detached |
| `BLOCKED` | Attached with a fixed obstacle or solid object | The rock at (4, 0) |
| `OPEN` | Attached with floor | A tile beside a locked edge door |

Actors, reservations and remaining routes pin the regions they use, including both flanks of a diagonal even with actor collision disabled. Pending actions, held containers and occupied furniture pin their target footprints. Detachment returns `false` while a region is pinned. After success, `region_detached(rect)` dismisses affected menus and held gestures.

The [grid](../game/world/grid_graph.gd) assigns separate Godot `AStar2D` point IDs to stacked tiles at the same X/Z. Only [authored joins](world.md#add-a-raised-surface) connect floors. Attaching or detaching a region adds or removes all its floors and repairs seam links, including diagonals that lose a flank. Other points keep their IDs. The grid recycles released IDs. Reattachment uses current blockers, locks and door poses. Each operation clears cached reachability results and records one rectangle for [route checks](#changes-during-a-walk).

### Player session and map replacement

The [world manager](../game/world/world_manager.gd) owns one active map and its `WorldSimulation`. Its [PlayerSession](../game/world/player_session.gd) keeps the same `ItemSession`, bag and [personal stash](#personal-stash) across [map replacements](world.md#choose-a-map). Subscribe to `manager.session.resolved` once for player action results. Read `manager.session.actor` for the current controller.

The [main scene](../game/main.tscn) owns the [traveller](../game/characters/player_figure.tscn) under `Player`. Its model and material survive map changes. On restart the scene creates the traveller once and positions it at the restored location. Map definitions and checkpoints carry no player model path.

The [Maps menu](world.md#choose-a-map) lists catalog titles without loading map definitions. During play it calls `manager.visit_map(id)` with a listed surface ID or a listed dungeon link key. A surface with a `rows_entrance` also offers `manager.visit_map(id, &"rows")`. The `preview_action` label names the default shortcut. Leave it empty when the rows are the only entrance. Both arrivals can reload the current preview and share the map’s saved changes. Both the menu and the manager respect `DungeonLink.listed`. The cellar link is hidden, so [stair travel](#dungeon-travel) handles entry from the cottage. `visit_map()` returns an empty string on success or a message to display in the menu on failure.

Startup, restoration, Maps and direct `replace_map()` calls synchronously prepare every region within view of the saved tile or `entrance_location(id)`. Resuming far away skips the default starting area. [Stair travel](#dungeon-travel) prepares the same area over multiple frames. The manager validates the destination and registers the player with `world.add_actor_at(location)` before replacing the active map. An invalid starting layout reports the full error to Godot and offers **Retry**.

On success the manager shuts down the old simulation, removes its map subtree and queues it for deletion. Shutdown also runs when the manager exits the tree. It cancels pending commands, releases reservations, ends container access and detaches actors and targets.

After attaching the new controller, the manager emits `map_changed`. [The game](../game/main.gd) keeps the HUD and camera, cancels held input and drags, clears the menu, notice and old route, reapplies preferences and resets player interpolation at the entrance. The new logical location is available immediately. Wait for physics to sync before picking the new terrain with a ray.

### Character statistics

Read `manager.session.stats` for the player's [CharacterStats](../game/characters/character_stats.gd). Each newly attached controller shares that instance through `actor.stats` and releases it on removal. Travel retains the instance. A successful checkpoint restore installs a validated replacement before `map_changed`. Rebind listeners there. Totals are [calculated on demand](attributes.md#statistics-in-the-current-build).

Use `CharacterStats.create()` for an independent copy of the [traveller](../game/characters/traveller.tres). For NPCs, give a [CharacterDefinition](../game/characters/character_definition.gd) Resource a stable nonblank `id`, name, description and starting values. Leave `player` off. Call `CharacterStats.create(definition)` for each NPC and assign the result to that actor's `stats`. Creation returns `null` for invalid input. Treat the definition as read-only. NPCs need no inventory and reject equipment modifiers.

Use `CharacterStats.PLAYER_SECONDARY` and `PLAYER_RESISTANCES` for the [Character panel](attributes.md#read-the-character-panel). Player definitions reject nonzero `holy_resistance` and Holy in `damage_immunities`. A player modifier containing that key fails as a whole, even at zero. NPCs use `SECONDARY` and `RESISTANCES`, which include Holy. Destructible objects use the same resistance IDs as NPCs.

For a direct modifier, use a stable `StringName` source ID within each group. The isolated example below models a single bonus. Use [equipment commands](#equipment-commands) for an actual item with its own instance ID and requirements.

```gdscript
func check_breastplate() -> void:
    var stats := CharacterStats.create()
    stats.set_base(&"strength", 40)
    stats.set_modifier(CharacterStats.EQUIPMENT, &"example_ring", {&"strength": 10})
    stats.set_modifier(CharacterStats.TEMPORARY, &"potion", {&"strength": 5})
    print(stats.effective(&"strength"), " / ", stats.qualifying(&"strength")) # 55 / 50
    print(stats.meets_requirements({&"strength": 50}, &"plate_1")) # true
    stats.remove_modifier(CharacterStats.EQUIPMENT, &"example_ring")
    print(stats.meets_requirements({&"strength": 50}, &"plate_1")) # false
```

`set_modifier()` replaces all values for that group and source. Use `CharacterStats.PERMANENT` for lasting changes such as training. Read a group's sum with `contribution(kind, stat)`. A change emits `changed` once. Repeating an identical assignment or submitting invalid data leaves listeners quiet.

#### Equipment commands

The [player session](../game/world/player_session.gd) keeps the backpack and equipped items across map changes. Use the [world manager](../game/world/world_manager.gd) between simulation ticks. Both commands return an empty string on success or a reason for refusal. Capture the selected copy’s `instance_id` when the gesture starts.

| Call | Result |
| --- | --- |
| `manager.equip(index, slot, expected_id)` | Move the selected backpack copy into the chosen slot. Call this directly for a [swap](attributes.md#equipment-swaps). |
| `manager.unequip(slot, expected_id)` | Move the selected worn copy to the first free backpack slot. Either hand can remove a two-handed weapon. |
| `stats.loadout()` | Detached dictionary of owning slots and [individual records](#individual-items), including inactive pieces. |
| `stats.equipped(slot)` | Detached record or `[]`. Both hands resolve to one two-handed copy. `stats.owning_slot(slot)` gives its owner. |
| `stats.gear_active(id)` | Whether that instance currently contributes. |
| `stats.missing_requirements(slot)` | Unmet minimums, for example `{&"strength": {"required": 50, "available": 40}}`. Use `CharacterStats.requirement_message(missing)` for text. |
| `stats.active_weapon()` | Read-only weapon definition with authored `damage` and `attack_speed`, or `null`. [Practice](#repeating-melee) keeps its own attack. |

Set `equip_kind` on the [item definition](../game/items/item_definition.gd). Use `head`, `body`, `pants`, `gloves`, `shoes`, `amulet`, `main_hand` or `off_hand` for a single matching slot. Use `ring` for a choice of `ring_1` or `ring_2`, and `two_handed` for a main-hand weapon that reserves the off hand. `equipment_slots()` returns the allowed destination IDs as `StringName` values. An empty kind offers no slot.

The manager refuses commands while paused, busy, detached or already exchanging equipment. The session checks the selected ID again and rejects unidentified copies before checking requirements. Use `inventory_text()` and `rarity()` for [disclosure](item-generation.md#names-and-identification) in either location. Raw records include hidden data.

The session frees the incoming slot in a detached backpack, finds room for every displaced piece, then checks the complete proposed loadout. Direct equipment sources and all worn copies must have distinct IDs across the proposed bag, stash and active storage. The new piece must qualify using the final set. A refusal changes nothing and emits no signals.

On success the session installs the backpack contents and loadout before publishing `stats.changed`. [ResourcePools](#health-and-mana) refreshes both limits once. Bag `committed` and `changed` follow. Listeners can take a [snapshot](#player-and-world-snapshots) of the complete result. Rebind to the new statistics on `map_changed` after a restore.

The [item windows](../game/ui/inventory_view.gd) show carried copies in **Bag** and the loadout in **Inventory**. The [equipment grid](../game/ui/equipment_grid.gd) reads `stats.loadout()` and resolves the owning slot for each hand. Silhouettes, highlights and the off-hand reservation are presentation only. Both an action button and a completed drag use the same commands with the selected ID. Never remove the worn copy to start a drag.

[Main](../game/main.gd) binds the windows and [traveller equipment](../game/characters/traveller_equipment.gd) to the current session on map changes. On `stats.changed`, the traveller compares `fitted_model` paths for the body and hands. A change of eligibility alone leaves the fitted models in place. Rest restores the base hands and removes the held models until the traveller stands. The [Anvil preview](items-and-loot.md#equipment-preview) uses a separate figure.

[Melee presentation](../game/combat/melee_presentation.gd) supplies a practice sword only for an empty main hand. It copies `Cut` into a local `AnimationLibrary`. On a grip change, `track_set_enabled()` leaves the shield arm or both arms of a two-handed grip in their fitted poses. The torso continues the swing at the current simulation time. The shared animation and equipped attack values stay unchanged.

Run the [equipment suite](../tests/equipment_test.gd) for slot choices, independent rolls, inactive gear, atomic swaps, fresh-process restoration and checkpoint recovery.

```sh
godot --headless --script res://tests/run.gd -- equipment equipment_view inventory_view inventory item_instances sword_persistence character_stats personal_stash world_manager world_snapshot save_exit
```

#### Fixed gear

For an isolated statistics fixture, give `stats.set_gear(copies)` the complete array of identified [individual records](#individual-items). Pass an empty array to clear the fixture. The method refuses to overwrite a slotted loadout. Both `set_gear()` and `stats.restore()` operate on statistics alone. Use [equipment commands](#equipment-commands) and `manager.restore()` to keep live items and storage together.

```gdscript
const Samples := preload("res://game/items/sword_samples.gd")

func check_sword() -> void:
    var stats := CharacterStats.create()
    var sword := [&"iron_sword", 1, Samples.KNOWN]
    stats.set_gear([sword])
    assert(not stats.gear_active(Samples.KNOWN.instance_id))
    stats.set_base(&"strength", 25)
    assert(stats.effective(&"strength") == 27)
    assert(stats.attack_bonus(false) == 5)
    stats.set_gear([])
    assert(stats.effective(&"strength") == 25)
```

[FixedGear](../game/characters/fixed_gear.gd) rejects unidentified copies, invalid rolls and duplicate instance IDs, including collisions with direct equipment modifiers. It resolves requirements and bonuses from the definition and adds the base armor. A rejected set leaves the old one intact. For isolated fixtures, pass the same definition dictionary to `set_gear(copies, items)` and `restore(snapshot, items)`. World checkpoints use the project catalog.

Start with base attributes, permanent changes and independent equipment modifiers. Activate each copy whose adjusted requirements pass, then let its grants qualify others. Stop when no further copy qualifies. This excludes temporary effects, self-support and cycles without independent support. On a change, rebuild before notifying listeners. [ResourcePools](#health-and-mana) clamps once against the final maxima. Only active copies contribute to `effective()`, `qualifying()` and the [scoped queries](item-generation.md#fixed-property-targets).

[InteractionController](../game/world/interaction_controller.gd) refreshes its walking rate on attachment and statistic changes. It scales only the walker's distance per tick. `actor.can_see(tile)` checks distance from the committed tile on the current floor. Godot’s `Geometry2D.bresenham_line` traces the cells. Each link must pass the grid's melee obstruction check. Examine uses its own approach rules.

Run the [gear checks](../tests/identified_gear_test.gd) with the related suites.

```sh
godot --headless --script res://tests/run.gd -- identified_gear character_stats character_panel resource_pools combat_hit graveyard_practice interaction_sim world_snapshot save_exit
```

### Health and mana

Read `manager.session.pools` for the player's [ResourcePools](../game/characters/resource_pools.gd). The current `actor.pools` shares it. Travel replaces the controller and keeps the pools. Restore installs fresh pools and statistics together before `map_changed`. The [meters](../game/ui/vitals.gd) bind there and listen for `changed`.

On a [character definition](../game/characters/character_definition.gd), `starting_health` and `starting_mana` default to `-1` for full. A finite nonnegative start, including zero, is limited to the effective maximum. Other values fail validation. An invalid traveller stops startup before the world mounts. Live [statistic changes](attributes.md#statistics-in-the-current-build) can clamp an amount but never refill it.

Use `ResourcePools.character(stats)` for a standalone character. For persistent map owners, call `manager.active_map.pools_for(id)` with a stable local ID. An NPC entry in `MapDefinition.npcs` supplies a non-player definition. Its ID must be distinct from placement IDs. A door or chest with positive `MapPlacement.max_health` starts with that much HP and has no mana. Scenery and other ineligible owners return `null`. The [church test](../tests/vitals_checkpoint_test.gd) supplies these examples only in its isolated process.

For example, try these inputs on a fresh traveller in an isolated test.

```gdscript
var pools := manager.session.pools
pools.damage(99.8)       # About 0.2 HP remains. The HUD shows 1.
pools.spend_mana(22.75)  # 27.25 mana remains.
pools.spend_mana(30.0)   # Refused. Returns 0 and leaves 27.25.
```

`damage`, `heal`, `spend_mana` and `restore_mana` return the actual amount removed or added. Invalid or ineffective changes return zero. Use `can_spend_mana(cost)` to distinguish a free action from a refusal. A positive-to-zero HP crossing emits `changed` then `depleted` once. [Final death](combat.md#health-and-mana-in-the-current-build) remains separate.

The map creates pools on first access. Region unloading leaves them intact. [WorldChanges](#world-changes) records changes by map, instance and owner independently of locks and contents. Leaving the map disconnects those owners. Returning rebuilds them from saved values. Removing a placement clears its amounts. [Run replacement](#replacing-a-dungeon-run) clears all retired floor amounts and preserves the player and surface owners.

Run `godot --headless --script res://tests/run.gd -- resource_pools vitals_checkpoint world_manager world_changes world_snapshot save_exit ui_theme` for [pool rules](../tests/resource_pools_test.gd), display, ownership, travel and restart checks.

### Resolving a supplied hit

Use [DamageHit](../game/combat/damage_hit.gd) between simulation ticks. The [combat fixture](../tests/combat_hit_test.gd) gives `a_guard` 20 armor and 45% Fire resistance. To try the [mixed hit example](combat.md#resolving-a-hit) with normal rolls, supply an attack and the guard's contact details.

```gdscript
var guard := manager.active_map.pools_for(&"a_guard")
var hit := DamageHit.new(&"swing", DamageHit.Action.MELEE)
hit.add(DamageHit.Type.PHYSICAL, 40).add(DamageHit.Type.FIRE, 20)
hit.armor_penetration = 10
hit.penetration[DamageHit.Type.FIRE] = 5
var contact := DamageHit.Contact.new()
contact.block_chance = 50
contact.block_amount = 50
assert(hit.valid_for(true))
var result := manager.resolve_hit(manager.session.pools, guard, hit, contact)
```

Check `hit.valid_for(player_source)` when accepting a definition. The [world manager](../game/world/world_manager.gd) checks again using the live source. Only the session player can supply Holy. `DamageHit.new()` retains the fixed `CONNECTED` behavior of [21.2](../plan/021-health-and-damage/step-2.md) with no evasion, critical or block rolls by default.

1. Supply `contact.connected` for each victim. A failed contact skips all rolls. [Weapon attacks](combat.md#evasion-and-blocking) can be evaded and blocked unless `evadable` or `blockable` disables the check. Spells skip evasion and require `contact.block_spells` to allow a block. Facing never enters the calculation. Objects, ticks and hazards skip both checks.
2. Use `add()` for a fixed amount or `add_range()` for a uniformly rolled base or flat addition. Roll in definition order, group by type, then sum `increase_percent` and the matching `increase(type, points)` bonuses. Roll one critical per eligible target. Set `can_crit` to override the action default. Hazards and ticks default to off.
3. With `contact.smited`, merge the player's Physical into Holy before defenses. Subtract armor once after flat penetration. Apply elemental penetration after the target's [ordinary or exceptional resistance](combat.md#immunities). Use character stats or the destructible placement's `armor`, `resistances` and `damage_immunities`.
4. Roll block once for eligible damage left after defenses. Apply the sum of the attack and contact `incoming_percent` values, with a floor of zero damage. True requires a fixed amount and bypasses increases, critical, defenses, block and incoming changes. Deduct the sum once.

For multiple targets call `manager.resolve_hits(source, hit, contacts)` with a dictionary mapping each live pool to its contact. Filter stale, unloaded or depleted owners before submitting the batch. The manager validates the batch and calculates every outcome in owner ID order before the first HP change. An invalid action, owner or contact, pause, a busy manager or a calculation error rejects the whole request without changing HP or the next draw. A rejected single hit returns `null` and a rejected batch returns an empty array.

Read the committed result for each victim. Reuse it for feedback and follow-up effects.

| Fields | Meaning |
| --- | --- |
| `map_id`, `instance_id`, `source_id`, `target_id` | Owner scope. An empty owner ID identifies the player. |
| `attack_id`, `action`, `origin` | Supplied definition ID, action kind and the shared sequence number for this use. A later use gets a new origin. |
| `miss`, `critical`, `blocked` | `NO_CONTACT`, `EVADED` or `NONE` and the two roll outcomes. A hit can connect for zero damage. |
| `amounts`, `total`, `removed`, `depleted` | Read-only amounts by final type, their sum, actual HP lost and whether HP crossed to zero. |

Set `hit.accuracy` to the attack’s own points and `contact.evasion` to the contact’s own points. [DamageHit](../game/combat/damage_hit.gd) adds the corresponding signed character totals, including [Dexterity](attributes.md#provisional-starting-values), before flooring each at zero. Subtract accuracy from evasion, then clamp to 0–75%. For example, 15 points of contact evasion with a −10 penalty against 2 accuracy leaves 3%. An 8% roll connects. The attack's `critical_chance` replaces the common 5% base. Add the character’s adjustment and clamp to 0–100%. The default critical multiplier is 150%. Practice and supplied hits share this calculation. Keep character bonuses out of reusable attack definitions, including [future equipped attacks](../plan/029-combat/step-9.md).

To preview the player’s hit against a character, call `hit.calculate(true, target.stats, null, contact, manager.session.combat, manager.session.stats)`. For an object pass `null` for target stats and its placement in the third argument. Omitting the last argument omits the attacker's statistics. A preview preserves HP and the native RNG state. It does not check live ownership. For an area, use the committed results since each target advances the stream independently.

Run `godot --headless --script res://tests/run.gd -- combat_hit damage_hit character_stats world_snapshot world_manager save_exit door` for boundary rolls, mitigation, owner checks and [restart](#player-and-world-snapshots).

### Repeating melee

The [Ashwick layout](../game/world/village/ashwick_layout.gd) places one [practice target](../game/combat/practice_target.gd) at `graveyard_zombie`. Its HP belongs to the NPC owner `graveyard_dead`. While the commons are resident, the target holds one [actor footprint](#actor-occupancy) without a route or a terrain blocker. Unloading releases the model and footprint. A player saved on that exact cell may overlap the zombie on arrival and walk away.

The [Maps shortcut](world.md#choose-a-map) comes from `MapFile.destinations`. It calls `manager.visit_map(&"ashwick", &"graveyard")` with the same village journal. The manager refuses Maps travel while a practice swing is on cooldown. [Melee presentation](../game/combat/melee_presentation.gd) attaches the sword in the practice area or during the attack and displays committed results. It pauses with gameplay.

The [Grave Watch scene](combat.md#play-grave-watch) runs the normal Game with its own map catalog and save profile. Its [map definition](../game/combat/grave_watch_map.gd) supplies one patrol, the player's attack and the destructible placements. The [encounter](../game/combat/melee_encounter.gd) binds an NPC pool to a walking actor and a selectable [mobile target](../game/combat/melee_target.gd). Only the actor reserves tiles. The target supplies a stable ID, actions and defenses.

[WorldPointer](../game/world/world_pointer.gd) routes both input methods through the same pick and `actor.interact(target, &"Attack", pick.location)`. The controller hands the command to [Melee](../game/combat/melee.gd). A hostile mobile defaults to Attack. Other damageable targets require an explicit choice. The command keeps one target and asks `GridWalk.follow` for [reachable attack positions](navigation.md#following-a-melee-target).

On each unpaused physics tick the [world manager](../game/world/world_manager.gd) runs these steps in order.

1. Prepare the patrol's next move if present. [WorldSimulation](../game/world/world_simulation.gd) advances active objects and each actor's movement and ordinary interactions.
2. Update the mobile target's tile and picking index. Finish pending mobile interactions such as Examine against the updated positions.
3. Advance melee. Face a reachable part of the footprint and emit `started` at wind-up. At contact, check reach again, enter recovery and commit one [hit](#resolving-a-supplied-hit) from the session player. `melee.resolved(target, result)` supplies the outcome to the view. Seeking either animation never commits a hit.
4. Check item access and finish any ready [travel](#dungeon-travel).

The next start is gated from the previous start. Continuous swings carry fractional tick overrun forward. Movement, replacement or an action restriction can cancel the animation without shortening the gate. Ordinary damage leaves preparation intact. Depletion or removal drops the repeat target immediately. A lethal strike can finish recovery without a target. Detaching a controller releases its listeners and references to the registry and walk.

Run `godot --headless --script res://tests/run.gd -- graveyard_practice melee_attack interaction_sim footprint navigation_search layered_world door region_stream save_exit`. The [graveyard checks](../tests/graveyard_practice_test.gd) exercise normal Ashwick. The [melee suite](../tests/melee_attack_test.gd) includes viewport input, reach, cadence, interruptions, moving targets and checkpoint replay.

### Dungeon travel

[Passage](../game/world/passage.gd) supplies the [stair action](interactions.md#vault-stairs) and its single approach tile. A roof that still covers a hatch prevents picking it. **Enter** and **Descend** lead to the destination spawn. **Ascend** and **Exit** lead to the [parent map's return marker](world.md#link-a-dungeon). The cellar uses its link key as the instance ID. Both church floors use the active run ID. The manager refuses direct map changes from either church floor.

1. **Prepare.** Once the controller accepts a stair action, `manager.stream()` starts [loading the destination](#world-streaming) outside the scene tree. The current map remains playable. Walking past a stair loads no dungeon. Repeating the same action reuses the pending trip.
2. **Wait for both sides.** At the approach tile, the player's `request_travel` callback checks that the active map owns the stairs. The controller keeps its target and pins its region until the destination is ready. A different local command cancels the trip even if it fails or leaves the player in place. Stale and foreign picks have no effect.
3. **Activate.** After all actors advance on an unpaused fixed tick, `manager.advance()` checks the pending action, reach, visible regions, navigation and arrival tile. The departing controller emits one successful `resolved` result. The manager then installs the prepared map, graph and views together and emits `map_changed`. Rendering alone cannot switch maps.

On the first church descent, the pending arrival holds a separate `WorldChanges` with a provisional run ID. The manager adopts it only on successful activation. Canceling, failing or saving before that point leaves the departing world and its run ID intact.

If preparation fails, the current world stays active. At the stairs the manager logs the destination ID and reason and reports **Travel unavailable** once. Selecting the stairs again starts a fresh attempt. Cancellation, player removal, successful direct replacement or shutdown releases the pending destination. Outstanding reads drain without installing their results.

Run `godot --headless --script res://tests/run.gd -- church_descent dungeon_preparation dungeon_travel` for the [church route](../tests/church_descent_test.gd), [cancellation, pause, staged removals and route parity](../tests/dungeon_preparation_test.gd) and [round trips, restart and recovery](../tests/dungeon_travel_test.gd). In a manual simulation fixture, call both `manager.stream()` and `manager.advance(delta)` until the action resolves.

### World changes

Each world manager owns a [WorldChanges](../game/world/world_changes.gd) store in memory. It keeps one record per changed placement under `[map_id, instance_id]`. Surface changes use an empty instance ID across visits. A fixed dungeon uses its permanent link key. The cellar chest uses `stores_chest` under `[&"ashwick_cellar", &"cellar_steps"]`. In the historical fixtures, `vault_chest` under `[&"watch_vault", &"west_vault"]` and the same placement under `[&"watch_vault", &"east_vault"]` keep independent slots and locks. Records contain values only, so unloading can release the scene, targets, inventories and assets.

For a [run floor](world.md#dungeon-run-identity), the same key holds `[floor_map_id, run_id]`. The first successful **Open** of a fresh chest records its contents and lock. Later transfers update that record, including the empty slots after **Take All**. The lid pose and access expire on unload. Loose drops use `[surface_id, tile]` within the floor's records.

In Ashwick between ticks, `manager.ensure_run(&"church_steps")` creates or returns the same `manager.changes.run_id` without loading a floor. A different entrance, a call outside Ashwick or a pending first descent returns `&""`. Use `manager.changes.lookup([floor_map_id, run_id], placement_id)` to read an unloaded placement. For example, the archive and burial vault both use `stores_chest` under different floor IDs.

The map listens for `state_changed` on authored objects and records [removals](#removing-objects) separately. A chest records its lock and exact inventory slots. Both ends of a transfer emit `committed` before either emits `changed`, so even a deposit followed by immediate travel retains the items. A door records its lock and whether it is open. Retired objects stop writing to the store before teardown.

The [prayer book](ashwick.md#church-key-and-letter) records `discovery_id = &"torn_binding"` under `prayer_book` in `[&"ashwick", &""]`. After placing the key, `Inventory.add` calls the book’s callback before either inventory signal. The callback marks the find and emits `state_changed`. A failed add does neither. Restore checks the discovery ID against the [authored placement](entities.md#make-one-scenery-placement-examinable). The key can move independently. The `church_chest` placement supplies its fixed `letter` each time the panel opens, leaving all eight saved slots available.

A [light fixture](../game/world/light_fixture.gd) stores `lit` under its placement ID when its state differs from `starts_lit`. Most fixtures start lit. The abandoned croft’s `croft_hearth` and `croft_table` start dark. All six altar candles share one `high_altar` record. Returning to the initial state removes the record unless the fixture holds a discovery.

The [western cottage lever](ashwick.md#western-cottage-lever) uses the same [HearthLever](../game/world/village/ash_lever.tres) resource on the fireplace and the concealed stairs. The first cold **Examine** adds `discovery_id = &"ash_lever"` to `cottage_hearth`. Relighting keeps that ID alongside `lit = true`. A cold hearth without a discovery record still needs to be examined.

**Pull lever** records the same discovery ID on `cellar_steps` before notifying the route and menu listeners. Until then the covered stairs stay solid and have no actions. After the pull the staircase replaces the cover and offers **Enter**. The stair record marks the lever as spent, even when unloaded. Restore requires a matching hearth discovery and shows the stairs without replaying the pull. See the [lever and restart checks](../tests/hearth_lever_test.gd).

[Resting](../game/world/furniture.gd) lasts only while the actor occupies the chair or bed. The actor reserves the adjacent approach tile for standing up and resuming a checkpoint. Only the figure and camera move onto the furniture. See the [interaction and restart checks](../tests/furniture_hearth_test.gd).

Taking an authored [ground item](#ground-items) records its removal by placement ID, such as `house_rope`. Dropping it again creates a separate entry under the current map and instance. Each entry stores a stable surface ID, tile and exact slots. Emptying a pile or bag deletes that entry. Region retirement releases the live target and picking view while retaining the entry for the next visit.

The manager passes `manager.changes` to each replacement. To rebuild an instance directly, use `MapInstance.new(definition, instance_id, &"", manager.changes)`. Construction applies changes before creating navigation and views. A removed door leaves its original opening. A surviving door starts in its final pose, even if it was moving on departure. Chest lids start closed and the player must reopen the chest to transfer items. See the [round-trip checks](../tests/world_changes_test.gd).

### Replacing a dungeon run

The [world manager](../game/world/world_manager.gd) accepts both operations between simulation ticks with a live player, a matching nonempty `expected_run` and no pending stair action or destination. Capture `manager.changes.run_id` when issuing the request. An old request must keep its original ID.

- `manager.unlock_route(expected_run, route_id)` returns `true` once for a known shortcut or waypoint in Ashwick or on an active run floor. [MapCatalog.routes](../game/world/map_catalog.gd) maps stable `StringName` identifiers to `Route.SHORTCUT` or `Route.WAYPOINT`. Query `manager.changes.has_route(route_id)` independently of a gate, floor or tile. Only the [isolated suite](../tests/run_replacement_test.gd) registers routes today.
- `manager.replace_run(expected_run)` requires Ashwick. It checks the catalog, earned route IDs, church entrance and each linked floor's landing and fresh chest stock without creating floor views. Even a removed or empty chest needs valid starting contents for the next run. Failure returns an error string and leaves the old run intact.

On success the manager discards every placement and drop under the retired run ID and installs a fresh ID in one operation. The live village, actor, bag, stash, statistics, cellar and earned routes stay intact. The manager emits `run_replaced(new_run_id)` once after committing, while still busy, then returns an empty string. Wait until the call returns to take a snapshot or request another change. The map stays loaded, so there is no `map_changed` signal.

### World locations

A [WorldLocation](../game/world/world_location.gd) identifies a tile by map ID, instance ID, walkable surface ID and integer X/Z coordinates. Each simulation owns the walkable surfaces of one map, which can be one floor of a longer run. Use `world.surface` for the base or `world.surfaces.get_surface(&"bridge")` for the yard bridge fixture. Call `.at(Vector2i(58, 9))` on either to get a location for `world.pick_at(location)`, `world.add_actor_at(location)` or `actor.move_to_location(location)`. Read `actor.location` for the logical tile and `actor.destination` for the planned stop.

Within the simulation, [navigation cells](../game/world/nav_cell.gd) store `Vector3i(x, z, layer)`. Layer zero is the base. Higher indices are local to the loaded definition and can change with authoring order. Persist the surface ID. Use `grid.path_cells()` and `walk.remaining_cells()` when floor identity matters. Their planar counterparts project routes onto X/Z.

Use `key()` for value comparisons and dictionary lookups. Its read-only array can outlive the scene. Two separately constructed location objects can refer to the same tile.

```gdscript
var road := WorldLocation.Surface.new(&"toll_fork", &"visit_17", &"ground")
var arrivals: Dictionary[Array, bool] = {}
arrivals[road.at(Vector2i(1, -4)).key()] = true
var same_road := WorldLocation.Surface.new(&"toll_fork", &"visit_17", &"ground")
assert(arrivals.has(same_road.at(Vector2i(1, -4)).key()))
```

`MapInstance.new(definition)` generates a fresh ID for a surface visit. To recreate a visit or select a linked dungeon, pass the original visit ID or dungeon link key to `MapInstance.new(definition, instance_id)`. Reusing an ID alone recreates the starting contents. A snapshot restores both the address and the instance's changes. A gesture belongs to the loaded surface that produced the pick, so an old tap cannot trigger an action after reloading the same address.

### Player and world snapshots

The [version 25 snapshot](../game/world/world_snapshot.gd) contains `version`, the full `location`, `run_id`, permanent `routes`, player `stats`, the `combat` sequence, [health and mana](#health-and-mana) in `pools`, exact `bag` and `stash` slots, [changes](#world-changes) for loaded and unloaded maps and a `return_point`. Each slot is empty or holds a [stack or individual item](#individual-items). Restore keeps the session and both inventory objects. It replaces both slot arrays before either inventory emits `committed`, then emits `map_changed` before the two `changed` signals. Loading twice restores the same quantities, IDs and resolved values. Ordinary walk and interaction commands, container access and animation playback expire. [Preferences](settings-and-debug.md) stay separate.

The [player session](../game/world/player_session.gd) owns one [combat stream](../game/combat/combat_rolls.gd) for all attackers. New characters use Godot's randomized `RandomNumberGenerator`. Travel keeps the stream separate from floor generation and loot. Since version 23 the `combat` dictionary requires integer `seed`, `state` and `origin`. Restore the seed before the state, then resume from the last origin. It starts at zero and advances once per accepted action, even on a miss. Out-of-range origins fail validation and the counter cannot wrap. Restoring a pre-hit save reproduces the same outcome and next roll for the same inputs. A post-hit save keeps the wound without replaying the action.

Version 25 stores `combat.attack` in Ashwick when there is a practice target selected, a remaining attack cooldown or an action restriction. An idle player with no restriction or cooldown needs only the combat stream. The zombie's HP persists independently in `pools.world`.

Since version 24, [Grave Watch](#repeating-melee) requires `combat.melee`, including `combat.melee.attack`. Other maps reject the patrol record. Store the patrol ID, tile, goal, pause time, exact distance into the current step and facing. Restore both reserved endpoints even if the player used the debug collision override to overlap one. Resume normal collision checks after rebuilding the paid step.

The nested `attack` record keeps the command number, local target ID, phase, seconds remaining, cooldown until the next legal start, facing and restriction flag. Rebuild an approach from the player's last committed tile. Rebind a wind-up to its live target before resuming the clock. Recovery has already spent contact, including when a lethal hit cleared the target. Restore the pose from the phase without replaying feedback. A canceled command can still carry a cooldown.

`pools.player` holds current `health` and `mana` as floats. `pools.world` groups changed owners by `[map_id, instance_id]` and local ID. Objects store only `health`. NPCs also store `mana`, their `definition` ID and `stats` sources. Maxima come from those sources and authored data. Restore and checkpoint publication validate even unloaded owners, rejecting unknown, removed or mismatched owners and any missing, nonfinite, negative or over-maximum amount before installation or publication. Loading never repeats a cost, heal or depletion.

`routes` is a required array of distinct `StringName` IDs registered in the [route catalog](#replacing-a-dungeon-run). Restore and publication reject missing, malformed, unknown or duplicate entries before changing live state.

`run_id` is a required `StringName`, either `&""` for no run or `run_` followed by 32 lowercase hexadecimal digits. It stays in the save while the player is in town. Restore and publication reject a missing or malformed ID, a run token used for a surface visit, or a run floor location or record that lacks the matching active run. Validation checks inactive changes against catalog definitions without creating their views.

The `stats` record contains the five `base` attributes and three source dictionaries named `permanent`, `equipment` and `temporary`. Each maps a nonblank `StringName` ID to known statistic IDs and signed integer amounts. Each group allows up to 4,096 sources. Base attributes and coefficients range from 0 to 1,000,000. Dexterity divisors must be positive. Individual modifiers and authored resistances allow either sign up to the same magnitude.

Version 25 stores the [loadout](#equipment-commands) in `stats.gear` as a dictionary from owning `StringName` slot to original individual record. The field is omitted for an empty loadout. A two-handed weapon appears once under `main_hand`. Restore derives the reservation and rejects a conflicting `off_hand` record. The reader accepts a [fixed array](#fixed-gear) only when every copy has one unambiguous, compatible owner.

Inactive pieces keep their slots, IDs and rolls and share the 4,096-source limit with active pieces and direct equipment modifiers. Save each copy only in `stats.gear`. Keep derived effects, activity flags and equipment totals out of `stats.equipment`, which holds direct modifiers. Restore rebuilds eligibility and effects before validating current HP and mana. Loading twice counts each source once.

From version 16 onward, each decode creates one temporary `Inventory.Ownership` set. Equipment source IDs and individual IDs from the bag, stash, recorded chests and display chests, loose drops and loot bags share that set, including records on unloaded maps and in other dungeon instances. A repeated ID rejects the checkpoint before any live state changes, even when the two records have different properties. Verification before publication uses the same decoder. The set expires after the check.

On the surface and in unlinked floor fixtures, `return_point` is `[]`. Inside a linked dungeon it must match the immediate parent's `[surface_map, return_id]`. The burial vault saves `[&"church_upper", &"lower_return"]` and the archive saves `[&"ashwick", &"church_return"]`. Publication and restore check the [route back](world.md#link-a-dungeon) against the parent definitions without loading their scenes. The game checks terrain and models when preparing each exit.

During [stair travel](#dungeon-travel), a snapshot captures the departure map even if the destination is ready and the player is waiting at the stairs. During activation the manager rejects nested replacements and snapshots. Read the new controller in `map_changed` and capture the arrival after the tick. Restarting discards any pending trip.

Within each map's `changes`, placement IDs identify authored doors, chests, display chests, extinguished lights, discoveries and removed collectibles. Array keys `[surface_id, tile]` identify loose drops and bags. Their values are slot arrays of length one or eight. Restore checks item IDs, positive quantities, nonempty contents and valid ground positions against map data before loading views. Older snapshots without these entries start with the authored collectibles, lit candles and lit fireplaces. Each save directory holds one game with [automatic and manual checkpoints](#checkpoint-storage-and-recovery).

Call the [world manager](../game/world/world_manager.gd) between simulation ticks, outside map changes. During a step the snapshot uses the last committed tile center. The write and restore methods return an empty string on success or an error message on failure.

| Call | Behavior |
| --- | --- |
| `manager.snapshot()` | Copy the state into a dictionary. An empty dictionary means the world is busy or lacks a valid player location. |
| `manager.restore(data)` | Validate the dictionary and replace the live state only after the new map and player are ready. |
| `manager.write_snapshot(path)` | Write to an unused file path in an existing directory, close it and compare the reread data with the captured values. Existing files are left untouched. |
| `manager.load_snapshot(path)` | Read, validate and restore the checkpoint. Pass `true` as the second argument to either restore method for a `check_only` run that leaves the game unchanged. |

The file reader checks the header, payload size (up to 64 MiB) and SHA-256 digest before decoding Godot values with object decoding disabled. Unsupported versions, incompatible content IDs, invalid slots and blocked or out-of-bounds arrival tiles fail validation. Each decode indexes placement IDs and kinds once per changed layout, even across many instances. Region metadata stores terrain paths so this check leaves inactive meshes and collision data unloaded.

#### Upgrading older saves

**Existing behavior.** The following conversions document what the reader already does. New work follows the [development save policy](world-plan.md#save-and-exit). Update fixtures for the current format. A breaking change can require a fresh character.

The reader accepts versions 1–25. Version 24 Ashwick saves gain the zombie at full HP with no pending attack. Version 24 Grave Watch saves retain the existing patrol and attack. Versions 1–23 have no melee command. Version 23 keeps its existing combat sequence. Versions 1–22 start the combat stream at `CombatRolls.LEGACY_SEED` with origin zero. The next save records its exact position. From version 22 onward, the reader rejects player sources containing `holy_resistance`. Direct `CharacterStats.restore()` calls do the same. NPC sources can still include it.

**Versions 17–21** can contain older player modifiers. The snapshot reader checks each original group size, source ID, statistic key and amount before removing `holy_resistance` from a copy of each permanent, equipment or temporary source. It keeps all other entries under the same ID and omits only sources left empty by the removal. For example, a source with +4 Strength and +20 Holy resistance still grants +4 Strength after travel, resaving and repeated restores. Invalid data leaves the input and live game unchanged. Versions 1–16 start with the traveller's default attributes (10 each) and no modifiers.

Version 21 and later preserve saved health and mana, including changes to unloaded owners. Versions 1–20 initialize pools from authored starts after restoring any saved statistics. Version 20 retains its routes and run. The next save records actual amounts, so later restores preserve wounds and spending.

When changing authored limits, keep current-build pool values valid, including unloaded owners. The reader rejects amounts above their restored limits. During development a balance change can invalidate a prior build’s checkpoint.

The reader validates versions 1–19 on a copy and gives them an empty `routes` array. Version 19 preserves the saved run ID and its floor changes. Versions 1–18 start with no active run. Version 18 and later keep the saved stash. Versions 1–17 receive an empty stash. Versions 1–15 accept compact stacks only. Version 16 and later accept individual IDs, rolls and identification in the [current item format](#individual-items). Exact slot positions and quantities survive, including gaps and stacks above a reduced limit.

Version 1 gains an empty return point. Players with version 1–3 saves in the yard, Toll Fork or watch vaults resume at Ashwick’s square with every bag slot intact. Retired map records, including loose drops and items stored in chests, stay in the original file. The current game cannot retrieve those items.

[WorldChanges](../game/world/world_changes.gd) keeps Ashwick’s surviving placement records. For version 4, it also validates and retires the gallery’s old `house_door` and `door` records while keeping the surviving doors and chest. The new timber and stone doors use their authored defaults.

The reader checks saved positions against the prior layout’s bounds. On a changed layout, a newly blocked player position sends the player to that map’s entrance. This is the square for Ashwick and the starting aisle for the Asset Map. A displaced stack or bag moves intact to the nearest free ground tile after other stacks have reserved their positions.

The [display chest](ashwick.md#asset-map) occupies (8, 12) and (9, 12). The historical relocation at (8, 12) applies to the Asset Map in versions 4–17 and Houses in versions 13–17. A player there resumes at the Asset Map aisle or the Houses street entrance. Drops move even on an unloaded map.

For versions 5 through 14, (−1, −15) became blocked when the reading table was added. The altar now occupies that tile. This is the only relocation in Ashwick for version 14. The book starts undiscovered and the church chest starts locked. Run `godot --headless --script res://tests/run.gd -- church_discovery` for [migration, key transfers and repeat restores](../tests/church_discovery_test.gd).

Version 13 stored the Houses street and Forest displays beside other parts of those maps. The reader moves the player and loose items with the street (44 tiles north) and the Forest rows (28 tiles east and 68 north). Door and light IDs stay the same. If new woodland or the smithy row covers a position, or a trail no longer reaches it, the player returns to the preview entrance and displaced drops move to free ground.

For versions 5 through 12, the extended [Asset Map](ashwick.md#asset-map) enemy row can also displace a player or drop at X = −18, −14 or 18 on Z = −11.

Versions 5 through 11 also allow relocation under the previously moved allies at Z = −7, enemies at Z = −11, bushes at Z = −19 and trees at Z = −24. Together these changes cover 24 positions for versions 10 and 11. Grass and roofs leave the ground open.

For versions 5 through 9, the shrine can also displace a player or drop at (−21, 20) on the Asset Map. The village proving tree at (14, 8) replaces a briar on an already blocked tile.

For versions 5 through 8, the abandoned cart can also displace a player or drop in Ashwick (X 4–6, Z 3–4) or on the Asset Map (X −17 to −15, Z 19–20).

Versions 5 through 7 also allow formerly open tiles now covered by the smithy, furniture in the southern houses, the open grave or the corresponding Asset Map exhibits. Version 5 includes the church wall at (11, 34) through (13, 34). `WorldChanges.can_relocate` lists the affected tiles, including those on inactive maps. All other blocked tiles fail validation.

Loading leaves the source file untouched. Before the next save in that folder, the [checkpoint store](#checkpoint-storage-and-recovery) protects the original with a `.keep` marker if it moved the player or a drop, or skipped retired map or door records. Removing player Holy resistance alone creates no marker. The new checkpoint uses version 25. The empty marker protects the source from cleanup. Keep it beside the original checkpoint.

**Yard fixture compatibility.** A test process that installs the historical catalog keeps its original locations and records. Versions 1 and 2 predate the yard keys, so that catalog upgrades locks before validating ground positions.

- A saved chest record takes precedence, including an empty, full or removed chest. The house key goes outside near the crossroads so the original slots stay intact.
- A prior drop at (1, −1) stays there. The migration marks the new authored chest key as removed and places a single loose copy nearby. Replacement keys use free outdoor tiles starting at (0, −1). If every designated fallback tile is occupied, the affected lock stays unlocked.
- A player saved inside the house can always leave. Migration unlocks its door if necessary and preserves an open or removed door.

Unknown maps, invalid return points and blocked arrivals outside the migration cases trigger [checkpoint recovery](#checkpoint-storage-and-recovery).

Run `godot --headless --script res://tests/run.gd -- ashwick_journey world_snapshot layered_world dungeon_travel` for [village migration](../tests/ashwick_journey_test.gd), [cross-process and rejection checks](../tests/world_snapshot_test.gd), [restoring both heights at the same X/Z](../tests/layered_world_test.gd) and [dungeon restart, migration and recovery](../tests/dungeon_travel_test.gd).

### Checkpoint storage and recovery

The [main scene](../game/main.gd) calls `game.request_save_and_exit()` from [Settings or desktop window close](settings-and-debug.md#save-and-exit). It accepts one request, pauses input and simulation and lets the current callback finish. The progress panel appears before synchronous file I/O. A failed write keeps the session open for retry or continued play.

The [checkpoint store](../game/world/checkpoint_store.gd) keeps one game in `user://saves`. A [map preview](world.md#map-previews) uses `user://previews/<SHA-256 of map ID>`. Display preferences use `user://settings.cfg`. For tests, set `game.saves.directory` and the HUD's `settings_path` to isolated paths before adding the scene to the tree. A custom settings path defaults to a separate directory with `.saves` appended.

1. **Write.** Manual saves through `game.saves.commit(manager)` and [autosaves](#expedition-autosaves) share the same writer. It verifies the bytes, gameplay data and standing tile in a new numbered `.pending` file before renaming it to `.save` in the same directory. A manual save can check unavailable terrain and models synchronously. An unusable arrival prevents publication. Saving during a region change still captures the last committed player tile.
2. **Retain.** Normally two verified generations remain. Cleanup rechecks the backup's data, location, region bounds, asset paths and modification times against the last successful load or save. It keeps older files when that check fails. It checks older snapshots without loading distant scenes. Before publishing after [migration](#upgrading-older-saves), recovery or a fresh start, the store marks skipped files with empty `.save.keep` or `.pending.keep` files. These markers protect the originals from future cleanup and never count as saves. Keep each marker beside its checkpoint.
3. **Resume.** `game.saves.resume(manager)` restores the newest file automatically if it is a usable published save. An interrupted or unusable file pauses play. Recovery tries published saves before pending files. Each candidate must pass a `check_only` restore with actual nearby terrain, collision, objects, navigation and player placement. On confirmation, `game.saves.recover(manager)` checks again. A failed recheck requires another scan. With no usable file, starting fresh requires explicit consent. Folder and read failures offer a retry.

The store detects changes to the list of checkpoint names between loading and saving. Use one game process per directory because there is no cross-process lock. After a failure, desktop players can confirm **Quit without saving** or choose **Save elsewhere…**. The latter creates a dedicated subfolder in the selected directory and publishes a verified first checkpoint there. The original checkpoints stay untouched.

[SaveLocation](../game/world/save_location.gd) remembers the new absolute path in a sibling file beside the default folder (`user://saves.location` or `user://previews/<hash>.location`). The main scene checks for changes to this reference before saving. If writing the reference fails, the game shows a warning and can reveal the verified copy. If the remembered folder is disconnected or empty on startup, reconnect it and choose **Retry**. Confirming **Use original folder…** instead follows the default folder's normal recovery flow. The game archives the reference as a `.previous` file only after the original session loads successfully.

Run `godot --headless --script res://tests/run.gd -- save_exit` for [restart, interrupted writes, storage failure, recovery and responsive UI checks](../tests/save_exit_test.gd). The suite simulates storage exhaustion and the iOS restriction on quitting. Physical device checks remain separate.

#### Expedition autosaves

After a successful church stair crossing or [run replacement](#replacing-a-dungeon-run), the manager clears its busy flag and emits `expedition_committed`. The main scene captures the arrival immediately. Starting, restoring, switching maps through the menu and canceling a trip never emit this signal.

Set `game.autosave_interval` on the main scene in gameplay seconds. The default is 120 and zero disables only periodic saves. Unpaused physics ticks count in Ashwick, its storage cellar and the linked run floors. A due save waits for any pending stair action, current write and nearby region preparation. A failed region load can still raise a [save warning](settings-and-debug.md#autosaves). An expedition capture resets the clock before the periodic check on the same tick.

`manager.capture_checkpoint()` copies the snapshot and the ready arrival's bounds, surfaces and asset paths on the main thread. A low-priority Godot `Thread` checks files and validates the detached data against map definitions off the scene tree. It builds no materials or views. The main thread joins the writer before exposing the new path or reporting a failure.

While `game.autosaving` is true, only the newest waiting capture is retained. It gets an attempt even if the previous write failed. **Save and Exit** supersedes the waiting capture, waits for the active write, then saves the paused session. Direct scene removal joins the writer and drains the last queued capture before releasing the store. See the [isolated checks](world-plan.md#checking-expedition-autosaves).

### World streaming

The game calls `manager.stream()` once per rendered frame during play. The active map's [RegionStream](../game/world/region_stream.gd) keeps terrain, models, interactive objects and navigation points near the player. The map retains its definition, placement data and fixed blockers. [World changes](#world-changes) survive these releases independently of [Save and Exit](#checkpoint-storage-and-recovery).

On each tile change the stream queries the region index. It handles one region at a time, loading the nearest missing region first. The distances below expand each region's rectangle on all sides. A wider release margin avoids repeatedly loading a region as the player turns back.

| Region contents | Begin loading within | Release beyond, if unused |
| --- | ---: | ---: |
| Up to 128 objects, props and raised scenes combined and up to 6,144 tiles across floors | 32 tiles | 36 tiles |
| Above either limit | 38 tiles | 40 tiles |

Godot's `ResourceLoader` reads terrain and model scenes on background threads. During play the manager polls requests and collects completed results. The main thread builds hidden views with collision disabled and prepares disconnected navigation points. The region becomes visible, pickable and connected at the same handoff. On departure, [active users](#regional-navigation) delay release. The stream cuts border links, hides the region and disables its collision before clearing the interior and [removing views](#removing-objects).

For [stair travel](#dungeon-travel), the manager requests the destination definition through Godot's threaded loader. Once it arrives, the main thread validates the layout and builds a map outside the scene tree. A second stream collects unique terrain and model paths across the visible arrival regions. It keeps at most 20 scene requests in flight and spaces out new requests to reduce spikes at high frame rates.

The stream builds views, picking shapes and a separate `AStar2D` graph in batches. The soft allowance is 60% of the previous frame interval, limited to 4.45–9.8 ms. It starts at the beginning of `manager.stream()`, so active-map work and layout construction count toward it. A single operation can overrun the allowance. Attaching the finished scene still takes main-thread time. Cancellation drops unsubmitted paths and drains outstanding definition and scene reads without installing them.

Reversing beyond the release margin discards unwanted reads or rolls back partial construction. A failed request logs a warning and can retry after two seconds while nearby. Replacing the map drops references to its scenes and consumes outstanding loader results without installing them. Final shutdown can wait for reads to finish. Use model paths in content data and release temporary `PackedScene` references after instantiation. An asset shared with another region stays in use.

[MapGround](../game/world/map_ground.gd) owns the [scenery bounds](graphics.md#streaming-horizon) and groups cutaway walls by their shared roof footprint. A wall can stream in before its roof. While the player is inside, every camera update checks which panels obstruct the view. Leaving the footprint or changing floors restores the panels and their picking layers. Retiring a view removes its cached bounds and wall membership, including during cancelled staging. The next map builds these caches from its own models.

Run `godot --headless --script res://tests/run.gd -- region_stream region_navigation surface_regions terrain layered_world world_rendering` for [travel, reversal, save, recovery and release checks](../tests/region_stream_test.gd), including [staged bridge cancellation and retirement](../tests/layered_world_test.gd) and [scenery bounds and cutaways](../tests/world_rendering_test.gd).

### Measuring repeated journeys

For [cellar travel](ashwick.md#storage-cellar), time both directions in a rendered game. Start inside the western cottage, [uncover the stairs](ashwick.md#western-cottage-lever) and select them. Repeat from the surface return tile (−10, 0) and the interior landing (0, −1) to measure travel without walking. Record the delay from input to `map_changed`, time waiting at the stairs and frame intervals through the next 200 ms. Compare with the [frame targets](graphics.md#frame-rate-targets) and check that departed scenes and unshared assets leave memory.

For the historical yard route, run the [opt-in benchmark](../tests/measure_journeys.gd) from the repository root after importing assets. The first command measures rendered play. The second accelerates loading, cleanup and save checks. Its frame intervals cannot establish FPS.

```sh
godot --rendering-method mobile --resolution 1280x720 --script res://tests/measure_journeys.gd -- 3
godot --headless --fixed-fps 60 --script res://tests/measure_journeys.gd -- 25
```

The last argument counts measured round trips (default 3). The script creates a disposable `user://journeys-…` folder for settings and saves and removes it on completion. It collects the chest key, moves it to the last bag slot, unlocks and empties the chest, then locks it again. It checks for 100 coins and the house key in the first two slots and the chest key in the last. The route follows the [east road](world.md#walk-the-east-road) between (−5, 9) and (75, 9). It saves at both ends, then repeatedly mounts the main scene from each of the last two checkpoints.

Read the `JOURNEY` JSON lines by stage. Exclude lap 0 from timings. It includes the warm-up and terrain request audits. Compare memory and live counts at the same endpoint across laps and after each teardown. Walk intervals include waiting between frames. Godot's sampled process and physics peaks are separate observations and can overlap. Check [frame deadlines](graphics.md#frame-rate-targets) separately from checkpoint publication and full scene mounting. A nonzero exit indicates a failed check or invalid argument. Inspect the measurements for growth and missed deadlines even when the script succeeds.

The untimed terrain audit includes every raised scene. Settled commits should request no terrain. A west resume requests only the yard. An east resume requests the three road pieces and `bridge.glb`. At the west endpoint the bridge must leave Godot's resource cache.

#### Windows reference run

These historical #16.8 timings and counts predate the bridge, vaults, ground items, keyed locks and checkpoint versions 2 and 3. They cover the earlier surface route with coins alone. Rerun the benchmark for the current route and measure [dungeon travel](#dungeon-travel) separately.

Godot 4.8 Mobile Vulkan, Ryzen 7 9800X3D, RTX 5070 Ti, 1280 × 720, 160 Hz display and 60 Hz physics. The ranges below compare individual legs.

| Mode | Trips | Frames | p99 | Worst frame | Missed 60 / 120 FPS deadlines |
| --- | ---: | ---: | ---: | ---: | ---: |
| VSync | 3 | 14,226 | 10.397–16.982 ms | 21.790 ms | 143 / 7,500 |
| Uncapped, VSync off | 1 | 40,273 | 2.344–2.581 ms | 7.321 ms | 0 / 0 |

VSync missed both stability targets. A shorter control run also missed both, and the cause remains unknown. The uncapped sample cleared both interval targets. Display pacing on macOS and iPhone remains unverified.

Across three VSync trips and 25 accelerated trips, Godot allocator usage varied by less than 3 KiB at each endpoint. Scene nodes held at 297 west, 188 east and one after teardown, with zero orphans. For 1,000-byte checkpoints the VSync median commit and mount times were 8.657 and 45.973 ms west, 8.189 and 25.438 ms east. Settled saves requested no terrain. Resume requested only the yard west or the three road regions east.

**Before expanding the world**, profile authored placement validation again. In a separate instrumented headless run, adding 1,024 unseen yard chests raised east commit times from 6.2–9.6 ms to 15.1–21.9 ms. No distant chest or yard scene was instantiated during those saves or east resumes. Processing distant metadata still costs time.

## Shared interactions

The [yard interactions](interactions.md#test-yard) use one `WorldSimulation` for the target registry, shared `GridGraph` and fixed-step clock. Each actor has an `InteractionController` for its pending command and a `GridWalk` for route progress. Advance the world once per physics tick so adding another actor leaves door and lid timing unchanged.

A `WorldPick` retains the location, primary target and context candidates for a gesture. The menu rechecks available actions and keeps the original location for **Walk here**. For an object action, pass the target and location from the same pick to `actor.interact(target, action, pick.location)`. The controller rechecks target identity, action and approach on arrival and reports the result through `resolved`.

Movement accepts a pick on any loaded floor in the current instance. An action requires a valid approach on the target's layer. An actor under the bridge can select a bag on the deck and walk up to it. Sharing X/Z grants no access. A stale or foreign pick leaves the pending command intact. A local tap whose target disappeared before release replaces the old command and reports **Action unavailable** once. Direct calls without a location require a registered target. See the [location tests](../tests/world_location_test.gd).

While approaching, the controller listens for `actions_changed` on its pending target. If the chosen action disappears even briefly between simulation ticks, the controller rejects it on the next tick. Locking and immediately unlocking a chest cancels a pending **Open**. A pending **Examine** stays valid because the chest offers it in both states.

To add an interactive object, extend [Interactable](../game/world/interactable.gd) or its [ItemContainer subclass](#external-containers) for objects with inventory. Supply `actions()`, `action_cells()` and `perform()`, which returns a result with success and an optional message. The first action is the default unless overridden. Emit `actions_changed` when choices change and `changed` to update the view. Register the object with the world and place its [view](graphics.md#interactive-models) in the scene. Only objects that control passage need gate logic.

### Object footprints

An omitted or empty footprint uses one tile. Set `solid = true` before registration to block it. For an [irregular footprint](grid-and-occupancy.md#irregular-footprints), pass a dictionary of local offsets to `super()`. Use `true` for a blocker and `false` for a passable tile. Omitted offsets are holes. For example, an arch with an **Examine** action can offer an approach in front of either pillar.

The [waypoint preview](../game/world/waypoint.gd) uses nine passable cells. The ground remains the default pick. Only the context menu offers **Activate** or **Deactivate**. The [view](../game/world/village/waypoint_view.gd) owns the light and particles for the duration of activation. The preview has no travel link or save record. A new map instance always starts dormant.

```gdscript
const ARCH: Dictionary[Vector2i, bool] = {
    Vector2i(-2, 0): true, Vector2i(-1, 0): false, Vector2i.ZERO: false,
    Vector2i(1, 0): false, Vector2i(2, 0): true,
}

func _init(anchor: Vector2i, axis: Vector2i) -> void:
    super(anchor, axis, "Arch", ARCH)

func action_cells(_action: StringName) -> Array[Vector2i]:
    return world_cells([Vector2i(-2, 1), Vector2i(2, 1)])
```

Local `Vector2i.DOWN` faces forward. Use `world_cell()` or `world_cells()` to rotate approach offsets with the shape. The anchor and every covered tile must be inside the map. A noncardinal facing or out-of-bounds placement sets `world.placement_error` and leaves the entire object unregistered. An off-map approach still allows another reachable approach.

Placements are fixed for the object's lifetime. The world indexes one target across all its tiles and retains the original cells for [removal](#removing-objects). Override `extra_context_cells()` to offer actions on additional world tiles without occupying them, as the house door does. Actor occupancy is separate.

### Actor lifetime

The world owns each controller returned by `world.add_actor(start)`. Call `world.remove_actor(actor)` when the actor leaves. Dropping a local reference leaves the actor registered. Use `world.has_actor(actor)` to check membership.

Removal immediately releases the actor's tile and any step in progress, cancels pending commands without a result and emits `removed` once. Chest access ends without closing the lid or changing either inventory. A removed controller rejects new commands. Repeated removal and removal from the wrong world have no effect.

Actors advance in registration order. During a tick, callbacks can remove actors before their turn. New actors start on the next tick.

### Actor occupancy

Each world has an [occupancy index](../game/world/actor_occupancy.gd) for [actors and their reserved steps](grid-and-occupancy.md#actors-sharing-a-map). `world.add_actor(start)` returns `null` if an actor already holds that tile. Use `world.add_actor(start, true)` only for intentional overlap. The index counts each occupant so one actor leaving cannot clear another's reservation.

Door clearance reads the tile count directly. Each walker excludes its own footprint from route searches and checks the next step before moving. Setting `actor.walk.block_actors = false` bypasses actor blocking for that walker alone. Movement leaves the shared navigation graph and its cached terrain regions intact.

### Route searches

The [navigation graph](../game/world/grid_graph.gd) checks Godot's shortest path against the current restrictions. A lock or door leaf off that path costs no per-neighbor filtering. When the path crosses a blocked link, a search from both sides can find a detour or identify a disconnected region. Walkers share complete regions and confirmed detours across blocked links. Routes that approach a lock use separate reachability results. A projected door swing or the position needed to operate a door applies only to the current query. Changes to locks, leaves or occupied floor invalidate these results.

For a [blocked destination](navigation.md#destinations-and-actions), the walker probes nearby tiles on the requested floor first. If necessary it maps reachable cells once, accounting for reservations and projected edge-door swings even for a lone walker. These temporary results stay local to the command. The same search supplies candidates on other floors if the requested floor is unreachable. Ties use legal walking distance, including any part of a step already taken. These fallback routes keep avoiding locks when they change.

### Changes during a walk

Setting `door.locked` uses the same checks as **Lock** and **Unlock**. A successful change updates navigation, available actions and the view once each. Repeated or rejected assignments leave the door unchanged. Direct assignments and `door.perform(&"Unlock")` supply no inventory, so [keyed locks](#keys-and-locks) reject them.

Opening or closing an unlocked stone door leaves routes intact. Walkers still check each step and wait for the swing to finish. Locks, swinging house doors and obstacle removals can block a route or reveal a shortcut.

At the next tile center, each walker checks whether a route through a changed tile or region to any of its current goals could fit within the remaining walk. It uses the shortest eight-direction distance to the changed area without obstacles, allowing for a diagonal that cuts the changed corner. This conservative check can trigger an extra search nearby. Distant changes outside that distance require no search. The graph remembers the last 64 changes. A walker that missed more than 64 replans once at the next center.

An actor blocking the unlocked route cannot redirect a command to an unrelated lock. If a door swing forces a new route while a distant destination is occupied, the walker can keep approaching along a valid terrain route. It still checks each step for other actors before moving.

### Route line

The [Route line setting](settings-and-debug.md#display-switches) shows the remaining walk. Hiding it preserves the destination marker and the cached mesh. Both indicators disappear on arrival.

[`GridWalk`](../game/world/grid_walk.gd) increments `route_revision` when it replaces, shortens or clears a plan. Ordinary steps only advance the cursor. The [route view](../game/world/route_line.gd) checks the walker and ground instance IDs alongside the revision. It rebuilds the ribbon from [terrain heights](graphics.md#terrain) when the ground or planned steps change.

During movement, the view updates the leading edge at the player's interpolated position. The [vertex shader](../game/world/route_line.gdshader) collapses completed sections onto that edge. CPU work per movement update stays constant. Building the mesh and processing its vertices still scale with route length.

### Removing objects

Use `world.remove_target(target)` for permanent removal. The world drops empty tile entries and the map releases its references to the object. A pending action reports the removal on the next tick and the actor finishes any step underway. For an authored chest or door, `manager.changes.remove(scope, id)` also works while unloaded. Get the scope from `WorldChanges.scope(definition, instance_id)`. During [dungeon travel](#dungeon-travel), the staged map tracks removals through activation. Removing a chest clears its target, view and blocker even before it enters the scene tree. Canceling the trip preserves that removal.

Dungeon stairs set `removable = false`. Both public removal methods preserve them, even if a caller supplies another placement kind. They still unload with their region and return with the same link when it loads again.

Region unloading disconnects the permanent removal handler before unregistering each target. Real lock and contents changes during construction still reach the store. Once retirement starts, edits through old references no longer change saved state.

Walkers release their route and its door reference on arrival, including when the actor starts in range. During a [stop at a lock](navigation.md#doorways), the walker listens for the door's `removed` signal until arrival or a new command. Removing the door clears the feedback reference immediately and leaves the planned stop in place.

The [navigation graph](../game/world/grid_graph.gd) omits fixed obstacles and disables the AStar2D points under removable solids. [WorldSimulation](../game/world/world_simulation.gd) counts overlapping solids. Removing the last one restores the floor and any legal diagonals. Removing a door restores local connections while respecting walls and other gates. Walkers keep the same graph and recheck a changed route at a tile center.

The [active map's stream](#world-streaming) adds up to 16 objects, props or raised scenes per frame. Each of up to 32 release iterations retires one raised scene or up to one target and one view. Both loops check a 1.25 ms budget between iterations. Navigation shares one budget across all floors, up to 192 tiles per frame on entry or 384 on release. Border links and the native visibility and collision changes still happen together. The destination stream uses the same construction code in batches of up to 16 objects or 96 tiles within its shared allowance.

Keep the same batching approach when adding dynamic spawning. Repeat the 1,024-chest stress test while the player moves and measure creation and removal separately.

In the Windows 160 Hz VSync trial at 1280 × 720, loading took 89 frames and release took 45. The longest frame during either operation was 7.79 ms. With a 60 FPS cap, the yard was ready at least 31.67 tiles away, though some frames exceeded 16.67 ms. Uncapped trials also had slow frames outside streaming, including one 64.1 ms interval of unknown cause. Mac and iPhone performance remain unverified.

## Item storage

To add an item, create an [item definition](../game/items/item_definition.gd) resource like [coins.tres](../game/items/coins.tres), preload it in the [catalog](../game/items/catalog.gd) and add it once to `DEFINITIONS`. The catalog checks for blank and duplicate IDs before building its read-only lookup. An invalid catalog stops startup before checkpoint scanning and offers **Retry**. Existing saves stay untouched.

Keep the item ID stable across releases. The resource holds the name, description, icon texture, stack limit and `ground_model` path. Keeping a path lets the region release the scene while the player carries the item. A limit of one gives each item its own slot.

The player bag and external containers share definitions. The internal `Inventory` type stores their contents. The player-facing [Inventory window](platforms-and-ui.md#bag-and-inventory) displays worn equipment. Each [Inventory](../game/items/inventory.gd) owns its capacity and slot contents. Transfers report the quantity moved and notify observers after both sides agree.

**Take All** processes every occupied slot in the active container and moves as much as fits in the bag before notifying listeners. Each affected inventory emits `changed` once before the command returns. If nothing moves, neither inventory emits a signal.

Lowering a stack limit preserves existing quantities. A stack at or above the new limit can still supply items but accepts no more. Automatic placement skips it and uses other available slots. Only chests without a saved record need to fit their starting stock. Saved slots, including an empty chest, and permanent removals take precedence.

### Individual items

**Author a variant.** Give each variant a stable catalog ID and set `individual` on its [definition](../game/items/item_definition.gd). Set `damage` to an inclusive `Vector2i` range, `armor` to a nonnegative integer, `attack_speed` to a positive number of attacks per second and `requirements` to a dictionary of attribute IDs and positive integer minimums. The [Iron sword](../game/items/iron_sword.tres) has 12–20 damage, 0 armor, 1 attack per second and a 25 Strength requirement. Changing a copy’s level leaves these values alone.

Use an [item property](../game/items/item_property.gd) resource for the optional `inherent_property` and each entry in `magical_properties`. Give the property a stable `StringName` ID. Its `tiers` map tier IDs to inclusive positive integer ranges. For example, the sword’s `strength` property allows `minor` values of 1–3 and `greater` values of 4–6. Use equal endpoints for a fixed value.

- Choose one [property target](item-generation.md#fixed-property-targets). Set `stats` to distinct IDs that each receive the rolled amount. Supported targets are attributes, `PLAYER_SECONDARY`, internal `item_quantity`, `damage_percent`, `single_target_damage_percent` and `area_damage_percent`.
- For a scoped grant, leave `stats` empty and set either `ability` to an ability ID or `family` to a creature family ID.
- For a requirement reduction, leave `stats` empty and set `reduces_requirement` to an attribute the base requires. A roll of 5 lowers a 25 Strength minimum to 20. A +5 Strength grant leaves that minimum at 25. [Qualification](attributes.md#requirements) excludes the item’s own grant.
- For each Unique, map its ID in `unique_properties` to a nonempty `PackedStringArray` of required magical property IDs from the pool. The copy must have exactly that set. The six-property limit applies only to ordinary items.

`Inventory.snapshot()` preserves every slot. An empty slot is `null`. An ordinary stack uses `[item_id, quantity]` with a positive integer count, including legacy stacks above the current limit. Keys always have quantity one. A definition marked `individual` requires `[item_id, 1, details]`. Both forms use the definition’s `StringName` ID. The details dictionary contains only these fields.

| Field | Accepted value |
| --- | --- |
| `instance_id` | A nonblank `StringName` reserved once by the source for this copy |
| `level` | A positive integer kept internal |
| `identified` | A boolean recording whether the player knows the rolls |
| `inherent` | One roll dictionary matching the inherent property, or `{}` when the variant has none |
| `magical` | An array of roll dictionaries with distinct property IDs, even across tiers |
| `unique_id` | Optional nonblank `StringName` from the definition’s `unique_properties` |

A roll contains exactly `id` and `tier` as `StringName` values and `value` as an integer within the tier. For example, `{"id": &"strength", "tier": &"minor", "value": 2}` records one roll. Unknown IDs, missing rolls, penalties and extra fields invalidate the copy.

`ItemDefinition.resolve(details)` returns `null` on failure. On success it returns fresh `bonuses`, `requirements`, `ability_ranks` and `family_damage` dictionaries on an `Effects` object. Requirement reductions stop at zero. Each elemental resistance is limited to [30 points per copy](item-generation.md#property-tiers), including inherent and Unique effects. Saves keep the rolls and omit the calculated totals.

The [two fixed copies](../game/items/sword_samples.gd) share the catalog’s [iron sword definition](../game/items/iron_sword.tres). To inspect both in an isolated inventory, supply the resolved data once for each ID.

```gdscript
const Inventory := preload("res://game/items/inventory.gd")
const Samples := preload("res://game/items/sword_samples.gd")

func inspect_swords() -> void:
    var bag := Inventory.new(3)
    bag.add_instance(Samples.IRON_SWORD.id, Samples.KNOWN)
    bag.add_instance(Samples.IRON_SWORD.id, Samples.UNIDENTIFIED)
    bag.transfer_to(0, bag, 2)
    print(bag.instance_at(2), bag.instance_at(1))
```

The owning inventory keeps the ID with the copy across moves and restores. `item_at()`, `quantity_at()` and `definition_at()` work for both forms. `instance_at()` returns detached simulation details, including hidden rolls, or `{}` for a stack, empty slot or invalid index. Editing input values, inspection results or snapshots leaves live items unchanged.

`restore()` checks the whole array before replacing any slot. Wrong capacity, unknown or blank individual base IDs, malformed fields, invalid counts and repeated instance IDs fail without notifications. A destination refuses a second copy of an ID it holds, even if the rolls differ. Drags target one empty slot. Automatic transfers and **Take All** find the first empty slot for each individual. If none fits, the source retains that copy. [Checkpoint validation](#player-and-world-snapshots) checks ownership across inventories.

Use `ItemDefinition.inventory_text()` and `rarity()` for the text and Theme color in Bag, Inventory and external containers, and `display_name()` for ground titles. These methods apply [identification rules](item-generation.md#names-and-identification) before displaying a name or properties. The quantity-only `add()`, a placement’s `starting_items` and an authored ground `item_id` cannot supply an individual’s identity and refuse those definitions.

On a fresh Ashwick start, `WorldManager.start()` calls `_starting_loot()` to place the [smithy gear](../game/world/village/smithy_gear.gd) with `world.spawn_loot()`. Each of the eight copies has a stable, distinct ID. Map changes, resume and recovery from an existing checkpoint use the saved owners. An emptied bag stays gone.

The [sword preview](../game/items/sword_preview.tscn) inherits the main scene and uses `user://sword_preview.cfg` and `user://sword_preview.cfg.saves` by default. Its [fresh start](../game/items/sword_preview.gd) overrides `_starting_loot()` to place its [two swords](items-and-loot.md#try-the-two-swords) instead of the smithy gear.

**Development saves.** The checkpoint envelope remains at version 25. The reader rejects earlier individual records with a flat `properties` dictionary, even in unloaded storage. There is no migration for those records. If [recovery](#checkpoint-storage-and-recovery) finds no compatible checkpoint, start a fresh preview.

Run the [slot and codec checks](../tests/item_instances_test.gd) and [transfer, presentation and restart checks](../tests/sword_persistence_test.gd) alongside the related suites.

```sh
godot --headless --script res://tests/run.gd -- item_instances sword_persistence inventory inventory_view keys chest ground_items ground_item_labels ground_item_view world_changes world_snapshot save_exit
```

### Keys and locks

Mark an [item definition](../game/items/item_definition.gd) with `is_key` and register its stable ID. A key occupies one slot per copy. Restore rejects quantities other than one for keys in personal inventory, chests and ground slots.

On a [MapPlacement](../game/world/map_placement.gd) for a chest or door, set `required_key` to that ID and `starts_locked` to the initial state. An empty ID permits keyless operation. The [yard](../tests/fixtures/test_yard_layout.tres) uses `chest_key` for `courtyard_chest` and `house_key` for `house_door`. Chest stock fills `starting_coins` first, then adds one copy of each entry in `starting_items`. Validation checks coin-only capacity arithmetically and uses inventory stacking for mixed stock.

Submit **Unlock** or **Lock** through `actor.interact`. After rechecking the target and approach, the controller calls `perform_for(action, inventory)` with the acting character's current bag. The target checks `has_item(required_key.id)` without consuming the key. Unlocking grants neither an automatic **Open** nor chest access. A closed door needs a saved record whenever its lock state differs from `starts_locked`, including a closed, unlocked house door.

Run `godot --headless --script res://tests/run.gd -- keys` for [access checks, the yard route, stock validation and migration](../tests/keys_test.gd).

### Ground items

For an authored stack pickup, use `MapPlacement.Kind.GROUND_ITEM` with a catalog `item_id`, a tile and an optional within-tile `offset`. This kind retains the original rope's saved value **8**. The yard's `house_rope` and `courtyard_chest_key` use the same placement rules.

[GroundItem](../game/world/ground_item.gd) extends [ItemContainer](#external-containers). A single slot offers **Take** and **Examine**. A bag offers **Open** and **Examine** and retains eight slots even when only one stack remains. Each action requires the item's tile and layer at rest. The controller resolves **Take** against the actor's current inventory. A partial transfer updates the pile in place.

Call `items.drop(index)` on the player's [ItemSession](../game/items/item_session.gd) for a whole stack or individual item. `Inventory.drop_stack` detaches the source before publishing the ground item and restores the original slot on failure. The actor supplies the last committed location. The placement callback receives the complete slot. Legacy two-argument callbacks accept compact stacks only.

To create a bag, pass the active world's location and up to eight inventory slots to [WorldSimulation](../game/world/world_simulation.gd).

```gdscript
var loot := world.spawn_loot(actor.location, [[&"coins", 7], [&"rope", 1]])
```

The call returns the registered bag or `null` on failure. The caller retains responsibility for the source items. Both paths try the origin first, then search open links in order of walking distance, counting diagonal lengths. The search stays on one loaded floor, skips stone thresholds and ignores actor occupancy.

The map records a new, nonempty `ground_spawned` target once. It ignores repeated notifications and targets that have left the simulation. Reloading a region rebuilds views from retained slots. The definition supplies the model path and `ground_transform`. For long items, `ground_span` gives the two endpoints along the model’s local Y axis so the blade can follow uneven terrain. The saved slot holds no model or scene reference.

Run `godot --headless --script res://tests/run.gd -- ground_items ground_item_view` for [placement, transfers and persistence](../tests/ground_items_test.gd) and [picking and input](../tests/ground_item_view_test.gd).

### External containers

Extend [ItemContainer](../game/world/item_container.gd) and pass the tile, facing, title, slot count and access action to `super()`. A positive slot count creates a local `contents` inventory. Supply an optional close action if dismissing the window should also operate the object. An optional [footprint](#object-footprints) follows the close action. Pass `&""` for a container without a close action.

By default, a successful access action starts a session. Override `grants_access(action)` to accept additional actions. The [chest](../game/world/chest.gd) uses **Search** for continued access, also accepts **Open** and shuts its lid on **Close**. The [yard layout](../tests/fixtures/test_yard_layout.tres) sets the starting coin count.

[ItemSession](../game/items/item_session.gd) checks that the container is registered and its access action is available and in reach before granting access and before each transfer. Emit `actions_changed` to trigger an immediate recheck. Removing the actor or container ends access.

When the active container changes, the session emits `container_changed`. The [inventory UI](../game/ui/inventory_view.gd) reuses one panel for the container's `title` and the session's `active_storage`, cancels unfinished gestures and submits transfers through the session. All containers share one [saved window position](settings-and-debug.md#window-positions).

### Personal stash

`manager.session.items.stash` belongs to the character. Set its starting capacity with the `stash_slots` argument to `ItemSession.new(actor, stash_slots)`. The default is [`Stash.SLOTS`](../game/world/stash.gd), currently 16. Version 18 and later require an array matching the session’s capacity. Changing this default can require a fresh development profile. [23.2](../plan/023-personal-stash/step-2.md) will support different earned capacities within the same build.

Ashwick’s [`personal_stash`](ashwick.md#personal-stash) placement uses `MapPlacement.Kind.STASH`. It owns no slots and writes no world record. A successful **Open** from either front tile resolves `items.active_storage` to `items.stash`. Use `items.transfer(items.bag, index, items.stash)` to deposit, reverse the inventories to withdraw, or call `items.take_all()`. Each command rechecks access. The character keeps both inventories when the chest unloads. `ItemSession` counts each user once on the physical chest when granting or releasing access. The lid stays open until the last user leaves. The count and lid pose are transient. Each new residency starts with a closed chest.

The Asset Map and Houses use `STASH_PREVIEW`. Each display owns local slots saved by map and placement ID in `WorldChanges`. Only the active display’s slots and the backpack are available there.

Run `godot --headless --script res://tests/run.gd -- personal_stash inventory inventory_view chest ground_items ashwick_journey world_snapshot save_exit` for [access, transfers, preview isolation, migration and restart checks](../tests/personal_stash_test.gd).

## Integrating an internal module

Give each module the information and Godot facilities it needs. Graphics can configure the viewport and environment directly, share resources and budget lights across the scene. Gameplay code should not check which graphics options are active.

Use the smallest interface that preserves ownership. For example, a loot table chooses the contents of a bag, the loot system places it, and inventory validates transfers from it. A new loot table should require no changes to inventory or pathfinding.

### Internal UI plugins

1. Create a scene with a `VBoxContainer` root whose script extends [UIPlugin](../game/ui/ui_plugin.gd). Give it a unique, readable name and add its `PackedScene` to `HUD.plugins` in [hud.tscn](../game/ui/hud.tscn). The [HUD](../game/ui/hud.gd) mounts scenes in array order and skips empty entries.
2. Choose one `placement`. `Placement.SETTINGS` creates a scrollable tab following **General** in the native `TabContainer`. Give the scene a translatable `title`. The root name identifies the page and provides a fallback title. The HUD owns the fixed title bar and Save and Exit button. `Placement.SIDEBAR` puts the plugin's own button and action in the scrolling left strip between Character and Settings. The strip blocks world clicks, taps and wheel input even in gaps and hides while a modal is open.
3. Use `configure(preferences)` after mounting to bind native controls with the [project Theme](platforms-and-ui.md#shared-ui-theme). [Preferences](../game/ui/preferences.gd) shares the HUD's settings file. Use `bind_switch()` for display switches and `bind_slider()` with [SettingsSlider](../game/ui/settings_slider.gd) for numeric values. The label defaults to `%`. Pass `" px"` for pixel widths. A touch swipe can cancel a preview before the value is saved.
4. For map visuals, implement `map_displayed(ground, outdoors)`. The first regions are already in the scene tree. Configure their models once and listen to `ground.model_attached` for later arrivals. Parent map effects to the current ground and release references when the map changes. Follow [world streaming](#world-streaming) for region ownership.

The [Graphics scene](../game/graphics/graphics.tscn) uses the Settings placement. Its [preferences](settings-and-debug.md#graphics) live under `display` in `user://settings.cfg`, including `pixel_textures` and the opaque RGB `shadow_color`. Cel shading stores its switch, percentage and pixel width separately as `cel_shading`, `cel_intensity` and `outline_thickness`. Game checkpoints contain none of these options.
