# 32.3 · Play and verify the full combat expedition

[32 · Player death and expedition integration](index.md)

**Depends on** — [22.2](../022-equipment/step-2.md), [28.3](../028-light-and-madness/step-3.md), [29.9](../029-combat/step-9.md), [30.3](../030-encounters/step-3.md), [32.2](step-2.md)

## Implementation

Connect the steps to normal play through the Ashwick church. Make at least one encounter reachable on the ordinary descent with a working Attack action, a manually selected skill, breakable cover and a fixed reward. Reuse the ordinary weapon selection from [29.9](../029-combat/step-9.md). Bind actual equipped bonuses, carried light, Fear, madness, consumables, projectile impacts and NPC behavior. Expose deliberate and collateral damage against eligible village actors and objects as well. Keep the profile isolated for destructive checks.

Use a recorded seed for the gated fight from 30.3. Reuse the assembled definitions and real input. Exercise escape, victory and death on separate attempts. Confirm there is no special test-only damage path or dependency on milestone 31. Supply a short reproduction guide with prerequisites, controls, route, seed, inventory, expected outcomes and the test runner command.

Compare a continuous run against one interrupted at each important boundary. Capture the visible encounter and grave return. Run the entire regression suite and required reviews. Record performance on a crowded encounter and after repeated unloads.

## Acceptance checks

- Provoke a villager away from the grave and die. Confirm the attacker returns to their position, remains hostile and leaves the grave and exit clear. Repeat in the cellar and with lethal player damage just after walking home. No extra return or merchant refresh. Re-enter the preserved dungeon and compare its state.
- Resolve lethal damage to the player and boss on the final portal tick. Save immediately before and after. Damage interrupts the cast. Resolve prevention and phases first. If both deaths are final, retain confirmed victory and permanent routes, lose the backpack including the unused scroll and retire the run in a single return. Repeat for XP and loot in [36.4](../036-expedition/step-4.md).
- Start in Ashwick, store one item, equip another, carry gold and enter through the church. Draw attention with light, use melee and a projectile, break a door, take the fixed reward and return upstairs. Wounds, dead actors and loot remain as left.
- Compare two copies of the same weapon with identical combat properties and different hidden levels. Ordinary attacks use the same authored range and speed. Equip a different base weapon and verify its values take effect after travel and restart, independent of any practice sword.
- Test a player blast with a villager and chest in range. Verify access, damage, ownership and navigation after reload. Confirm light detection, Fear and incoming madness with effects disabled. True damage stays fixed.
- Save mid-shot and mid-pursuit. Compare remaining effects, resource costs, hit order and next random result. Escape a boss by scroll. Win against the fresh boss in a different run. Check one retirement, one final reward and one lasting unlock.
- On a separate attempt die underground, restart at the grave and descend again. Compare item IDs, gold, retained gear, stash, progression, routes and the new run ID. No stale attacks, rewards or actors remain.

## Verification

Add an end-to-end combat expedition suite and run every test from the project root.

```sh
godot --headless --script res://tests/run.gd
```

## Documentation

Publish the playable route and verification evidence. Mark only delivered behavior as current and list remaining tuning and content gaps. Update [README.md](../../docs/README.md), [combat.md](../../docs/combat.md), [monsters.md](../../docs/monsters.md), [dungeon.md](../../docs/dungeon.md), [settings-and-debug.md](../../docs/settings-and-debug.md), [architecture.md](../../docs/architecture.md).
