# den-of-evil

## Play Ashwick

From the repository root, start Godot 4.8 with the following command.

```sh
godot --path .
```

A new game starts in the square in [Ashwick](docs/ashwick.md). Later launches resume your save. Press **M** or select the folded map below the backpack to visit the [Asset Map](docs/ashwick.md#asset-map). Under [Previews](docs/world.md#map-previews), choose **Rows** to compare individual assets, **Scene** to explore an assembled example or **Anvil** to try on equipment. To try the equipment anvil with a separate save, run `godot --path . -- --map=equipment`.

For [sword practice](docs/ashwick.md#graveyard-sword-practice), choose **M → Ashwick graveyard**. Click or tap the zombie once to attack repeatedly. Select open ground to stop. At zero HP, right-click or hold the zombie and choose **Reset**.

## Share a Windows build

Run either command from the repository root in Windows PowerShell or Command Prompt. Omit `-Version` for a timestamped ZIP or give the playtest a name.

```powershell
.\build-windows.cmd
.\build-windows.cmd -Version playtest-1
```

Send the ZIP in `builds\`. The player extracts the entire folder and opens **Den of Evil.exe**. No installer or Godot editor is required. The executable is unsigned, so Windows may show a publisher warning.

The script exports the current game files, including uncommitted changes, as a Windows x64 release. It checks that the packaged game loads Ashwick with a fresh profile before creating the ZIP. Existing ZIPs are never overwritten.

The launcher uses the Windows PowerShell included with Windows. It sets `RemoteSigned` for the build process only. No PowerShell 7 installation or permanent policy change is needed.

On a new machine, install Godot 4.8 and the Windows x86_64 templates in **Editor → Manage Export Templates**. The script looks for Godot on PATH or in the default folder extracted from the official Windows ZIP under Downloads. To use another location, pass `-Godot "C:\path\to\Godot_v4.8-stable_win64_console.exe"` or set the `GODOT` environment variable.

## Tests

Run all suites from the repository root with Godot 4.8. Replace `godot` with the editor executable path if needed. On Windows, use the `_console.exe` executable.

```sh
godot --headless --script res://tests/run.gd
```

See [automated tests](docs/architecture.md#automated-tests) for running selected suites, interpreting failures and adding tests.

## Translations

The game currently ships in English. See [Translations](docs/translations.md) to add a language or refresh the gettext template when changing player-facing text.
