# Translation rollout

[Implementation plan](index.md) · [Authoring and catalog workflow](../docs/translations.md)

## Current build

- [x] Use English source messages, Godot's gettext catalogs and one [translation template](../game/locale/messages.pot). Extract authored resources in the editor without creating a runtime content registry.
- [x] Exercise translated controls, resource names and descriptions, formatted stats, singular and plural counts, hidden item details and stable map commands with [in-memory translations](../tests/localization_test.gd).
- [x] Show **Language** in [General settings](../docs/settings-and-debug.md#player-controls-and-pause). Offer English and any registered locales. Save the locale code as a preference and apply it on restart. Only English is available today.

## As features are built

Include new text in the same change as the feature. Run the localization suite alongside that step's tests. The following examples describe where to apply the [shared rules](../docs/translations.md#write-player-facing-text).

| Work | What to check |
| --- | --- |
| [22.2 · Equipment](022-equipment/step-2.md) and [24 · Consumables](024-consumables/index.md) | Use the same item and stat labels in every window. Reorder required and available values in a test translation. Keep hidden properties hidden. |
| [25 · Villagers](025-villagers/index.md) and [37 · Journal](037-quests/index.md) | Author whole dialogue choices and objective messages. Save NPC, clue and quest IDs and counts. Reconstruct only discovered text on resume. |
| [29 · Combat](029-combat/index.md), [31 · Loot](031-loot/index.md) and [34 · Abilities](034-abilities/index.md) | Give new skills, families, modifiers and Uniques explicit display names. Keep combat results, targeting and rolls independent of the language. |
| [33 · Characters](033-progression/index.md), [35 · Trade](035-trade/index.md) and [36 · Expedition](036-expedition/index.md) | Preserve user-entered names verbatim. Test plural prices, quantities and depth records with longer translations. |

## Existing text to finish

- [ ] Convert [actions](../game/ui/action_menu.gd), hover hints, [ground labels](../game/ui/ground_item_labels.gd), pickup and drop feedback, locks, Examine and practice messages. Keep the action ID passed to the simulation and sound cues. Replace English lowercasing and sentence fragments with full templates. Test several targets on one tile and the same unidentified sword in storage and on the ground.
- [ ] Separate the remaining [save and recovery](../game/main.gd) prompts and map errors from internal diagnostics. Choose the recovery path from structured results before translation. Check a long failure message, Retry, an alternate folder and both desktop and iOS actions.
- [ ] Review the [equipment preview](../game/ui/equipment_preview.gd), unit labels, number formatting and generated captions. Keep filenames, commands and numeric values independent of display names. Decide which developer-only previews ship.

## First translated release

- [ ] Choose the first language and review its terminology with a fluent reader. [Create and register its catalog](../docs/translations.md#add-a-language). Verify the catalog's locale, plural rules, placeholder names in each form, fuzzy entries, missing messages and exported build.
- [ ] Confirm the first catalog appears once beside English. Choose it, restart into a recovery prompt and check the language there. Test removing the catalog and starting again with the saved preference.
- [ ] Check the shared Theme for glyph coverage, shaping, line breaks and direction. Use Godot pseudolocalization for expansion, then inspect the real language on narrow and wide desktops and both iOS orientations. Include long items, letters, compact settings and recovery at 320 × 568 and 568 × 320.
- [ ] Change language between sessions. Resume the same character after region unloading, dungeon travel, Save and Exit and recovery. Confirm the same item instances, action IDs, quest facts and rewards. Restore the same checkpoint twice without replaying an event.
