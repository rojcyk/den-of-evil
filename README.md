# den-of-evil

## Play Ashwick

From the repository root, start Godot 4.8 with the following command.

```sh
godot --path .
```

A new game starts by the well in [Ashwick](docs/ashwick.md). Later launches resume your save. Press **M** or select the folded map below the backpack to visit the [Asset Map](docs/ashwick.md#asset-map) with the same traveller and bag. For a [separate preview save](docs/world.md#map-previews), run `godot --path . -- --map=asset_map`.

## Tests

Run all suites from the repository root with Godot 4.8. Replace `godot` with the editor executable path if needed. On Windows, use the `_console.exe` executable.

```sh
godot --headless --script res://tests/run.gd
```

See [automated tests](docs/architecture.md#automated-tests) for running selected suites, interpreting failures and adding tests.
