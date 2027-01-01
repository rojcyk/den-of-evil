# 30.2 · Detect, pursue and fight with shared NPC actions

[30 · NPCs, destruction and encounters](index.md)

**Depends on** — [25.2](../025-villagers/step-2.md), [28.2](../028-light-and-madness/step-2.md), [29.8](../029-combat/step-8.md), [30.1](step-1.md)

## Implementation

Bind a persistent NPC to a definition with family, variant, level, rank, one armor value, defenses, buildup threshold, attacks and passives. Apply family defaults once. Keep NPC gear visual. Use the existing [unarmed skeleton](../../game/characters/skeleton_unarmed.glb) with empty hands and the [archer](../../game/characters/skeleton_archer.glb) to prove different attacks. Supply readable movement, preparation and impact using the character workflow. Do not rely on the current rest poses as finished animations.

Exercise idle, wander or patrol, pursuit, repositioning, attack and return through the existing navigation and 29.3–29.8 actions. Check relationship, radius, clear sight and actual gameplay light. Keep one player target. Refresh its last known position while visible. On loss, follow that position until memory expires, then return home wounded. Feed the individual hostility result from 30.1 into the existing enemy behavior. Losing sight can end pursuit without changing the lasting relationship. Keep temporary restrictions separate from death.

Save origin, last known position, current behavior, target, remaining memory, rolled values, HP and actions by identity. Test in the isolated scenario and record its launch path.

## Acceptance checks

- Lighting a carried source can expose the player at a distance where darkness conceals them. A closed door hides them. Camera, renderer and sound settings change nothing. Another monster outside detection receives no automatic alert.
- Pursue beyond the starting radius while sight holds. Break contact and change direction unseen. Reacquire before timeout, then repeat with expiry. Return without fleeing or refilling HP. Only natural regeneration continues. A dead companion stays dead.
- The archer repositions for a clear shot and can miss a turn. The unarmed skeleton uses one-tile melee. Stun interrupts and expires. A neutral villager can fight if provoked.
- Save mid-pursuit and stream out and back. Compare target, remaining memory, home, wound and actor count. Capture both attacks at play distance in both review modes.

## Verification

Add a deterministic NPC behavior suite with real light, sight and movement inputs. Run the new or extended coverage alongside these regression suites.

```sh
godot --headless --script res://tests/run.gd -- interaction_sim navigation_search layered_world region_navigation region_stream dungeon_travel ashwick_journey save_exit
```

## Documentation

Document detection inputs, transitions, observed attack cues and persistence. Update [monsters.md](../../docs/monsters.md), [combat.md](../../docs/combat.md), [entities.md](../../docs/entities.md), [navigation.md](../../docs/navigation.md), [dungeon.md](../../docs/dungeon.md).
