# 33.4 · Preview and pay for redistribution at a shrine

[33 · Characters, levels and the passive tree](index.md)

**Depends on** — [33.3](step-3.md), [34.3](../034-abilities/step-3.md), [35.1](../035-trade/step-1.md)

## Implementation

At an accessible shrine offer a change of attribute choice, partial refund and full tree reset. Use a configurable gold price per refunded point based on character level. Preview the actual cost and resulting gear and ability eligibility. If removing a node disconnects others, require a valid alternate path or include the disconnected allocations in the confirmed refund.

Use the validated payment mechanism with an explicit shrine funding policy. Keep the treatment of free starting choices and the shrine's access to stored funds open. Only earned tree allocations participate in the initial test. Commit payment and the new tree together.

## Acceptance checks

- Change a connecting +5 Strength node to Intelligence. Keep its outgoing path. Show the breastplate and a dependent skill becoming inactive, with their slots retained. Requalify once.
- Compare the same refund at two levels and check the number of refunded points. Test insufficient funds, cancellation, stale quotes and a full reset. Never charge for spending unspent points.
- Restore before and after payment. Deduct once. Keep XP, automatic gains, learned ranks and permanent discoveries. No maximum-pool refill through repeated refunds.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- character_stats character_panel inventory personal_stash resource_pools world_snapshot save_exit
```

## Documentation

Document shrine access, provisional fees and the preview. Update [progression.md](../../docs/progression.md), [attributes.md](../../docs/attributes.md), [economy.md](../../docs/economy.md).
