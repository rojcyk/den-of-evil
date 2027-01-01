# 18 · Examination and discoveries

[Implementation plan](../index.md) · Status: in progress

Deliver a small mystery in Ashwick that remembers what the player found across travel and restart.

## Steps

- [x] [18.1 · Resolve examination at the target](step-1.md) — after [17.2](../017-entities/step-2.md)
- [x] [18.2 · Find a church key and read the letter](step-2.md) — after [18.1](../018-discoveries/step-1.md)
- [x] [18.3 · Reveal and operate a hidden lever](step-3.md) — after [18.1](../018-discoveries/step-1.md)

- [ ] [18.4 · Remember whether a chest has yielded its contents](step-4.md) — after [18.2](step-2.md), [19.2](../019-item-instances/step-2.md), [26.2](../026-dungeon-lifecycle/step-2.md)

## Scope

Use the prayer book, key and letter as the first playable example. Reuse the existing interactions when separating chest resolution from lock state. Keep the missing bell quest itself open. The book and lever exercise different discovery outcomes.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [interactions.md](../../docs/interactions.md), [entities.md](../../docs/entities.md), [ashwick.md](../../docs/ashwick.md).

## Existing code

[interaction_controller.gd](../../game/world/interaction_controller.gd), [chest.gd](../../game/world/chest.gd), [light_fixture.gd](../../game/world/light_fixture.gd), [world_changes.gd](../../game/world/world_changes.gd), [main.gd](../../game/main.gd).
