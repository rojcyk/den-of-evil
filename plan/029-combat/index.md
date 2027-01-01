# 29 · Combat, skills and effects

[Implementation plan](../index.md) · [Section 11 handoff](../section-11.md) · Status: in progress

Build one simulation for a supplied hit, repeated attacks and manually activated skills. The first playable check is 29.3. Keep the scenarios reproducible while the encounter and death steps are in progress.

## Steps

- [x] [29.1 · Retire Holy resistance on the player](step-1.md) — after [20.2](../020-attributes/step-2.md)
- [x] [29.2 · Resolve contact, rolls, penetration and block](step-2.md) — after [21.2](../021-health-and-damage/step-2.md), [29.1](step-1.md)
- [x] [29.3 · Play a repeating melee attack](step-3.md) — after [17.2](../017-entities/step-2.md), [29.2](step-2.md)
- [ ] [29.4 · Own passive lifetimes and stop trigger loops](step-4.md) — after [22.1](../022-equipment/step-1.md), [24.3](../024-consumables/step-3.md), [26.2](../026-dungeon-lifecycle/step-2.md), [29.2](step-2.md)
- [ ] [29.5 · Apply conditions from damage and explicit effects](step-5.md) — after [29.3](step-3.md), [29.4](step-4.md)
- [ ] [29.6 · Resolve recovery and distinguish final death](step-6.md) — after [29.5](step-5.md)
- [ ] [29.7 · Cast manual skills and resolve their areas](step-7.md) — after [29.5](step-5.md), [24.1](../024-consumables/step-1.md)
- [ ] [29.8 · Launch, intercept and resume projectiles](step-8.md) — after [29.7](step-7.md), [19.2](../019-item-instances/step-2.md)

- [ ] [29.9 · Use equipped attacks without leaking the practice sword](step-9.md) — after [22.1](../022-equipment/step-1.md), [29.3](step-3.md)

## Scope

Use a small controlled map with the normal input and save paths and an isolated profile. Attack one moving target, then reuse it for effects, area skills and shots. Keep weapon scaling, a character class system and the complete skill catalogue out of this milestone. [30](../030-encounters/index.md) owns lasting changes to combat targets. [32](../032-death/index.md) brings lethal encounters into ordinary play.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [Section 11 handoff](../section-11.md), [combat.md](../../docs/combat.md), [attributes.md](../../docs/attributes.md), [navigation.md](../../docs/navigation.md), [grid-and-occupancy.md](../../docs/grid-and-occupancy.md), [architecture.md](../../docs/architecture.md).

## Existing code

[character_stats.gd](../../game/characters/character_stats.gd), [character_definition.gd](../../game/characters/character_definition.gd), [character_panel.gd](../../game/ui/character_panel.gd), [player_session.gd](../../game/world/player_session.gd), [world_simulation.gd](../../game/world/world_simulation.gd), [interaction_controller.gd](../../game/world/interaction_controller.gd), [world_snapshot.gd](../../game/world/world_snapshot.gd).
