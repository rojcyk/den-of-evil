# 19.1 · Distinguish a rolled item from an ordinary stack

[19 · Individual items and persistence](index.md)

**Depends on** — None. This step can start now.

## Implementation

Extend the existing inventory model so an individual piece can carry a stable instance ID, base item ID, item level, resolved property IDs and values, identification state and optional Unique ID. Keep the small ID-and-count representation for ordinary stacks. Preserve current key behavior. Store values and content IDs only.

Create two fixed examples with the same base definition and different properties. Exercise them through the inventory and snapshot codec before exposing new items in the world. Reserve the identity once and preserve it on restore. Do not select rarity, random drops, affix weights or scaling formulas.

## Acceptance checks

- Two swords stay distinguishable through slot rearrangement, inspection and serialization. Each has quantity one and cannot merge.
- Legacy stacks, including above-limit stacks already saved, retain quantities and slots. Existing inventory APIs continue working for their callers.
- Unknown definitions, malformed properties, duplicate ownership or invalid counts fail validation without mutating live state.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory keys world_snapshot
```

## Documentation

Document the two storage forms, identity lifetime, validation and compatibility. Update [items-and-loot.md](../../docs/items-and-loot.md), [architecture.md](../../docs/architecture.md).
