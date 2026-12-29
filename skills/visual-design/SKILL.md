---
name: visual-design
description: "Design, model or review Den of Evil characters, creatures, equipment, props, vegetation, architecture and terrain. Use for visual briefs, Blender work, materials, action feedback and in-game reviews. Match Ashwick's Pixel finish on realistically proportioned low-poly forms."
---

# Visual Design

**Use Ashwick's Pixel finish for all new and revised 3D game assets.** Keep realistic anatomy and construction in the low-poly mesh. Put the pixel art on the surfaces. Preserve smooth movement, full-resolution silhouettes, interface text and navigation cues.

Use the [village square](references/ashwick-square.png) to judge the traveller against earth, foliage and masonry. Use the [cottage interior](references/ashwick-cottage.png) for cloth and timber. [Launch Ashwick](../../docs/ashwick.md) to inspect the reference in motion. Every map uses the same traveller and defaults to Pixel. Check the underlying colors with **Pixel textures** off in Settings. The base game renders without scene lighting.

Use Blender for 3D work and follow the [Blender to Godot workflow](../../docs/graphics.md#blender-to-godot). Aim for a shape a player could draw from memory after seeing it once in motion. Give it a strong direction, a few broad planes and room around its most distinctive feature. Follow [World Mood](../world-mood/SKILL.md) for wear, colour, lighting and atmosphere.

## Set the scale

**Keep realistic geometry as polygons come out.** Start from a real example and its dimensions. Establish the weight-bearing structure, thicknesses, joints and openings before simplifying. Keep the span, taper and spacing of real parts. A grid footprint describes movement and can be much wider than the object.

- Use an anatomically proportioned person for scale. For a typical adult, roughly seven to eight head lengths is a useful starting check. Avoid a large round head, mitten hands and short limbs. Try the figure through the door, beside the chair and reaching across the table. Reserve deliberate distortion for a specific supernatural cause.
- Look across an ordinary house wall from above. Its thickness should resemble a timber frame with infill. At metre scale, start around 0.15–0.22 m for the wall body. Fit the posts, returns, jambs and roof to it. Keep both sides usable along the tile edge. Give a stone church thicker masonry where the load warrants it. Check both buildings again with roofs cut away.
- Trace a roof from ridge through rafters to posts or masonry. Seat the roof on the wall, support the chimney and let the ridge follow any sag. Size panes, lead strips, latches and boards against a hand. A few slender, correctly seated pieces can carry more information than thick decorative bands.
- Follow a tree from root flare to trunk, tapering branch forks and uneven sprays of leaves or needles. Keep gaps, uneven growth and broken ends. Avoid stacked cones and clusters of near-identical balls.

Start at the smallest intended game view beside a familiar asset. Identify what the player must recognise, its nearest lookalike and the difference that must survive. With no game camera, use a small three-quarter view and a view from above as provisional checks. Use overhead wildlife shots to judge recognition, turnarounds to check volume and wireframes to place edges. Keep the same simplicity when the asset fills the frame.

## Shape the silhouette

1. Block the main mass and draw a line through it. Choose where the weight sits and where the shape leads. Push the difference between wide and narrow, long and short, planted and reaching. Let a loaded cart sag over its axle or a runner's shoulders lead its feet.
2. Set one large stretch of uninterrupted contour against a short, decisive change. Bend a long neck in a few unequal spans. End a broad mantle in a stepped corner. Avoid evenly spaced kinks, spikes and scallops on every edge.
3. Give the identifying shape space. Open a wedge between forearm and waist, a gap between horn and back, or a clear arch under the axle. Rotate to the least flattering view. Adjust the pose, angle or surrounding shapes before changing scale.
4. Group small repeats into a single readable mass. Let a few tips escape where direction changes. A heavy fringe can hide a dog's eyes while its projecting muzzle and low ears still carry the expression.

## Keep the next action visible

Follow the [falling bricks in *Juice It or Lose It*](https://www.youtube.com/watch?v=Fy0aCDmgnxg&t=657s). Once something stops affecting play, let its motion settle and its contrast fall. Check a falling enemy beside a live attacker and a fresh drop. Can the player see the next wind-up and pick out the loot through the debris? Keep any remaining hazard or usable part distinct for as long as it matters.

Judge the effect at normal speed and play distance. Compare with the secondary motion removed. If an elaborate shatter only reads in slow motion, try a few directional fragments. Preserve the point of contact, the aim point and Ashwick's natural proportions. Avoid routine camera shake, elastic bodies and showers of particles.

## Spend polygons where the shape changes

- Start with a tapered box, wedge, plane or few-sided section. Add a section at a change of width, bend, contact or visible plane break. Keep long, simple spans between them. Preserve the edges needed for skinning, attachment, articulation and clean shading.
- Keep hard turns at a blade ridge, stone break or plate lip. Allow smooth shading across a simple cheek, flank or sleeve. Keep the angular outline. Avoid a field of random triangular highlights, blanket bevels and subdivision that rounds every corner.
- For cloth, span from the supports to the hem with broad panels. Add enough rows for the actual bend. Put a conspicuous split or notch at the free edge. A wireframe may have many faces across a cape that reads as one surface.
- Use the project's budget when supplied. Without one, compare adjacent assets at equal screen size. Remove a loop or part and compare the silhouette, shading and most extreme pose. Keep it only if the loss matters. Report measured triangles from a mesh separately from visual estimates. Never infer a triangle limit from a screenshot.

## Build the pixel surfaces

- **Match the scale.** Start at **14 surface pixels per metre**, as in the [Pixel shader](../../game/world/finish.gdshaderinc). Check adjacent objects at their actual size. A plank, a haft and a branch should share a pixel scale despite their different lengths. Preserve the same marks and scale when equipment moves from the ground to a hand.
- **Group the tones.** Start with broad material colours. Separate shadows, midtones and highlights into crisp clusters. Use restrained ordered dithering between nearby tones. Leave quiet areas around faces, grips and action cues. Avoid smooth airbrushed gradients, glossy highlights and all-over speckle.
- **Describe the material.** Break a sleeve's mud line into uneven steps. Catch a few pale pixels on a worn blade edge. Follow the grain of split boards, carry stone courses around corners and group needles into dark sprays. Keep a narrow joint visible with a single pixel where needed. Keep silhouettes, openings and load-bearing parts in the mesh.
- **Anchor the marks.** Use stable local coordinates for rigid pieces, UVs that follow deforming skin or clothing, and continuous ground coordinates across terrain seams. Keep the palette and dither fixed to the surface during movement and zoom. Avoid screen filters and voxel geometry.
- **Reuse the finish.** Follow the [shared material and inventory icon setup](../../docs/graphics.md#pixel-materials) and [Ashwick's mask conventions](../../docs/ashwick.md#edit-the-kit). Check the material in the destination scene. Keep pale stone below the brightest palette steps so wear remains visible. Reserve sharp highlights for small features such as keys and latches.

## Match the reference scale

Use the Albion Online studies below for silhouette and mesh simplification only. Follow Ashwick for the surface finish. Keep the project's natural proportions and invent original subjects and motifs.

| Study | Keep | Combine or omit |
| --- | --- | --- |
| [Knight](https://florco.artstation.com/projects/YBWP06) and [rogue](https://florco.artstation.com/projects/qemoVL) | Frame the face with the collar. Taper cuffs to the wrists and plant the boots under the load. | Group the shoulder layers. Leave the cape centre open. Let its hem or a hip cluster carry the detail. |
| [Mage and book](https://florco.artstation.com/projects/rJNX3m) | Wide brim over a narrow face, billowing sleeve into a pointed cuff. Give the book a thick cover, a page block, a hinge and a projecting ribbon. | Treat pages as a mass. Keep a turning leaf only if it moves or changes the outline. Omit printed lines and binding stitches. |
| Wildlife and mounts | Preserve the bird's neck against its compact body, the stag's spreading antler forks or the rhino's shoulder hump running into the horn. Seat the saddle over the rib cage. | Merge feathers into wings, paws into wedges and baggage into a few bundles. Drop individual scales, hairs and strap holes. |
| Ox cart and camp | Keep the loaded bed, thick wheel rim, open spokes and projecting shafts. Stretch the tent skin between a few leaning supports. | Group boards into panels and loads into heaps. Omit nails, rope fibres and repeated seams. |
| Palms, cliffs and distant buildings | Turn a trunk in long sections. Spread leaves in overlapping fans. Step rock shelves and group rooflines into larger masses. | Cut a few gaps in the canopy. Merge distant foliage, rubble and masonry. Leave clear ground around moving figures. |

## Check the result

Check the silhouette and plain shading for construction, then review the finished asset in **Pixel** beside a familiar asset at play distance. Walk, orbit and zoom. Check the reverse angle and any moving or alternate state. Watch for sliding grain, sparkling edges, missing joints and changes in pixel size across seams. Reduce surface contrast wherever it obscures the player, a wind-up, loot or the route.

- If it reads like a toy, check the plain grey model first. Compare head size, wall sections, frame widths, pitch, symmetry and repeated shapes with a real example. Fix the geometry before changing colour or lighting. If a necessary thin part disappears, simplify the shapes behind it or change the viewing angle.
- If it looks busy, merge repeated parts until the main sweep returns. On a cart wheel, preserve the hole between spokes before the bolts at the hub.
- If it looks brittle in motion, restore the bend or the contact with the ground. Take polygons back from an undisturbed span elsewhere.

For a brief, specify the dominant shape, the opening or turn to protect, where detail concentrates and what to omit. For a review, point to the failing view, name the smallest change and say what to compare afterwards. State which checks still need a mesh or playable scene.
