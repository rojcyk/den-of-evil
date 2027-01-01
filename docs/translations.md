# Translations

**English is the only supported language.** Open **Settings → General → Language** to see it. English text in scenes, scripts and game data is the source. Godot uses that text when a translation is missing.

The selector lists English and the locales Godot loads from registered catalogs. Choosing a different language saves its locale code in `user://settings.cfg` under `display/language`. The choice takes effect at the next launch, before the game shows recovery prompts. If saving fails, the selector keeps the previous choice and prompts the player to try again. Character saves contain no language preference.

The [gettext template](../game/locale/messages.pot) covers the current player-facing text. It includes Settings, Maps, the HUD and combat readouts, Character, Bag, Inventory, equipment previews, ground labels, actions, hints and Examine text. It also includes authored names and prose such as the sexton's letter, travel feedback, Save and Exit, autosave and recovery. No translation catalog ships yet.

## Add a language

1. [Refresh the template](#refresh-the-template). In Poedit, create a translation from `game/locale/messages.pot`. Save it alongside the template as `<locale>.po`. Choose the language so the editor writes the correct `Language` and `Plural-Forms` headers. Keep UTF-8, the English source, contexts and placeholder names intact.
2. In Godot, open **Project → Project Settings → Localization → Translations** and add the `.po` file. Godot reads the locale from the file header. Launch the game and check that the new option appears once in **General → Language**. The template and the English source require no registration here.
3. Choose the new language and restart. Verify the same choice at startup, then switch back to English and restart again. To preview a registered catalog on a profile with no saved choice, run `godot --path . --language <locale>` from the project root. A valid saved preference takes priority. If the catalog is removed, Godot uses its startup locale and falls back to English. Leave the project **Test** locale empty.
4. Check the [release criteria](../plan/translations.md#first-translated-release) and commit the catalog and its registration in `project.godot` together. Adding a catalog requires no gameplay code or duplicate maps.

For updates, merge the new template into each existing catalog in Poedit. Review changed translations marked fuzzy and fill any new messages. For the [gettext command-line workflow](https://docs.godotengine.org/en/4.8/tutorials/i18n/localization_using_gettext.html), run the relevant command from `game/locale`. Replace `LOCALE` with the language code.

```sh
# Create a new catalog once.
msginit --no-translator --input=messages.pot --locale=LOCALE --output-file=LOCALE.po

# Update an existing catalog when the English source changes.
msgmerge --update --backup=none LOCALE.po messages.pot

# Validate a translated catalog. Check named placeholders separately.
msgfmt --check --statistics -o LOCALE.mo LOCALE.po
```

Only the `.po` is needed in the project. Discard the compiled check output.

## Write player-facing text

Make translation support part of every change to player-facing text, including new content and text brought in by a merge. Use the same workflow while English is the only supported language. Before merging, [regenerate the template](#refresh-the-template) from the combined sources, review the added and removed messages, and [run the translation checks](#check-the-result). Include the updated template with the feature.

| Source | How to make it translatable |
| --- | --- |
| Scene controls | Write English in `text`, `tooltip_text`, `title` or the supported accessibility properties. Leave native auto-translation on. Give a Settings plugin a separate tab `title`. Use a control's `translation_context` to distinguish identical words, as with **Effects** for [audio volume](../game/ui/hud.tscn) and [graphics](../game/graphics/graphics.tscn). |
| Scripted text | Call `tr()` with a literal before formatting. Use a whole message with named placeholders. For counts, give `tr_n()` both forms and the number. Use the optional context argument or a `# TRANSLATORS:` comment to explain ambiguous text. |
| Game data | Keep English names and prose on the authored resource. Pass a standalone field to an auto-translating control or call `tr(field)` when inserting it into a larger message. Include the resource in template generation. |
| IDs and state | Keep action names, map and entrance IDs, item copies, quest facts, settings keys, paths and player-entered names unchanged. Translate captions at display time. Never use translated text to select an action, compare a result, reconstruct a save or infer an item property. |

For example, the [Character panel](../game/ui/character_panel.gd) can show the count on either side of the noun. The [stat labels](../game/characters/stat_labels.gd) keep the same names available to [item inspection](../game/items/item_definition.gd).

```gdscript
label.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
label.text = tr_n("{count} tile", "{count} tiles", distance).format({"count": distance})
```

Disable automatic translation on the specific control receiving the finished translation to avoid looking up the result twice. Child controls inherit this setting. [Inventory](../game/ui/inventory_view.gd) enables it again on the **Drop** button. Keep short and long captions separate so a narrow layout never cuts words out of a translation.

### Actions and items

Use [`display_title()` and `action_caption()`](../game/world/interactable.gd) for targets and menu choices. A single target can show a verb alone. The hint and choices for overlapping targets use `{action} {target}` so translators can change the order. The English fallback lowercases the target in these phrases. Keep other languages' capitalization intact. Pass the original action and target to the simulation and sound cues.

Use [`localized_name()`](../game/items/item_definition.gd) for an item caption. Keep `display_name()` as the English source. An unidentified copy shows the base name and translated status. Its Unique name and hidden rolls stay private. [Ground items](../game/world/ground_item.gd) retain the source title and identification flag so labels can be redrawn without copying item rolls. Use the same [stat names](../game/characters/stat_labels.gd) for Character, properties and equipment. [`requirement_message()`](../game/characters/character_stats.gd) gives translators separate `{stat}`, `{required}` and `{available}` values.

### Save and recovery messages

Add player-facing storage and recovery errors to [`save_messages.gd`](../game/world/save_messages.gd). Return the English message ID from the operation, including on the autosave thread. Keep operating system errors, paths and validation details in the log. [Main](../game/main.gd) selects the available actions from the save state and translates the message for display. Keep unreadable files, damaged checkpoints and interrupted writes distinct so players know what happened before they choose Retry or Recover save.

## Refresh the template

1. Open **Project → Project Settings → Localization → Template Generation** in Godot 4.8. The project already lists the source files. Add new scenes, scripts and text-bearing `.tres` files here and remove retired ones. A variable passed to `tr()` alone cannot tell the editor which messages it holds.
2. Keep the **Game translations** editor plugin enabled. Godot extracts scene controls, literal messages and constants it can resolve in `tr()`, including `tr(STAND)`. The [resource parser](../addons/game_translations/resource_parser.gd) reads display fields, nested map entries, NPCs, placements and item properties from the listed resources. Extend `TEXT_FIELDS` for new prose fields. For content created by a script that only runs in play, give the text its own resource as in [Grave watchman](../game/combat/grave_watchman.tres).
3. Check dynamic text in the parser's `_customize_strings()`. It collects equipment slots, preview choices, light fixtures and save messages from their source tables. Add verbs and initial titles that only reach `tr(action)` or `tr(title)` to `ACTIONS` or `TITLES`. Reuse the owning constant when possible. Skip messages Godot already extracts. The plugin runs only in the editor and tests.
4. Select **Generate** and replace `game/locale/messages.pot`. Check the diff for the new text, contexts, plurals and translator comments. A new locale should receive **Ashwick graveyard**, **Oathkeeper** and the complete sexton's letter. Internal keys such as `graveyard` and `iron_sword` stay out.

## Check the result

Run the three suites from the project root. They use in-memory translations without adding a supported language.

```sh
godot --headless --script res://tests/run.gd -- localization language_selection localized_gameplay
```

- [Localization](../tests/localization_test.gd) checks fallback, plural forms, word order, hidden item details, extracted data and the destination emitted by a translated button.
- [Language selection](../tests/language_selection_test.gd) checks the dropdown, failed preference writes, restart behavior and preservation of settings and character saves.
- [Localized gameplay](../tests/localized_gameplay_test.gd) selects a translated action on a shared tile, inspects gear, checks an equip refusal and exercises save failure and recovery. It checks long save text at 320 × 568 and 568 × 320.

For more on fallback, translation contexts and font coverage, see [Godot's internationalization guide](https://docs.godotengine.org/en/4.8/tutorials/i18n/internationalizing_games.html).
