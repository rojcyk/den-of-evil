# Entities and capabilities

An entity's category tells us what it is. Its capabilities determine what it can do and what can happen to it. Its current state determines which actions are available now. A locked chest can store items, take damage and offer **Examine** even while **Open** is unavailable.

These are design rules. The examples illustrate possible content. The [Ashwick guide](ashwick.md) describes the playable village.

## Five entity categories

| Category | What belongs here | Capabilities |
| --- | --- | --- |
| Player | The character the player controls | Move, fight, carry and equip items, use abilities, trade and pursue quests. |
| NPC | Any other character or creature, including villagers, enemies and wildlife | Move, fight, use abilities, trade and offer quests as circumstances allow. |
| World Object | Doors, chests, chairs, beds, fireplaces and levers | Define actions individually. A chair offers a seat, a chest holds items and a door controls passage. Any of them can be made destructible. |
| Scenery | Trees, rocks, walls and vegetation | Can block movement. Choose which features merit a name, a short description and **Examine**. |
| Item | Anything the player can pick up and store in an inventory | [Item functions](items-and-loot.md#item-functions) can overlap. A ring can grant a passive and also be a quest item. |

Keep [collision and footprints](grid-and-occupancy.md) independent of actions. A decorative rock can block a tile without offering any action. A dropped key remains an item on a walkable tile.

## Identity and classification

Give each reusable definition a stable ID. Characters, world objects and items have display names and short descriptions. Instances can share the same text. An individual placement or a change in state can supply a more specific description. [Examine](interactions.md#examine-and-discoveries) can also reveal something new.

**In the current build**, the [shared definition](../game/entity_definition.gd) lists all five categories. Items report `ITEM`, chests report `WORLD_OBJECT` and examinable scenery reports `SCENERY`. Unnamed scenery can block its whole footprint without creating an interaction target.

A **definition ID** identifies reusable content such as `iron_bound_chest`. A **placement ID** identifies one copy on a map, such as `stores_chest` in the [storage cellar](ashwick.md#storage-cellar). Chests can [share a definition](architecture.md#chest-definitions-and-placements) while keeping separate names, descriptions, locks and contents.

**Examine** shows the description when the chest is closed and unlocked. A locked chest reports the required key or that it is locked. An open chest reports whether anything remains inside.

Use the classifications relevant to each entity.

- **[Creature family](monsters.md#families)** supports targeting and damage rules. Families include Human, Undead, Demon, Beast, Construct and Spirit.
- **[Variant, level and rank](monsters.md#variants-levels-and-ranks)** distinguish what the monster does, its progression and the kind of encounter.
- **World object type** identifies a door, container, seat, bed, fireplace or other fixture.
- **Equipment type and item functions** describe what a character can wear, wield or do with an item.

The attacks and abilities assigned to an NPC determine whether it fights up close or at range. There is no separate combat role classification.

There is **no gameplay material system**. Assign [defenses](combat.md#armor-and-resistances), immunities and passives directly. Calling a chest wooden gives it no automatic weakness to fire. Two identical-looking chests can have different defenses.

## Make one scenery placement examinable

Assign a [SceneryDefinition](../game/world/scenery_definition.gd) Resource to `scenery_definition` on a `MapPlacement.Kind.SCENERY` placement. Supply a stable `id`, a `name` and a short `description`. All three must be nonblank. Multiple placements can share the same Resource. A map rejects distinct scenery definitions with the same ID. Leave the field empty on copies that should have no action.

By default, the player selects the footprint tiles. To make part of the model selectable above ground, set `pick_base` to a `CylinderShape3D` centred on the footprint and extending up from ground level. The [Trailside birch definition](../game/world/village/trailside_birch.tres) covers the lower trunk so players can still select the path and loot under the canopy. The movement blocker stays the same.

See `_planting()` in the [Ashwick layout](../game/world/village/ashwick_layout.gd) for the [playable example](interactions.md#trailside-birch). The region releases the view and interaction target on unload. Returning creates a fresh target for the same placement. Examining the birch leaves no save record.

For a one-time find, assign a [KeyDiscovery](../game/world/key_discovery.gd) to the placement’s `key_discovery`. Give it a stable `id`, a catalog `key_id` marked as a key, and both `found` and `no_room` messages. In `_church()`, the [torn binding](../game/world/village/torn_binding.tres) grants the key once. Later readings use the [prayer book’s description](../game/world/village/prayer_book.tres).

## NPCs and relationships

See [Section 14](npcs-and-quests.md) for relationships, service eligibility and the consequences of provocation and death.

Villagers and enemies use the same rules for movement, [attributes](attributes.md), health, defenses, active abilities and [passives](combat.md#passives-and-effects). A villager can walk around from time to time and fight if attacked. **Every NPC is killable**, including merchants and quest givers.

**NPCs have no inventory or equipment slots.** An artist can give a guard a shield. The guard's definition supplies one armor value and any ability to block. Author trade offers and [loot](item-generation.md) separately. A merchant can sell a sword without carrying or wielding one.

An NPC's relationship to the player can change between **ally**, **neutral** and **enemy**. A neutral creature can leave the player alone until provoked. An ally can become hostile without changing its identity, appearance or family.

For a deliberate direct attack, [select Attack first](controls-and-camera.md#planned-villager-controls) and then target the non-hostile villager. Choosing an enemy normally starts a repeating attack. Allies and bystanders caught in an attack's path or area can also be hurt. A change of relationship never grants protection from [collateral damage](combat.md#collateral-damage).

Any NPC can trade or offer quests. The current relationship, quest progress and the NPC's circumstances determine whether those actions are available. A good relationship can unlock a quest or lesson. Keep exact reputation private. Recheck availability when the [interaction resolves](interactions.md#from-selection-to-execution). For example, cancel a pending trade if the trader becomes hostile during the approach.

## Health and lifecycle

Check separately whether an ability can select a target, whether the attacker can attack it, whether it can take damage and what happens at zero health. An examinable object need not accept attacks. [Damage immunity](combat.md#immunities) grants 90% resistance to a type. Whether a target can be damaged at all is a separate rule.

Characters and destructible objects have hit points (HP). An entity that never takes damage needs no HP. Use the states that apply to the individual entity.

| Entity | Possible states |
| --- | --- |
| Character | Alive, wounded, dead, corpse, removed |
| World object | Intact, damaged, destroyed, remains, removed |

Death or destruction can leave a body, debris or [surviving loot](interactions.md#breaking-doors-and-chests). Removing the entity is a separate step. Unloading its region does none of these things.

[Player death](dungeon.md#death-and-the-grave) closes a run only when it occurs in that dungeon. The player returns to Ashwick with equipped gear intact. [Regenerating the dungeon](dungeon.md#resets-and-farming) leaves village NPCs and their relationships unchanged.

## What survives a return

Follow the [world changes](architecture.md#world-changes) and [Save and Exit](world-plan.md#save-and-exit) rules. Keep shared definitions unchanged. Track lasting changes against the individual entity. For an authored placement use its map and placement ID, with the dungeon instance key where applicable. A moving NPC keeps its identity when it crosses a region boundary.

Restore the player and affected entities together, including changed health, relationships, player equipment, lasting passives, discoveries, deaths and destruction. Restore the outcome of an action exactly once. Reloading must never grant a discovered key again, apply an equipment bonus twice or reroll what survived a broken chest.

Quest items can be lost when a [chest breaks](interactions.md#breaking-doors-and-chests). Named villagers stay dead for that character. An unfinished [quest that requires the dead NPC](npcs-and-quests.md#149-death-of-a-quest-npc) fails permanently. A clue from an optional informant does not make that NPC required. See [passive lifetimes](combat.md#passives-and-effects) for timed effects.
