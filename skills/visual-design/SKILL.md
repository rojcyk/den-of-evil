---
name: visual-design
description: "Design, model or review Den of Evil characters, creatures, equipment, props, vegetation and architecture at the same low-poly fidelity. Use for visual briefs, concept prompts, blockouts, mesh simplification and art reviews. Focus on silhouette, proportion, sparse geometry and nearly textureless surfaces."
---

# Visual Design

Use Blender for 3D design work. Follow the [Blender to Godot workflow](../../docs/graphics.md#blender-to-godot) when creating or revising assets.

Aim for a shape a player could draw from memory after seeing it once in motion. Give it a strong direction, a few broad planes and room around its most distinctive feature. Keep large surfaces almost bare, even in close views. Leave palette, lighting and mood to the brief.

## Set the scale

Start at the smallest intended game view beside a familiar asset. Identify what the player must recognise, its nearest lookalike and the difference that must survive. With no game camera, use a small three-quarter view and a view from above as provisional checks. Use overhead wildlife shots to judge recognition, turnarounds to check volume and wireframes to place edges. Keep the same simplicity when the asset fills the frame.

## Shape the silhouette

1. Block the main mass and draw a line through it. Choose where the weight sits and where the shape leads. Push the difference between wide and narrow, long and short, planted and reaching. Let a loaded cart sag over its axle or a runner's shoulders lead its feet.
2. Set one large stretch of uninterrupted contour against a short, decisive change. Bend a long neck in a few unequal spans. End a broad mantle in a stepped corner. Avoid evenly spaced kinks, spikes and scallops on every edge.
3. Give the identifying shape space. Open a wedge between forearm and waist, a gap between horn and back, or a clear arch under the axle. Rotate to the least flattering view. Move or enlarge the important shape before adding another one.
4. Group small repeats into a single readable mass. Let a few tips escape where direction changes. A heavy fringe can hide a dog's eyes while its projecting muzzle and low ears still carry the expression.

## Spend polygons where the shape changes

- Start with a tapered box, wedge, plane or few-sided section. Add a section at a change of width, bend, contact or visible plane break. Keep long, simple spans between them. Preserve the edges needed for skinning, attachment, articulation and clean shading.
- Keep hard turns at a blade ridge, stone break or plate lip. Allow smooth shading across a simple cheek, flank or sleeve. Keep the angular outline. Avoid a field of random triangular highlights, blanket bevels and subdivision that rounds every corner.
- For cloth, span from the supports to the hem with broad panels. Add enough rows for the actual bend. Put a conspicuous split or notch at the free edge. A wireframe may have many faces across a cape that reads as one surface.
- Use the project's budget when supplied. Without one, compare adjacent assets at equal screen size. Remove a loop or part and compare the silhouette, shading and most extreme pose. Keep it only if the loss matters. Report measured triangles from a mesh separately from visual estimates. Never infer a triangle limit from a screenshot.

## Keep surfaces nearly textureless

Start without image textures. Use simple material regions, vertex assignments or an existing shared material. Describe a material through construction first. Let metal overlap in stiff plates, cloth hang in a continuous sweep and stone break in a large step. Use broad shading across each form.

Reserve a flat marking for a useful distinction, such as a mask opening, a handful of large flank stripes or a single crest. Keep space around it. Prefer one broad change of plane to a row of scratches. Omit weave, pores, hair strands, grain, scattered chips, tiled noise, dense normal maps and painted edge wear. Avoid replacing them with tiny mesh parts.

## Match the reference scale

Use these observations from the supplied Albion Online images to judge detail. Invent original subjects and motifs.

| Study | Keep | Combine or omit |
| --- | --- | --- |
| [Knight](https://florco.artstation.com/projects/YBWP06) and [rogue](https://florco.artstation.com/projects/qemoVL) | Small head framed by a broad collar, oversized cuffs tapering to the hands, solid boots | Group the shoulder layers. Leave the cape centre open. Let its hem or a hip cluster carry the detail. |
| [Mage and book](https://florco.artstation.com/projects/rJNX3m) | Wide brim over a narrow face, billowing sleeve into a pointed cuff. Give the book a thick cover, a page block, a hinge and a projecting ribbon. | Treat pages as a mass. Keep a turning leaf only if it moves or changes the outline. Omit printed lines and binding stitches. |
| Wildlife and mounts | Preserve the bird's neck against its compact body, the stag's spreading antler forks or the rhino's shoulder hump running into the horn. Seat the saddle over the rib cage. | Merge feathers into wings, paws into wedges and baggage into a few bundles. Drop individual scales, hairs and strap holes. |
| Ox cart and camp | Keep the loaded bed, thick wheel rim, open spokes and projecting shafts. Stretch the tent skin between a few leaning supports. | Group boards into panels and loads into heaps. Omit nails, rope fibres and repeated seams. |
| Palms, cliffs and distant buildings | Turn a trunk in long sections. Spread leaves in overlapping fans. Step rock shelves and group rooflines into larger masses. | Cut a few gaps in the canopy. Merge distant foliage, rubble and masonry. Leave clear ground around moving figures. |

## Check the result

View a solid silhouette, then a plain shaded version without surface maps or effects. Check the game view, reverse angle and any moving or alternate state. Can someone tell what it is, which way it faces and what changed? Compare it beside its closest neighbour.

- If it looks generic, change the proportion or gesture. Give a straight, uniform staff a stout head and a long taper. Resist filling the shaft with decoration.
- If it looks busy, merge repeated parts until the main sweep returns. On a cart wheel, preserve the hole between spokes before the bolts at the hub.
- If it looks brittle in motion, restore the bend or the contact with the ground. Take polygons back from an undisturbed span elsewhere.

For a brief, specify the dominant shape, the opening or turn to protect, where detail concentrates and what to omit. For a review, point to the failing view, name the smallest change and say what to compare afterwards. State which checks still need a mesh or playable scene.
