# Translation rollout

[Implementation plan](index.md) · [Authoring and catalog workflow](../docs/translations.md)

## Current build

- [x] Use English source messages, Godot's gettext catalogs and one [translation template](../game/locale/messages.pot). Extract authored resources in the editor without creating a runtime content registry.
- [x] Exercise translated controls, resource names and descriptions, formatted stats, singular and plural counts, hidden item details and stable map commands with [in-memory translations](../tests/localization_test.gd).
- [x] Show **Language** in [General settings](../docs/settings-and-debug.md#player-controls-and-pause). Offer English and any registered locales. Save the locale code as a preference and apply it on restart. Only English is available today.

## As features are built

Apply the [shared rules](../docs/translations.md#write-player-facing-text) to every feature, fix and merge that changes player-facing text. Include the refreshed template in the same change and run [all three translation suites](../docs/translations.md#check-the-result) alongside the feature's tests.

| Work | What to check |
| --- | --- |
| [22.2 · Equipment](022-equipment/step-2.md) and [24 · Consumables](024-consumables/index.md) | Use the same item and stat labels in every window. Reorder required and available values in a test translation. Keep hidden properties hidden. |
| [25 · Villagers](025-villagers/index.md) and [37 · Journal](037-quests/index.md) | Author whole dialogue choices and objective messages. Save NPC, clue and quest IDs and counts. Reconstruct only discovered text on resume. |
| [29 · Combat](029-combat/index.md), [31 · Loot](031-loot/index.md) and [34 · Abilities](034-abilities/index.md) | Give new skills, families, modifiers and Uniques explicit display names. Keep combat results, targeting and rolls independent of the language. |
| [33 · Characters](033-progression/index.md), [35 · Trade](035-trade/index.md) and [36 · Expedition](036-expedition/index.md) | Preserve user-entered names verbatim. Test plural prices, quantities and depth records with longer translations. |

## Checks for future changes

- For [actions](../game/ui/action_menu.gd), hints and [ground labels](../game/ui/ground_item_labels.gd), test reordered text with several targets on one tile. Verify the simulation and sound cues receive the original action ID. Check that unidentified items keep their hidden properties in storage and on the ground.
- For [save and recovery](../game/main.gd) prompts and map errors, keep technical diagnostics in the log. Choose actions from game state before translation. Check a long failure message, Retry, an alternate folder and both desktop and iOS actions.
- For [equipment previews](../game/ui/equipment_preview.gd), unit labels and generated captions, verify that the template includes the display text. Keep filenames, commands and numeric values independent of the translation.

## First translated release

- [ ] Decide which developer-only previews ship and check their captions in the release build.
- [ ] Choose the first language and review its terminology with a fluent reader. [Create and register its catalog](../docs/translations.md#add-a-language). Verify the catalog's locale, plural rules, placeholder names in each form, fuzzy entries, missing messages and exported build.
- [ ] Confirm the first catalog appears once beside English. Choose it, restart into a recovery prompt and check the language there. Test removing the catalog and starting again with the saved preference.
- [ ] Check the shared Theme for glyph coverage, shaping, line breaks and direction. Use Godot pseudolocalization for expansion, then inspect the real language on narrow and wide desktops and both iOS orientations. Include long items, letters, compact settings and recovery at 320 × 568 and 568 × 320.
- [ ] Change language between sessions. Resume the same character after region unloading, dungeon travel, Save and Exit and recovery. Confirm the same item instances, action IDs, quest facts and rewards. Restore the same checkpoint twice without replaying an event.
