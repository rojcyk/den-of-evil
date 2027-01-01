# Visual design and rendering

Start with Godot 4's **Mobile renderer** on Windows, macOS and iOS. The base game combines low-poly geometry, painted surface colors and [local lights](#local-lights). It must remain readable and playable without scene lights, directional shadows or post-processing.

## Frame rate targets

Aim for **at least a stable 60 FPS on every supported platform** and **a stable 120 FPS on desktop**. These are sustained gameplay targets, including busy fights and traversal.

| Target | Platforms | Time per frame |
| --- | --- | ---: |
| 60 FPS minimum | Windows, macOS and iOS | 16.67 ms |
| 120 FPS desktop goal | Windows and macOS | 8.33 ms |

Check frame pacing and repeated slow frames throughout play. A high average can hide stutters. Report the desktop goal separately from the minimum. Keep the [simulation step](navigation.md#timing) independent of rendering so movement, attack timing and cooldowns stay the same at both rates.

## Art direction

Follow [Visual Design](../skills/visual-design/SKILL.md) for all visible assets. Every map uses [Ashwick's Pixel finish](ashwick.md#pixel-finish) by default. Keep realistic proportions in the low-poly geometry. Check recognition at play distance, at the smallest view and from different camera angles. A tool on the ground and the same tool in a character's hand should share shape, pixel scale and wear.

The [character designer](../.codex/agents/character_designer.toml) owns figures and carried equipment. The [environment designer](../.codex/agents/environment_designer.toml) owns scenery and placed props. Preserve the [logical footprint](grid-and-occupancy.md) and make traversable openings, usable objects and threats legible in the base view.

## Blender to Godot

Use **Blender** to block out, model, shade, rig and animate 3D assets. Use **Godot** for scene assembly, collision, gameplay and animation playback.

1. Keep the editable `.blend` file under `art/blender/`, mirroring the asset's path relative to `game/`. The folder's `.gdignore` keeps source files out of Godot's import process.
2. Export glTF Binary (`.glb`) beside the Godot scene that uses it. For example, export `art/blender/world/lantern.blend` to `game/world/lantern.glb`. Track the source, export and Godot's `.glb.import` settings together so the game can run without Blender.
3. Instance the export in a Godot scene. Keep gameplay nodes and scripts in that scene so re-exporting preserves them. Check scale, facing, pivot, materials and any attachments or animation clips from the game camera.

### Pixel materials

The Pixel finish shades actual 3D geometry. Each model supplies its shape, material colors and optional vertex paint. A shared [brushwork texture](../game/world/brushwork.png) provides masks for brush marks, wood grain, masonry and gravel. The shader combines these with the model's surface and UV data, so each asset can have its own finish without a separate hand-painted texture.

The [player figure](../game/characters/player_figure.tscn) has its own material. [MapGround](../game/world/map_ground.gd) applies the [same palette and brushwork](../game/world/finish.gdshaderinc) to terrain, scenery and drops. Surface marks sit at 14 pixels per metre. The terrain uses continuous world coordinates across region seams. Rigid models use local coordinates so a swinging door keeps its grain. Keep the grid, route, outline and text at display resolution.

The [Pixel textures switch](settings-and-debug.md#graphics) sets the global shader parameter `pixel_textures`. Turning it off bypasses brushwork, dithering and palette changes. Newly loaded regions pick up the same setting automatically.

- Use opaque, matte, nonmetallic materials without an albedo texture. Paint `COLOR_0` over white albedo and use the [kit's alpha and panel UV conventions](ashwick.md#edit-the-kit) for different surfaces. A solid albedo also works for an unpainted mesh. Map materials share culling mode and, for solids, the same base colour.
- Set terrain U to 0 for earth, 0.5 for paving as in the vault or 1 for boards as on the bridge. Terrain without UVs uses earth. Vertex alpha remains available for roads.
- For inventory art, import a 64 × 64 SVG at scale 0.390625 to get a 25 × 25 icon. The [inventory](../game/ui/inventory_view.tscn) uses nearest filtering for the backpack, slots and dragged item. Keep the silhouette distinct at compact slot sizes.

### Local lights

Much of the light comes from painted color emitted by the terrain and model shaders. There is no simulated light bouncing between surfaces. **Base brightness** scales that paint to 45% by default, adjustable from 40% to 100%. Nearby lights add diffuse light separately. Flames, the interface and navigation cues stay readable as the paint darkens.

The [lighting importer](../game/world/village/import_lighting.gd) adds downward `SpotLight3D` lanterns at the three occupied house door styles, the church entrance and the provision shelf. `OmniLight3D` lights illuminate the hearth, dining tables, altar, hatch and ladder. These lights belong to each imported scene and leave memory with it. [Firelight](../game/world/village/firelight.gd) varies the hearth flames and candle flames together with their light. The forge uses the same flame animation without an additional light. Pausing freezes the effect. The abandoned door has no lantern. The [waypoint preview](../game/world/village/waypoint_light.tscn) creates lights and wisps only while active. Three blue spotlights shine upward from the ring onto the traveller’s legs. A softer `OmniLight3D` fades in as the runes light up. It reaches only the broken paving on render layer 4, leaving the dirt and traveller unaffected.

Extinguishing a fixture stops its clock and hides its lights. The altar has one light for each group of three candles. Both switch together. The [paint shader](../game/world/paint.gdshaderinc) collapses the flame triangles at zero energy. Only the hearth has painted embers to cool. Keep a positive phase in `UV2.y` on all three vertices of every flame triangle and zero on the surrounding model.

When moving a light source in Blender, adjust its local mounting point in the importer and reimport the affected model. Keep table lights on the furnishings by excluding terrain render layer 2 from their light masks. This reserves the eight omni lights per terrain mesh for larger sources even on sloping ground. Check the meal, lit floor, nearby traveller and door motion in [Ashwick and the Asset Map](ashwick.md#asset-map). The same importer also bakes the picking shapes on doors, stairs, tables, altars and fireplaces.

### Terrain

1. Edit each region in Blender at its world coordinates. Export the [village sources](../art/blender/world/village/) to the matching `.glb` files in [the village kit](../game/world/village/). The [gallery floor](../art/blender/world/asset_map.blend) exports to [asset_map.glb](../game/world/asset_map.glb). Keep one mesh named `Terrain` with transforms applied and one indexed triangle surface.
2. Keep the outer edges on half-integer tile boundaries. Sample one height every half tile along both axes, including the edges. The commons has 131 × 131 samples. The north and south woods have 163 × 33 each, and the east and west woods have 33 × 163. Match heights, normals and vertex colors along shared edges. Split every quad along the same diagonal, from its minimum X and Z corner to its maximum X and Z corner in Godot coordinates.
3. Keep mesh compression and LOD generation off. In Advanced Import Settings, enable **Generate Physics** on `Terrain` with a static body and triangle mesh shape. Assign [import_terrain.gd](../game/world/import_terrain.gd) as the import script. After changing only the script, select all affected meshes and click **Reimport**.
4. Check for import errors. Walk up the gentle rise from Ashwick’s well to the church. Check that the threshold is level. Click near each region boundary. Verify the player, route line and destination marker follow the surface, and that walls, doorways and the chest sit level on their pads.

The importer validates the triangle grid, stores tile bounds and full-precision sample heights in the scene and replaces the generated triangle shape with one native `HeightMapShape3D` on the static body. A quarter turn and uniform half-tile scale match Godot's heightmap diagonals to the original mesh. This avoids constructing a large triangle collision tree as regions load. Earlier triangle imports still work. Check `Terrain` and its collision in the imported scene after reimporting.

Export the vertex color attribute as `COLOR_0`. RGB carries the ground color and alpha controls the [cart track](../game/world/grid.gdshader), with 1 preserving the original color and 0 giving full coverage. Enable `show_road` on the map definition to reveal it. [Toll Fork](world.md#try-the-second-layout) leaves it off. Check the joins with **Grid** both on and off.

### Raised terrain

For the [yard fixture](world.md#historical-test-fixtures), export [bridge.blend](../art/blender/world/bridge.blend) to [bridge.glb](../game/world/bridge.glb) with three sibling meshes. Use the same terrain import script and half-tile grid as the road. Keep the mesh names used by [picking](../game/main.gd).

| Mesh | Import and role |
| --- | --- |
| `Terrain` | Generate static triangle physics. The importer bakes a native heightmap for the ramps and deck. The bridge has 3 × 27 samples, from Z = 3.5 to 16.5. Both ends meet the road at +1.50 and the span runs level at +4.00 from Z = 7.5 to 12.5. |
| `Supports` | Generate static triangle physics and keep that shape. Fit the masonry inside the [blocked ground footprint](world.md#add-a-raised-surface). Picking samples just inside the hit face. |
| `Structure` | Leave decorative beams and trim free of collision. |

The map shares one [grid material](../game/world/grid.gdshader). Each `Terrain` mesh stores its own `surface_layer` instance uniform. Hover and destination highlights appear only on the selected floor. The player's height and the route ribbon follow the terrain through the midpoint of each join.

Picking uses the first visible surface. Near mesh seams, matching hits on opposite sides of the pointer can recover a missed deck triangle. Check the [bridge](world.md#cross-the-bridge) at low, oblique and overhead angles after reimporting.

### Player outline

When opaque scenery blocks the camera's view of the player, a thin gold line traces only the hidden part of the silhouette. Visible parts keep their usual appearance. Walls and bridges stay opaque with [Player outline](settings-and-debug.md#display-switches) on or off.

[Main](../game/main.gd) attaches the [outline material](../game/characters/occlusion_outline.tres) to the player's mesh parts. The first pass masks the whole figure in the stencil buffer. The [second pass](../game/characters/occlusion_outline.gdshader) draws the rim outside that mask where opaque scenery is closer to the camera. Turning the switch off removes both passes. The effect leaves scenery, the route and picking unchanged.

On raised tiles and their joins, the shader uses the baked floor slope and viewing angle to avoid drawing a line where feet touch a ramp. Check for a continuous outline behind a wall and no line on open ground. Walk up and down the ramp. The feet should have an outline only when the deck blocks the camera's view of them.

### Interactive models

For the yard fixture’s static walls, pillars and rocks, enable **Generate Physics** in the mesh's advanced import settings with a static body and triangle mesh shape. This supplies the picking geometry. The grid still determines movement and which edges block passage. Leave purely decorative models free of picking shapes so clicks reach the ground.

The [round brass chest key](../game/world/obstacles/chest_key.glb), [pointed iron house key](../game/world/obstacles/house_key.glb), rope, coins and loot bag use [InteractableView](../game/world/interactable_view.gd) for mesh picking. A hit on a raised part of a model selects its own tile and floor even at a low camera angle. The entire floor tile also selects the item. These models follow the local slope and leave the tile walkable.

For chests and [fixture doors and stairs](#vault-models), assign [import_interactable.gd](../game/world/import_interactable.gd) as the import script. It stores one triangle picking shape on each distinct mesh, including moving parts. [InteractableView](../game/world/interactable_view.gd) shares these shapes between instances and builds a missing shape once for older imports. Each view retains its own collision nodes, transforms, visibility and animation, so opening one chest leaves the others unchanged.

Static props need no animation. Door and chest views sample a non-looping `Open` clip on the model's `AnimationPlayer` using simulation progress, reversing it to close.

The chest and personal stash exports each have sibling meshes `Body` and `Lid` and an `Open` clip. Both lids pivot at their hinges over 0.30 seconds. The stash lid rises 56° and stays up while someone browses the contents. Each of the six village door exports has a `Leaf` mesh with a `Leaf/Lock` child and a 0.20-second swing. The lock is visible and pickable only while locked.

### Vault models

For the [historical fixtures](world.md#historical-test-fixtures), export [watch_vault.blend](../art/blender/world/watch_vault.blend) to [watch_vault.glb](../game/world/watch_vault.glb) with the [terrain import settings](#terrain). The flat 11 × 11 floor has 23 × 23 samples at Y = 0. Keep the walls, divider, chest and exit in the [map definition](../tests/fixtures/watch_vault.tres).

Export [vault_west.blend](../art/blender/tests/fixtures/vault_west.blend) and [vault_east.blend](../art/blender/tests/fixtures/vault_east.blend) to the matching `.glb` files under [tests/fixtures](../tests/fixtures/). The historical door models follow the same convention. Center each static arch on one tile with its front toward local +Z in Godot. Use the [interactive model importer](#interactive-models) so the gold caps are pickable. Each [link](world.md#link-a-dungeon) reuses the same model inside and out. Check that the single west cap and twin east caps remain visible above the player at a low camera angle and that tapping either east cap selects the stairs.

### Streaming horizon

The [shared fade](../game/world/horizon.gdshaderinc) uses horizontal distance from the interpolated player position. Terrain, grid lines, the route and painted props keep their colors through 22 tiles and blend into the environment background by 29 tiles. The boundary stays fixed during orbit, tilt and zoom. At and beyond 29 tiles the shaders discard fragments and world picking rejects hits. The [streaming margins](architecture.md#world-streaming) start loading the next region before it enters view.

[MapGround](../game/world/map_ground.gd) skips drawing fixed scenery when the nearest edge of its mesh bounds is more than 30 tiles from the player's rounded position. The extra tile covers rounding, and the bounds include the margin for wind. The check runs on attachment and when the player crosses a tile boundary. Only meshes painted entirely with the shared fade qualify. Keep moving models, overlays and custom materials out of this optimization. Restoring a mesh's render layers leaves its authored visibility, lights, sound and collision intact.

The terrain, [painted props](../game/world/paint.gdshaderinc) and route blend directly into the background color. Custom materials need a separate fade check. In the yard fixture, look west from (68, 9) and walk east past (69, 9) at maximum zoom out and a low camera angle. Check that the yard fades before its scenery leaves memory.

## Optional enhanced graphics

The [Graphics plugin](../game/graphics/graphics.gd) applies [live settings](settings-and-debug.md#graphics) within the Mobile renderer. It uses scene-owned shader overrides, the main scene's own environment and lights attached to the active map. See [internal UI plugins](architecture.md#internal-ui-plugins) for registration.

### Anti-aliasing

The Graphics tab selects one mode for the active viewport. **Off** is the default. **MSAA 2×** and **MSAA 4×** use `msaa_3d` to smooth polygon edges. The higher sample count costs more memory and bandwidth. **SMAA** uses `screen_space_aa` to smooth edges in the rendered image, which can soften fine pixel detail. The plugin restores the previous viewport settings when it leaves the scene.

### Cel shading

In **Settings → Graphics → Art style**, turn on **Cel shading** and look at the traveller beside the well. The [paint shader](../game/world/paint.gdshaderinc) groups the surfaces of the traveller, scenery and drops into three tones. Their orientation relative to a fixed daylight direction determines the tone, so orbiting the camera leaves the bands in place. The effect works indoors and with **Pixel textures** or **Cast shadows** off. Terrain, flames and marked lantern glass keep their usual paint.

**Cel intensity** controls both the tone contrast and the darkness of the outlines. The [outline shader](../game/graphics/post_process.gdshader) darkens the far side of visible depth changes, preserving thin foreground details. The lines fade towards the [streaming horizon](#streaming-horizon). Set **Outline thickness** to 0 px for bands alone. The gold [Player outline](#player-outline) behind scenery remains a separate setting.

### Daylight and shadows

With **Cast shadows** active, surface maps including the Asset Map use one [directional light](../game/graphics/sunlight.tscn) from the southwest. Its two shadow splits follow the camera. The shaders shift some painted light into direct daylight so open ground keeps its brightness. With the default settings, the traveller and props retain more painted fill than the ground. Roofs hidden by a cutaway still cast shadows, and lowered walls cast at full height. Furniture picking uses the roof cutaway state. An open-sided roof cuts away without muffling outdoor sounds. Dungeons have no daylight.

The [terrain shader](../game/world/grid.gdshader) scales the chosen shadow color by the floor's lightness, preserving grain and limiting each channel to its sunlit value. The swatch sets a tint, so the result varies with the surface and shadow intensity. Route and destination cues keep their own colors. Movement no longer adds a pool of light around the traveller.

Hooded spotlights use the same shadow intensity on every map. Only the traveller casts into these lights, using render layer 3, so the housing cannot block its own beam. The hearth, dining tables, altar, hatch and ladder use unshadowed omnidirectional lights. Zero intensity or switching off **Cast shadows** disables the sun and shadow maps while leaving local lights in place.

### Light bloom

Godot's environment glow softens bright glass and fire. The [paint shader](../game/world/paint.gdshaderinc) boosts only marked glass and flame faces. The glow pass uses screen brightness, so check new bright materials near lamps. Keep the traveller, loot highlights and route below the glow threshold. The destination corners use emission alone so direct light cannot push them over it.

For a new lantern, register its imported model and glass-bearing mesh in `_configure_lanterns()` alongside the [local light](#local-lights). Existing doors use `Portal`. Provisions, cellar steps and the cellar exit use `Model`. On those meshes reserve vertex colors with red above 0.64, green above 0.4 and blue below 0.205 for glass. Animated fire uses positive `UV2.y` on flame faces and the `flame` parameter from [Firelight](../game/world/village/firelight.gd).

### Contact shadows

A [shared floor mask](../game/graphics/contact_mask.gd) shades the base terrain around the supports of tables, chairs, beds, pews, the hearth, altar, well, roadside shrine, proving tree, abandoned cart, casks, sacks and provision shelves. It skips raised floors, the traveller, loot, doors and roofs. It works independently of daylight, including in the cellar.

To give a stationary village prop contact shadows, add its model name to `MODELS`. Keep the feet at local Y = 0 in the imported mesh. The mask samples edges with both ends within 5 cm of the base and fades out over 21 cm. Check the gaps between legs on the [Asset Map](ashwick.md#asset-map).

The mask batches changes as props appear or leave. One single-channel texture covers the visible props at up to 16 pixels per metre. Widely spaced props share a lower resolution to keep each side near or below 2048 pixels. Changing strength reuses the mask. Zero or off releases the texture.

Graphics keeps numeric floor samples for the listed immutable GLB models by submesh path. Other meshes keep their own samples. Returning to a layout with identical world-space samples reuses the mask pixels immediately. Moving or hiding furniture changes the samples even when the outer bounds stay the same. The two most recent eligible layouts can each keep up to 512 KiB of samples and pixels. No map, model or GPU texture is held by this cache.

### Ambient occlusion

On Mobile, the [camera shader](../game/graphics/post_process.gdshader) uses the visible depth buffer to estimate how much nearby geometry shelters a surface. It checks eight nearby points in the image. Their influence fades out by 35 cm in the world. Look at a door frame or the corners of a wall. Hidden and offscreen surfaces provide no depth samples, so the shading can change with the view.

The effect is weaker on upward-facing surfaces to leave room for [contact shadows](#contact-shadows). Those follow the supports of specific props even when their feet are hidden. Both settings work independently of cast shadows.

### Film grain

Film grain adds fine monochrome variation to the 3D image at screen-pixel scale. Its pattern changes 24 times per second during play and holds still while paused. Adjust its strength in Settings, then resume to see it move. The [surface brushwork](#pixel-materials) stays attached to the models and terrain at its original strength.

### Shared screen effects

Cel outlines, ambient occlusion and film grain share [one full-screen pass](../game/graphics/post_process.tscn) before the gold player outline and HUD. The quad follows the traveller across maps so the outline fade uses the same center as the terrain. Cost scales with screen resolution. The shader skips each inactive effect and the grain clock stops when grain is inactive. With all three inactive the whole pass stops, even if the cel bands remain visible.

### Future options

Color grading, water shaders and extra particles remain possible additions. For example, an orange sword could signal fire damage even with optional embers turned off. Keep essential cues and gameplay behavior independent of optional effects.

## Performance and integration

- Configure anti-aliasing through the viewport and glow through the environment. Use native effects where they fit. Reserve custom compositor work for effects that need it.
- Apply configuration when it changes. Register relevant objects as they enter the scene and release them when they leave. Avoid scanning the entire scene or polling every object for enabled modules each frame.
- Share meshes and materials where possible. Budget lights, shadows and particles across the visible scene. A room full of glowing candles can use far fewer actual lights than flames.
- Keep disabled enhancements idle. Avoid a separate render pass or viewport per object. Measure the cost of post-processing, shadows and intermediate textures on physical iPhones as well as desktops.

Evaluate Forward+ on desktop later if a desired feature justifies a second renderer. Preserve the Mobile baseline and compare identical scenes with enhancements on and off. Check frame cost alongside the visibility of targets, attack cues and safe ground.
