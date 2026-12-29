# Visual design and rendering

Start with Godot 4's **Mobile renderer** on Windows, macOS and iOS. The initial game uses simple low-poly geometry, basic lighting and no post-processing. It must remain readable and playable with all optional graphics enhancements disabled.

## Frame rate targets

Aim for **at least a stable 60 FPS on every supported platform** and **a stable 120 FPS on desktop**. These are sustained gameplay targets, including busy fights and traversal.

| Target | Platforms | Time per frame |
| --- | --- | ---: |
| 60 FPS minimum | Windows, macOS and iOS | 16.67 ms |
| 120 FPS desktop goal | Windows and macOS | 8.33 ms |

Check frame pacing and repeated slow frames throughout play. A high average can hide stutters. Report the desktop goal separately from the minimum. Keep the [simulation step](navigation.md#timing) independent of rendering so movement, attack timing and cooldowns stay the same at both rates.

## Art direction

Follow [Visual Design](../skills/visual-design/SKILL.md) for all visible assets. Favor distinctive silhouettes, broad planes, sparse geometry and nearly textureless surfaces. Check recognition at play distance, at the smallest view and from different camera angles. A tool on the ground and the same tool in a character's hand should share shape, scale and level of detail.

The [character designer](../.codex/agents/character_designer.toml) owns figures and carried equipment. The [environment designer](../.codex/agents/environment_designer.toml) owns scenery and placed props. Preserve the [logical footprint](grid-and-occupancy.md) and make traversable openings, usable objects and threats legible in the base view.

## Blender to Godot

Use **Blender** to block out, model, shade, rig and animate 3D assets. Use **Godot** for scene assembly, lighting, collision, gameplay and animation playback.

1. Keep the editable `.blend` file under `art/blender/`, mirroring the asset's path relative to `game/`. The folder's `.gdignore` keeps source files out of Godot's import process.
2. Export glTF Binary (`.glb`) beside the Godot scene that uses it. For example, export `art/blender/world/lantern.blend` to `game/world/lantern.glb`. Track the source, export and Godot's `.glb.import` settings together so the game can run without Blender.
3. Instance the export in a Godot scene. Keep gameplay nodes and scripts in that scene so re-exporting preserves them. Check scale, facing, pivot, materials and any attachments or animation clips from the game camera.

### Yard terrain

1. Edit each [region](world.md#walk-the-east-road) in Blender at its world coordinates. The sources are [terrain](../art/blender/world/terrain.blend), [toll_approach](../art/blender/world/toll_approach.blend), [toll_road](../art/blender/world/toll_road.blend) and [east_road](../art/blender/world/east_road.blend). Export each to the matching `.glb` under `game/world/`. Keep one mesh named `Terrain` with transforms applied and one indexed triangle surface.
2. Keep the outer edges on half-integer tile boundaries. Sample one height every half tile along both axes, including the edges. The original yard has 131 × 131 samples and each road piece has 33 × 35. Match heights, normals and vertex colors along shared edges. Split every quad along the same diagonal, from its minimum X and Z corner to its maximum X and Z corner in Godot coordinates.
3. Keep mesh compression and LOD generation off. In Advanced Import Settings, enable **Generate Physics** on `Terrain` with a static body and triangle mesh shape. Assign [import_terrain.gd](../game/world/import_terrain.gd) as the import script. After changing only the script, select all affected meshes and click **Reimport**.
4. Check for import errors. Walk across slopes and click near each boundary. Verify the player, route line and destination marker follow the surface, and that walls, doorways and the chest sit level on their pads.

The importer validates the triangle grid, stores tile bounds and full-precision sample heights in the scene and replaces the generated triangle shape with one native `HeightMapShape3D` on the static body. A quarter turn and uniform half-tile scale match Godot's heightmap diagonals to the original mesh. This avoids constructing a large triangle collision tree as regions load. Earlier triangle imports still work. Check `Terrain` and its collision in the imported scene after reimporting.

Export the vertex color attribute as `COLOR_0`. RGB carries the ground color and alpha controls the [cart track](../game/world/grid.gdshader), with 1 preserving the original color and 0 giving full coverage. Enable `show_road` on the map definition to reveal it. [Toll Fork](world.md#try-the-second-layout) leaves it off. Check the joins with **Grid** both on and off.

### Raised terrain

Export [bridge.blend](../art/blender/world/bridge.blend) to [bridge.glb](../game/world/bridge.glb) with three sibling meshes. Use the same terrain import script and half-tile grid as the road. Keep the mesh names used by [picking](../game/main.gd).

| Mesh | Import and role |
| --- | --- |
| `Terrain` | Generate static triangle physics. The importer bakes a native heightmap for the ramps and deck. The bridge has 3 × 27 samples, from Z = 3.5 to 16.5. Both ends meet the road at +1.50 and the span runs level at +4.00 from Z = 7.5 to 12.5. |
| `Supports` | Generate static triangle physics and keep that shape. Fit the masonry inside the [blocked ground footprint](world.md#add-a-raised-surface). Picking samples just inside the hit face. |
| `Structure` | Leave decorative beams and trim free of collision. |

The map shares one [grid material](../game/world/grid.gdshader). Each `Terrain` mesh stores its own `surface_layer` instance uniform. Shared player, hover and destination layers limit contact shadows and highlights to the correct floor. The player's height and the route ribbon follow the terrain through the midpoint of each join.

The [cutaway](../game/world/overpass.gdshaderinc) clears a small area above the player's head on elevated scenery and the route. Keep its projection and height threshold in sync with `Main._cutaway()`. A ray resumes just beyond a hidden face so another visible face on the same body can still be selected. Near mesh seams, matching hits on opposite sides of the pointer can recover a missed deck triangle. Check the [bridge](world.md#cross-the-bridge) at low, oblique and overhead angles after reimporting.

### Interactive models

For the yard's static walls, pillars and rocks, enable **Generate Physics** in the mesh's advanced import settings with a static body and triangle mesh shape. This supplies the picking geometry. The grid still determines movement and which edges block passage. Leave decorative items such as the rope free of picking shapes so clicks reach the ground.

For chests, doors and [vault stairs](#vault-models), assign [import_interactable.gd](../game/world/import_interactable.gd) as the import script. It stores one triangle picking shape on each distinct mesh, including moving parts. [InteractableView](../game/world/interactable_view.gd) shares these shapes between instances and builds a missing shape once for older imports. Each view retains its own collision nodes, transforms, visibility and animation, so opening one chest leaves the others unchanged.

Static props need no animation. The yard's animated views sample a non-looping `Open` clip on the model's `AnimationPlayer` using simulation progress, reversing it to close.

The chest export has sibling meshes `Body` and `Lid`. The lid pivots at its hinge over 0.30 seconds. Both door exports have a `Leaf` mesh with a `Leaf/Lock` child and a 0.20-second swing. The lock is visible and pickable only while locked.

### Vault models

Export [watch_vault.blend](../art/blender/world/watch_vault.blend) to [watch_vault.glb](../game/world/watch_vault.glb) with the [terrain import settings](#yard-terrain). The flat 11 × 11 floor has 23 × 23 samples at Y = 0. Keep the walls, divider, chest and exit in the [map definition](../game/world/watch_vault.tres).

Export [vault_west.blend](../art/blender/world/obstacles/vault_west.blend) and [vault_east.blend](../art/blender/world/obstacles/vault_east.blend) to the matching `.glb` files in `game/world/obstacles/`. Center each static arch on one tile with its front toward local +Z in Godot. Use the [interactive model importer](#interactive-models) so the gold caps are pickable. Each [link](world.md#link-a-dungeon) reuses the same model inside and out. Check that the single west cap and twin east caps remain visible above the player at a low camera angle and that tapping either east cap selects the stairs.

### Streaming horizon

The [shared fade](../game/world/horizon.gdshaderinc) uses horizontal distance from the interpolated player position. Terrain, grid lines, the route and painted props keep their colors through 22 tiles and blend into the environment background by 29 tiles. The boundary stays fixed during orbit, tilt and zoom. At and beyond 29 tiles the shaders discard fragments and world picking rejects hits. The [streaming margins](architecture.md#world-streaming) start loading the next region before it enters view.

The terrain and [painted props](../game/world/paint.gdshaderinc) use Godot's spatial shader `FOG` output. The unshaded route mixes its tint directly. The map shares prop materials by roughness, culling mode and cutaway behavior. Keep the current matte vertex palette opaque, nonmetallic and untextured, with white albedo and color in `COLOR_0`. Other materials can retain their own shaders and need a separate fade check. Look west from (68, 9) and walk east past (69, 9) at maximum zoom out and a low camera angle. Check that the yard fades before its scenery leaves memory.

## Optional enhanced graphics

An internal graphics module can improve existing scenes and items. It can use Godot's rendering facilities directly. The renderer is chosen at startup. Enhanced graphics settings can change supported effects within that renderer.

| Area | Initial presentation | Possible enhancements |
| --- | --- | --- |
| Geometry and edges | Shared low-poly models, anti-aliasing off | Configurable anti-aliasing |
| Light and color | Basic lighting and materials | Bloom, dynamic lights, shadows, color grading |
| Surfaces and atmosphere | Simple surfaces, minimal atmosphere | Water shaders, atmospheric effects, ambient occlusion where supported |
| Item and ability effects | Essential visual cues | Extra particles, trails and other effects |

For example, a sword can use an orange material to identify fire damage in the base view. The optional module can use the same material properties to add bloom, embers or a nearby light. Other objects using those properties can benefit too. Equipping, dropping or attacking with the sword follows identical gameplay rules in both modes.

## Performance and integration

- Configure anti-aliasing through the viewport and glow through the environment. Use native effects where they fit. Reserve custom compositor work for effects that need it.
- Apply configuration when it changes. Register relevant objects as they enter the scene and release them when they leave. Avoid scanning the entire scene or polling every object for enabled modules each frame.
- Share meshes and materials where possible. Budget lights, shadows and particles across the visible scene. A room full of glowing candles can use far fewer actual lights than flames.
- Keep disabled enhancements idle. Avoid a separate render pass or viewport per object. Measure the cost of post-processing, shadows and intermediate textures on physical iPhones as well as desktops.

Evaluate Forward+ on desktop later if a desired feature justifies a second renderer. Preserve the Mobile baseline and compare identical scenes with enhancements on and off. Check frame cost alongside the visibility of targets, attack cues and safe ground.
