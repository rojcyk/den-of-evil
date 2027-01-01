# 18.4 · Remember whether a chest has yielded its contents

[18 · Examination and discoveries](index.md)

**Depends on** — [18.2](step-2.md), [19.2](../019-item-instances/step-2.md), [26.2](../026-dungeon-lifecycle/step-2.md)

## Implementation

Extend [chest persistence](../../docs/architecture.md#world-changes) for a source that resolves on first access. Use a fixed test reward and a counter before adding random generation. Separate lock state, resolution and remaining contents. Map validation can fill a temporary inventory. Unlock can write a record before Open. Neither operation grants stock.

Keep existing fixed stock, saved slots and the church letter intact. Give a new deferred source its own stable placement identity within the run and floor. Commit its first successful Open and contents together. Expose the same operation to [destruction](../030-encounters/step-1.md) without opening the UI.

## Acceptance checks

- Validate twice, stream in, fail to open, unlock, save, unload and return. Zero draws so far. Successfully open twice and observe one draw.
- Compare an empty result with a full chest emptied by hand. Reload each twice. Neither refills. A deposited item remains the same copy.
- Invoke first access without Open, then retry after a failed placement. The result is identical. A different run can resolve its own source.
- Reload a locked chest and a previously emptied fixed chest. Preserve the existing slots and lock. Take All still leaves the church letter readable.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- chest keys church_discovery church_descent world_changes dungeon_travel save_exit
```

## Documentation

Document the distinction between unresolved and empty chests and the treatment of fixed stock. Update [interactions.md](../../docs/interactions.md), [architecture.md](../../docs/architecture.md), [world-plan.md](../../docs/world-plan.md).
