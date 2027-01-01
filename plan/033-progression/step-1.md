# 33.1 · Create and resume independent characters

[33 · Characters, levels and the passive tree](index.md)

**Depends on** — [20.2](../020-attributes/step-2.md), [26.5](../026-dungeon-lifecycle/step-5.md)

## Implementation

Give each character a stable ID independent of display name, a name and appearance choices. Create a classless traveller with the five starting attributes and two free +5 choices. Keep these separate from earned points. Use test starting gear and abilities only. Provide create, select and resume flows. Scope one save timeline and recovery backups to each character, independently of global settings and isolated test profiles.

Start with fresh characters. Validate the selected timeline before replacing the live session. Resume without rerunning creation, granting bonuses again or sharing character records. Leave the shared Endless unlock to [36.5](../036-expedition/step-5.md). It belongs outside individual timelines.

## Acceptance checks

- Create two characters and check their chosen starting attributes and empty earned-point pools. A cancelled creation leaves the prior roster unchanged.
- Leave one in the dungeon with a partly looted chest. Change the other's village, stash and run. Switch repeatedly with a fresh process. Only the selected character's state, timers, earned routes and discoveries return.
- Corrupt one newest checkpoint and test recovery. Never load a different character's backup. Resuming twice still produces one traveller. Sword and combat preview profiles stay out of the roster.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- character_panel character_stats dungeon_travel personal_stash run_replacement world_snapshot save_exit
```

## Documentation

Explain the creation flow and save boundaries. Update [progression.md](../../docs/progression.md), [settings-and-debug.md](../../docs/settings-and-debug.md), [architecture.md](../../docs/architecture.md), [world-plan.md](../../docs/world-plan.md).
