# 29.1 · Retire Holy resistance on the player

[29 · Combat, skills and effects](index.md)

**Depends on** — [20.2](../020-attributes/step-2.md)

## Implementation

Separate player and target defenses in CharacterDefinition, CharacterStats and the Character panel. Inspect every use of `RESISTANCES`, `SECONDARY`, `holy_resistance` and the modifier validator. Player defenses list Fire, Cold, Lightning, Poison and Corruption. Reject new player Holy defense sources. Keep Holy available on NPC targets and preserve the player's ability to deal it.

Migrate older player records at the versioned snapshot boundary. Validate the original source first. Strip only its Holy defense entry from permanent, equipment and temporary groups. Keep each other contribution under its original source ID. Omit a source left empty. Keep the current reader strict. Coordinate the version change with [21.1](../021-health-and-damage/step-1.md).

Update the panel's scrolling and last-row tests to use a retained stat. Check compact and expanded layouts with the shared Theme.

## Acceptance checks

- An old source granting +4 Strength and +20 Holy resistance still grants +4 Strength after travel, resave and two restores. A Holy-only source leaves no entry. Unknown or invalid fields still reject the snapshot without mutation.
- The player has exactly five resistance rows and no hidden Holy total. Scroll to Corruption with mouse and touch. A Human NPC still holds +50% Holy resistance.
- Retain the distinction between ordinary signed totals and the exceptional 90% defenses needed in 21.2. An ordinary overcap bonus cannot declare immunity.

## Verification

Extend the existing CharacterStats, panel and legacy save suites. Run the new or extended coverage alongside these regression suites.

```sh
godot --headless --script res://tests/run.gd -- character_stats character_panel ui_theme world_manager world_snapshot save_exit
```

## Documentation

Close the player Holy migration TODO and update the current-build descriptions and save compatibility range. Update [attributes.md](../../docs/attributes.md), [combat.md](../../docs/combat.md), [architecture.md](../../docs/architecture.md).
