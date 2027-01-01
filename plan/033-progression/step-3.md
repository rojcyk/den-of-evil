# 33.3 · Spend one point pool on a connected passive tree

[33 · Characters, levels and the passive tree](index.md)

**Depends on** — [29.4](../029-combat/step-4.md), [33.2](step-2.md)

## Implementation

Build one connected tree with a common start. Spend each earned point on a reachable passive or a +5 choice among the five attributes. Show prerequisites, effects, unspent points and the proposed change on mouse and touch. Allow allocation underground. Exercise a keystone with a real drawback. No automatic Strength damage or separate attribute currency.

Save stable node IDs and choices. Restore each contribution once and validate connectivity and budget before installation. Give a discoverable permanent passive its own character-scoped discovery ID, independent of the tree and run.

## Acceptance checks

- Save unspent points, allocate underground and reject disconnected, duplicate or overspent choices. Allocate Strength from 45 to 50 and activate a retained breastplate. Temporary Strength cannot substitute.
- Compare heavy weapon, bow, caster and hybrid routes using equal budgets. Record the shortest routes to sample requirements. One classless character can cross specializations.
- Verify a keystone's cost and benefit once after two restores. Repeat the same permanent discovery on a fresh floor and after death without granting it again. The discovery consumes no earned point.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- character_stats character_panel resource_pools interaction_sim run_replacement world_snapshot save_exit
```

## Documentation

Publish the sample tree, eligibility checks and one-time discovery. Update [progression.md](../../docs/progression.md), [attributes.md](../../docs/attributes.md), [combat.md](../../docs/combat.md).
