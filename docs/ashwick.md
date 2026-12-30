# Ashwick

Run `godot --path .` from the repository root with Godot 4.8. A new game starts in the square at (0, 0), just west of the well. Later launches resume the last saved location. Press **M** or select the folded map below the backpack to [change maps](world.md#choose-a-map).

## Walk the village

Coordinates give X then Z. North is decreasing Z. Click or tap the ground to walk. Select a closed door to open it or walk through an unlocked doorway. Inside, the roof disappears and the near walls lower as you [orbit](controls-and-camera.md#camera-behavior). The walls still block movement.

- **North** — Follow the paving from the nearly level square to the church door at (0, −7). Watch **Elevation** as the path rises about 85 cm and levels out at the threshold. The old stone church spans 11 × 13 tiles. A square belfry and steep, flared spire rise above the gabled porch. A tall, narrow window stands on each side of the porch, and two lanterns flank the plain timber door. Walk up the aisle and select the altar to extinguish or relight all six candles flanking the cross. Wax runs down the shorter candles into worn bronze cups.
- **Right of the church door** — An empty hangman’s rope sways gently in the breeze beneath the bare ash at (6, −4). You can walk under the branch on the way from the well.
- **Northwest** — Take the gap in the palings west of the church. The cemetery shares the church’s rise. Look for thirteen upright, leaning, sunken and ivy-covered markers. A spade and a pile of fresh earth stand beside the empty grave at (−13, −10).
- **Southeast of the well** — Look for the abandoned cart at (5, 4), just north of the palings. The wheel nearest the fence has collapsed. Walk along the north side to see the surviving wheel and the empty bed.
- **Around the square** — Five houses have beds, lit hearths, plain wooden shutters and different roofs and chimney positions. Look for repairs on the western cottage and a slate roof to the northeast. Follow the short lane east past the well, then round the weaver’s house to the south. The blacksmith’s pergola shelters a forge, an anvil, crates and two barrels. Step between the posts to see the slats disappear above the anvil. They return when you step out.
- **Smithy yard** — Walk southeast from the anvil toward the woods. At the eastern edge of the yard (14, 8), a tree stands cut down to half its height. The crossed blade marks face north toward the workshop. The smith used it to test new weapons.
- **South** — Two side paths lead off the main trail to the L-shaped houses. Turn west to the east-facing timber door at (−8, 14). A plank partition separates the long table from a bedroom with two beds in the north wing. The eastern path leads to the stone house at (8, 11). Its east wing holds a single bed, a table and a chair behind a stone partition. The plain wooden bedroom doors open from either side. Both rooms share the roof cutaway, and the recessed yard stays outdoors.
- **Southern entrance** — Follow the trail south between the two houses. At (−2, 19) a small shrine stands on the west verge. Approach from the woods to see a small carving of Mary beneath a simple plank roof. Stones brace the single post, which bears a wooden cross.
- **Beyond the lanes** — Continue south past the shrine. The trail bends west past the birches and fades into the woodland track near (0, 37). The 97 × 97 map spans the central commons and four [streamed woodland regions](architecture.md#world-streaming). The woods contain 823 trees, including bare ash, birch, cedar and two kinds of pine. Low briars and tall junipers line the woodland margins. The ground rises and falls gently between the level house floors and through the surrounding woods.

At the church, listen for the latch and watch the lanterns dip as the door opens. Close it, then right-click or hold and choose **Lock**. Select the door again. The lock shakes and rattles while the door stays shut. Choose **Unlock** from the menu, then walk into the church to open the door automatically.

Step inside any house to [sit at the table, lie down or tend the fire](interactions.md#chairs-beds-candles-and-fireplaces). In the western cottage, sit beside the quilted bed, then select the table to put out the candle. Watch the smoke rise from the wick. Select the table again to see the flame flare and settle. The fire across the room keeps burning.

The [three village themes](audio.md#ashwick) play in changing order with quiet stretches between them. Adjust **Music** and **Effects** separately in Settings.

## Storage cellar

From the well, follow the paving west to the east-facing cottage door at (−8, 1). Inside, look beside the cask on the north wall. Click or tap the hatch at (−10, −1) to **Enter**. You approach from (−10, 0) and arrive at (0, −1) in the 9 × 7 storeroom. The chest is west of the ladder, among shelves, sacks and barrels.

Select the chest to **Open** it. A little dust lifts from the rim as the lid rises. Walk away to leave the lid up, then right-click or hold the chest and choose **Search**. The panels reopen without moving the lid or raising more dust.

The previously empty chest (`stores_chest`) starts with **three coins and one coil of rope** if it has no saved record. A saved empty chest stays empty, and any items you stored keep their slots. A removed chest stays removed.

Click or tap the coins, then drag the rope into Inventory. Watch the receiving slots and listen for the different sounds. You can also use **Take All**. Close the chest and [drop the rope](items-and-loot.md#ground-items-and-pickups), then select the coil on the floor to **Take** it again.

Select the ladder at (0, −2) to **Exit** beside the hatch. [Save and Exit](settings-and-debug.md#save-and-exit) inside to resume downstairs with the same chest contents and return route. Choosing **Ashwick** through Maps takes you to the square instead.

## Asset Map

Choose **M → Asset Map** to compare 223 samples under the same lighting and Pixel finish as the village. The camera faces north on entry. Turn on **Grid** in [Settings](settings-and-debug.md#display-switches) to count the clear tiles between samples. Zoom out or walk along a band to see the rest of a row.

| From the starting aisle | Rows in walking order |
| --- | --- |
| West | Walk left from the starting aisle. The blacksmith, merchant and priest stand west of the doors. Five tiles north of them, the skeleton mage, archer, sword-and-shield warrior and two-handed mace wielder stand west of the grass. Four tiles farther north, the zombies progress from a freshly turned walker to a decayed walker with exposed ribs and a torso-only crawler. All ten characters are rigged and displayed in their rest poses. |
| Southwest | The [glove displays](#gloves) start directly south of the villagers, west of the beds. |
| Immediately ahead | From left to right, the timber house, plaster house, church, stone house and bedroom doors. Open each one, walk through and close it from the other side. |
| Farther north | Grass clumps and patches, bushes, trees, then seven roofs including the cellar ceiling. Compare the plain ash and the ash with the rope side by side. Find the proving tree at (22, −18) just east of the cedar. Step beneath the roofs to check the cutaway. |
| East | Walk right along the starting aisle. The [headgear](#headgear) is on the north side and the [body armor](#body-armor) is on the south side. Continue north past the headgear to see the [pants](#pants) east of the proving tree. Each group has 15 designs in three rows facing south. |
| South | Furniture, gravestones and the open grave, storage, small items, the shrine at (−21, 20) just west of the cart, other outdoor fittings, the smithy, hatch and ladder, then wall panels including both bedroom partitions. Continue south for the [boots](#boots), [belts](#belts) and [wooden and iron weapons and shields](#weapons-and-shields). |

In the first row south, try both beds and the chair, then put out and relight the altar candles, the three table candles and the fireplace. Each light is independent of those in the village. Try opening and closing the storage chest. The small items, hatch and ladder are display samples. Use the [western cottage](#storage-cellar) for the actual trip downstairs. Choose **M → Ashwick** to return to the square.

### Boots

Walk south past the last wall samples to (0, 46). Each material has a row of five separate travellers facing south, with three clear tiles between rows and between models. The same plain tunic and trousers keep the boot cuffs visible. Turn the camera to compare the soles, heel repairs and shin guards.

| Row | From west to east at X = −8, −4, 0, 4 and 8 |
| --- | --- |
| Cloth · Z = 45 | Archive Slippers, Fen Boots, Cantor’s Boots, Vestry Shoes, Pilgrim’s Boots |
| Leather · Z = 49 | Fellwalker Boots, Mirehide Boots, Hartpath Boots, Otterbank Boots, Charburner Boots |
| Iron · Z = 53 | Coal Porter’s Boots, Sapper’s Splints, Quarry Greaves, Tinker’s Treads, Ferry Guard Boots |

### Belts

Continue south past the boots to (0, 59). The cloth belts come first, followed by leather and iron. Each belt has its own traveller in the same plain tunic, trousers and boots. There are three clear tiles between models and between rows. Walk around the rows to see how the sashes tie, where the hunting gear hangs and how the straps hold the salvaged iron in place.

| Row | From west to east at X = −8, −4, 0, 4 and 8 |
| --- | --- |
| Cloth · Z = 58 | Archive Sash, Fen Cord, Cantor’s Girdle, Vestry Apron, Pilgrim’s Sash |
| Leather · Z = 62 | Tracker’s Belt, Briar Sling, Fletcher’s Belt, Fallow Girdle, Rookery Belt |
| Iron · Z = 66 | Buckled Girth, Chain Keeper, Sentry’s Belt, Rivet Strap, Latch Belt |

### Weapons and shields

Walk south past the last belt row to find the wooden weapons at X = 0. Continue south along X = 2 to compare the iron designs. Each traveller holds one item. Three clear tiles separate the travellers in a row and the rows themselves.

| Item | Wooden row | Iron row | Iron designs from west to east | Grip |
| --- | --- | --- | --- | --- |
| Club | Z = 70 | Z = 98 | Banded club, flanged club | Right hand |
| One-handed sword | Z = 74 | Z = 102 | Straight sword, falchion | Right hand |
| Small shield | Z = 78 | Z = 106 | Round buckler | Left hand |
| Large shield | Z = 82 | Z = 110 | Arched shield, kite shield, wall shield | Left hand |
| Two-handed hammer | Z = 86 | Z = 114 | Cross-peen hammer, quarry sledge | Both hands |
| Dagger | Z = 90 | Z = 118 | Clip-point dagger, rondel dagger | Right hand |
| One-handed axe | Z = 94 | Z = 122 | Bearded axe, crescent axe | Right hand |
| Two-handed axe | Z = 126 | Z = 130 | Long iron axe | Both hands |
| Two-handed sword | Z = 134 | Z = 138 | Longsword | Both hands |
| Spear | Z = 142 | Z = 146 | Leaf-shaped spearhead | Both hands |

At (4, 110) the kite shield curves over the shoulder and tapers to a point below the knee. Compare it with the broad wall shield at (8, 110). Orbit behind the shields to see the grips and bracing. Follow the two-handed axes south to the wooden practice sword and the iron longsword at X = 0. Both swords use a closer grip than the axes. Continue south to compare the fire-hardened wooden point with the socketed iron spearhead.

### Gloves

Walk west from the starting aisle to the villagers, then turn south to (−22, 4). The cloth gloves are on the first band. Continue south for leather and iron. All 15 travellers wear plain trousers and boots with their forearms uncovered. Orbit to compare the finger openings, palm repairs and the guards on the backs of the hands. The archer’s longer guard protects the bow arm.

| Row | From west to east at X = −38, −34, −30, −26 and −22 |
| --- | --- |
| Cloth · Z = 3 | Ink Gloves, Fen Bindings, Cantor’s Mitts, Vestry Gloves, Pilgrim’s Wraps |
| Leather · Z = 8 | Bowyer’s Wraps, Briar Mitts, Stringhand Guards, Snarer’s Gloves, Rookhide Gloves |
| Iron · Z = 12 | Knocker Mitts, Nailer’s Splints, Catcher’s Guards, Cartwright’s Scales, Dented Vambraces |

### Pants

Head northeast to (26, −15) for the front of the iron row. Look north for the leather and cloth rows. Each traveller wears the same boots with no tunic or belt covering the waistband. Walk between the rows to see how the worn fabric, hide and salvaged plates sit over the knees and meet the boots.

| Row | From west to east at X = 26, 29, 32, 35 and 38 |
| --- | --- |
| Cloth · Z = −24 | Archive Breeches, Fen Hose, Cantor’s Split Skirt, Vestry Trousers, Pilgrim’s Wrap |
| Leather · Z = −20 | Switchback Breeches, Brushguard Chaps, Hindtrack Leggings, Trapper Slops, Crowstep Trousers |
| Iron · Z = −16 | Watchman’s Kneeguards, Ditch Splints, Gatehouse Cuisses, Scrapyard Scales, Breach Tassets |

### Headgear

Walk east to (21, 0) for the front of the iron row. Walk north between the displays to compare the leather and cloth pieces. Each traveller wears the same tunic, trousers and boots. Orbit above the rows for the different crowns and brims, then look behind the models for worn folds, ties and neck guards.

| Row | From west to east at X = 21, 25, 29, 33 and 37 |
| --- | --- |
| Cloth · Z = −12 | Ash Hood, Crooked Felt, Winding Linen, Reader’s Cap, Marsh Veil |
| Leather · Z = −8 | Warren Cap, Roebuck Hat, Lamplighter Coif, Frostline Cap, Poacher Hood |
| Iron · Z = −3 | Watch Cap, Gate Nasal, Riveted Coif, Dented Kettle, Warden’s Sallet |

### Body armor

All 15 pieces are low-level gear. Look for faded cloth with hand-sewn repairs, scuffed hide and mismatched iron plates. The cut of a sleeve or the shape of a shoulder should make each piece recognizable even where the dye has worn away.

In the southeast display, each traveller wears one body piece with the same trousers and boots. Walk across the front of a row to compare the collars and sleeves. Orbit behind the models to see their fastenings and back panels.

| Row | From west to east at X = 21, 25, 29, 33 and 37 |
| --- | --- |
| Cloth · Z = 3 | Starless Vigil, Cinder Cantor, Ossuary Reader, Fen Oracle, Thorn Penitent |
| Leather · Z = 8 | Bellstrap Jerkin, Yew Watch Coat, Oxblood Jack, Shearling Mantle, Nightjar Harness |
| Iron · Z = 12 | Bell Guard, Breach Ward, Reliquary, Cinder Scale, Pallbearer |

## Pixel finish

The [Pixel finish](../skills/visual-design/SKILL.md) uses a limited palette, dithered transitions and square marks at 14 pixels per metre. Turn off **Pixel textures** in [Settings → Graphics](settings-and-debug.md#graphics) to see the underlying colors. The choice carries over to every map. The interface and route stay at display resolution either way.

To inspect the finish, leave **Pixel textures** on and turn off **Grid**. Orbit the traveller in the square and beside the hearth to check that the marks stay on the cloth and stone as the camera moves.

## Edit the kit

The [map](../game/world/ashwick.tres) defines regions and sound cues. Edit the [village](../game/world/village/ashwick_layout.gd) and [cellar](../game/world/village/ashwick_cellar.gd) placements in their scripts. The [shared plan](../game/world/village/village_plan.gd) builds ordinary `MapPlacement` resources when the definition loads. Keep door, stair, entrance and chest IDs stable for saves. Rotate each house as a unit and align its hearth with the chimney. Keep the thresholds level and leave the worn paths through the commons clear of grass. The church uses the same asymmetric `chapel_front` panel on both sides of the porch. Face the western panel north and the eastern one south to place the windows near the outer corners.

The [shrine](../art/blender/world/village/marian_shrine.blend) and [proving tree](../art/blender/world/village/proving_tree.blend) each block one tile and have no actions. The shrine faces south on both maps. The tree faces north in the smithy yard and south on the Asset Map.

Set `align_to_ground` on a scenery placement to tilt the model to the slope at its centre. The [cart](../art/blender/world/village/abandoned_cart.blend) faces west and blocks the same 3 × 2 tiles whether tilted in the village or level on the Asset Map, just west of the fence sample.

Use [placement kinds](../game/world/map_placement.gd) `CHAIR` (1 × 1), `BED` (1 × 2), `CANDLE_TABLE` (1, 2 or 3 tiles wide by 1 deep), `ALTAR` (3 × 1) and `HEARTH` (2 × 1) for working furnishings. These sizes face south. Swap the dimensions for east or west. Leave a reachable tile beside each chair, bed, table and altar and in front of each hearth. Keep light IDs such as `high_altar`, `cottage_table` and `cottage_hearth` stable so saved states survive layout edits.

Ashwick references [Godot assets](../game/world/village/) exported from the [Blender sources](../art/blender/world/village/). Follow the [export and import workflow](graphics.md#blender-to-godot). A wall panel faces local +Z in Godot. Its edge lies half a tile outward from the row of interior tile centres. Use a matching `roof_id` for walls that cut away.

The [full-body characters](../art/blender/characters/) share a 22-bone hierarchy, with extra bones for held items. The [crawler](../art/blender/characters/zombie_crawler.blend) has a 14-bone upper body rig with a separate jaw. Its spine connects directly to the root. Select `Rig` in Blender and enable viewport overlays to pose the bones. For a two-handed grip, pose the right hand with the mace and match the left hand to the shaft.

The [weapon and shield previews](../game/characters/weapons/) pair a standalone item with one of four poses of the traveller. Edit the [grips and items in Blender](../art/blender/characters/weapons/). Place the item origin at the centre of the gripping palm. Export the item on its own and the posed traveller with the grip bones on the rig. The item's Godot scene inherits `grip_main.tscn`, `grip_off.tscn`, `grip_two_handed.tscn` or `grip_two_handed_sword.tscn`. Instance its GLB under the `Grip` bone attachment with an identity transform.

Use `Grip.R` under `Hand.R` for the club, sword, dagger, axe, hammer and spear. Use `Grip.L` under `Hand.L` for shields. Attach a two-handed weapon once at the right hand. On two-handed axes, hammers and spears, the left palm sits 34 cm along the shaft toward the head (local +Y in Godot). On swords the right hand leads at the guard and the left palm sits 16 cm toward the pommel (local −Y).

The [traveller](../art/blender/characters/ashwick_traveller.blend) starts in a linen wrap. Keep the hidden clothing meshes in the GLB export. The [player figure](../game/characters/player_figure.gd) uses `set_garment_visible()` to show the fitted parts and hide what they cover. `Hood` includes the shoulder mantle. The other pieces are `Tunic`, `Belt` with its purse, `Trousers`, `Boots` and `Gloves` with wrist guards. Preserve both `Seated` and `Reclining` shape keys on every part and use them with the rig at rest.

Fit each piece on the traveller’s rest rig. Export only the rig and one skinned mesh with both shape keys. Inherit the corresponding `preview.tscn` and assign the GLB to the listed property. The figure reuses the garment node and its skeleton, replacing just the mesh and skin. Place the preview facing north to turn the traveller’s −Z front toward the south.

| Blender source | Mesh | Preview scene | Property | Garment |
| --- | --- | --- | --- | --- |
| [Belts](../art/blender/characters/belts/) | `Belt` | [Belt preview](../game/characters/belts/preview.tscn) | `belt` | `Belt`, with the tunic and trousers visible |
| [Boots](../art/blender/characters/boots/) | `Boots` | [Boot preview](../game/characters/boots/preview.tscn) | `boots` | `Boots`, with `BodyFeet` hidden |
| [Gloves](../art/blender/characters/gloves/) | `Gloves` | [Glove preview](../game/characters/gloves/preview.tscn) | `gloves` | `Gloves`, with `BodyHands` hidden |
| [Pants](../art/blender/characters/pants/) | `Pants` | [Pants preview](../game/characters/pants/preview.tscn) | `pants` | `Trousers`, with `BodyWrap` and `BodyLegs` hidden |
| [Headgear](../art/blender/characters/headgear/) | `Headgear` | [Headgear preview](../game/characters/headgear/preview.tscn) | `headgear` | `Hood`, with `BodyHair` hidden |
| [Body armor](../art/blender/characters/armor/) | `Armor` | [Armor preview](../game/characters/armor/preview.tscn) | `body_armor` | `Tunic`, with `BodyTorso` hidden |

Each belt replaces the whole original belt, including its purse. Fit the band over the tunic and keep hanging ends and pouches clear of the hands in all three poses.

The boot mesh includes both feet. Fit the tops to the ends of the trousers in all three poses. Check the soles against level ground when standing and seated.

The glove mesh includes both hands. Keep any exposed fingers or palms on that mesh so the skin stays visible when the figure hides its bare hands. Check wrist joins and finger contact with the trousers in the seated pose.

For an L, set `roof_sections` to the hall and wing rectangles relative to the northwest corner of the entire roof. The village layout rotates both sections with the house. Each bedroom has three one-tile edge panels with `interior_wall` enabled and a door that swings into the hall. Roof coverage on both sides lets the panels lower when they stand between the camera and the player. Keep the two door IDs `byre_bedroom` and `spinney_bedroom` stable across edits.

The open grave occupies three tiles by three. Its origin sits at the bottom of a 1.35 m recess in the [commons](../art/blender/world/village/commons.blend) and the [display floor](../art/blender/world/asset_map.blend). Move the hollow with the model to keep the soil lip flush with the ground.

The [woodland layout](../game/world/village/ashwick_woods.gd) starts at (−48, −48). Edit `ROWS` for trees, shrubs and individual tufts. The `GROUND` layer covers 7,166 tiles with dark grass. Use `+` for thick grass, outward arrows for edges and `1` through `4` for corners opening southeast, northeast, northwest and southwest. A dot leaves the tile clear. The [forest floor](../game/world/village/forest_floor.gd) samples the terrain height at each tile and groups the three patch meshes into region-owned `MultiMesh` batches in 12 × 12 areas. Grass needs no collision or saved state.

The [church ash](../game/world/village/ash_with_rope.tscn) pairs the ordinary [ash](../game/world/village/ash.glb) with a separate [rope](../game/world/village/hangmans_rope.glb). The church places the whole scene as one scenery tile, leaving a dot in `ROWS` so no second tree grows there. Both pieces rotate, stream in and unload together.

To fit another branch, move the whole rope instance by its attachment point. The [Blender animation](../art/blender/world/village/hangmans_rope.blend) swings only `HangingLoop`, leaving the wraps on the branch stationary. Keep the action name `Sway-loop` so Godot imports it as a repeating `Sway` clip. The scene’s `AnimationPlayer` plays it automatically in Ashwick and on the Asset Map. Opening Settings or Maps pauses the motion.

The placement grid blocks each tree trunk. Leave generated mesh physics off for trees so the player can select the ground beneath overhanging branches. Keep pavers and cloth below the 15 mm route ribbon and leave the four destination corners clear.

Keep the plain pigment in vertex RGB. For opaque kit pieces, vertex alpha selects shingles (0.25), masonry (0.5), timber (0.75) or general brushwork (1). Panel UVs span the cut face. On the commons terrain, U selects earth (0), flagstones (0.5) or floorboards (1). This leaves terrain alpha available for the standard road mask.

All maps use the [shared finish shader](../game/world/finish.gdshaderinc) and [brushwork.png](../game/world/brushwork.png). Red carries brush marks, green wood grain, blue stone courses and alpha gravel. Keep the four masks linear, with mipmaps enabled and alpha border correction disabled.

### Maintain the display

When adding, replacing or retiring a reusable world object, update the [Asset Map placements](../game/world/asset_map.tres) in the same change. Use the same models, [lights](graphics.md#local-lights) and interactions as the game. Keep terrain regions and test fixtures out. Group each family on one horizontal row with at least two clear tiles between samples, including overhanging branches and eaves. Extend the [floor bands](../art/blender/world/asset_map.blend) and re-export the floor if needed.

Inspect the changed rows in **M → Asset Map**. Run `godot --headless --script res://tests/run.gd -- ashwick ashwick_journey furniture_hearth` from the repository root.
