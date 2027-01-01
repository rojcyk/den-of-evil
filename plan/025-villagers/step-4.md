# 25.4 · Approach a villager and open a service directly

[25 · NPCs and wandering](index.md)

**Depends on** — [25.2](step-2.md), [25.3](step-3.md)

## Implementation

Use the existing approach command for moving NPCs. [Talk, Trade and Examine](../../docs/npcs-and-quests.md#144-talking-to-a-moving-npc) should lead directly to the chosen interaction. Exercise short topics, an offered lesson and a test shop. Stop the NPC's wandering during dialogue or trade. Let other actors and gameplay timers advance.

Offer no Attack entry in the ordinary villager menu. [30.1](../030-encounters/step-1.md) provides the separate deliberate command. Close access on departure, loss of eligibility, combat or death. Check again at commit and release any temporary hold when the interaction closes.

## Acceptance checks

- Start an approach while the NPC moves. Open a direct service only after reaching their current position. Talk and Examine remain distinct. Verify clicks and taps, short layouts and both orientations.
- Let another actor and an unpaused timer advance during dialogue. Close normally and observe wandering resume. A trader cannot keep walking out of an active session.
- Become hostile during approach and again while selecting an offer. Cancel without opening a different action, charging, teaching or rerouting to combat. Reload without a stale conversation, pending reward or immobilized villager.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- interaction_sim navigation_search region_stream ui_theme ashwick save_exit
```

## Documentation

Describe available actions, approach behavior and cancellation. Update [controls-and-camera.md](../../docs/controls-and-camera.md), [interactions.md](../../docs/interactions.md), [npcs-and-quests.md](../../docs/npcs-and-quests.md).
