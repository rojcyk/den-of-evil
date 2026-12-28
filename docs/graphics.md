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

1. Edit [terrain.blend](../art/blender/world/terrain.blend) and re-export it to [game/world/terrain.glb](../game/world/terrain.glb). Keep one mesh named `Terrain` with transforms applied and one indexed triangle surface.
2. Keep the outer edges on half-integer tile boundaries. Sample one height every half tile along both axes, including the edges. The [current yard](world.md#playable-test-yard) has 131 × 131 samples. Split every quad along the same diagonal, from its minimum X and Z corner to its maximum X and Z corner in Godot coordinates.
3. Keep mesh compression and LOD generation off. In Advanced Import Settings, enable **Generate Physics** on `Terrain` with a static body and triangle mesh shape for picking. The [import script](../game/world/import_terrain.gd) validates the mesh and stores the tile bounds and heights in the imported scene. No separate height file is needed. After changing only the import script, select `terrain.glb` and click **Reimport**.
4. Check for import errors. Walk across slopes and click near each boundary. Verify the player, route line and destination marker follow the surface, and that walls, doorways and the chest sit level on their pads.

### Interactive models

For the yard's static walls, pillars and rocks, enable **Generate Physics** in the mesh's advanced import settings with a static body and triangle mesh shape. This supplies the picking geometry. The grid still determines movement and which edges block passage. Leave decorative items such as the rope free of picking shapes so clicks reach the ground.

[InteractableView](../game/world/interactable_view.gd) builds one triangle picking shape per immutable imported mesh and caches it on that mesh for the resource's lifetime. Instances share the shape. Each view retains its own collision nodes, transforms, visibility and animation, so opening one chest leaves the others unchanged.

Static props need no animation. The yard's animated views sample a non-looping `Open` clip on the model's `AnimationPlayer` using simulation progress, reversing it to close.

The chest export has sibling meshes `Body` and `Lid`. The lid pivots at its hinge over 0.30 seconds. Both door exports have a `Leaf` mesh with a `Leaf/Lock` child and a 0.20-second swing. The lock is visible and pickable only while locked.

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
