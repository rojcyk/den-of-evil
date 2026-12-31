# 17.1 · Give definitions and placements distinct identities

[17 · Entity definitions and capabilities](index.md)

**Depends on** — None. This step can start now.

## Implementation

Represent Player, NPC, World Object, Scenery and Item as design categories. Identify reusable definitions by a stable content ID. Keep the existing map placement ID for each placed copy and preserve saved placement kind numbers. Adapt the existing item definition and one chest family first. Add only the optional data those users need, including name and short description.

Keep shared Godot Resources read-only during play. Use typed references or narrow adapters where the existing types differ. Defer a general registry, wholesale scene conversion and any new statistics to their first actual use.

## Acceptance checks

- Two chests can share a definition and still have independent locks, contents and display overrides. Changing one leaves the source Resource unchanged.
- Validate missing and duplicate definition IDs within the appropriate catalog. Existing maps and saves load unchanged.
- A scenery sample with no name or actions keeps its footprint and movement behavior.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- map_definition chest door world_changes
```

## Documentation

Describe definition identity, placement identity and one authoring example. Update [entities.md](../../docs/entities.md), [architecture.md](../../docs/architecture.md).
