extends RefCounted
## Shared by the fitting station and both displays. Store paths so opening
## Maps or reading a save does not load any skeletons or equipment meshes.

const SLOT_LABELS := {"Armor": "Body", "Belts": "Belt", "Shields": "Shield"}
const GROUPS := {
	"Headgear": [
		"res://game/characters/headgear/iron_dented_kettle.tscn",
		"res://game/characters/headgear/iron_gate_nasal.tscn",
		"res://game/characters/headgear/iron_riveted_coif.tscn",
		"res://game/characters/headgear/iron_wardens_sallet.tscn",
		"res://game/characters/headgear/iron_watch_cap.tscn",
		"res://game/characters/headgear/leather_frostline.tscn",
		"res://game/characters/headgear/leather_lamplighter.tscn",
		"res://game/characters/headgear/leather_poacher.tscn",
		"res://game/characters/headgear/leather_roebuck.tscn",
		"res://game/characters/headgear/leather_warren.tscn",
		"res://game/characters/headgear/cloth_ash_hood.tscn",
		"res://game/characters/headgear/cloth_crooked_felt.tscn",
		"res://game/characters/headgear/cloth_marsh_veil.tscn",
		"res://game/characters/headgear/cloth_readers_cap.tscn",
		"res://game/characters/headgear/cloth_winding_linen.tscn",
	],
	"Armor": [
		"res://game/characters/armor/iron_bell_guard.tscn",
		"res://game/characters/armor/iron_breach_ward.tscn",
		"res://game/characters/armor/iron_cinder_scale.tscn",
		"res://game/characters/armor/iron_pallbearer.tscn",
		"res://game/characters/armor/iron_reliquary.tscn",
		"res://game/characters/armor/leather_bellstrap.tscn",
		"res://game/characters/armor/leather_nightjar.tscn",
		"res://game/characters/armor/leather_oxblood.tscn",
		"res://game/characters/armor/leather_shearling.tscn",
		"res://game/characters/armor/leather_yew.tscn",
		"res://game/characters/armor/cloth_cinder_cantor.tscn",
		"res://game/characters/armor/cloth_fen_oracle.tscn",
		"res://game/characters/armor/cloth_ossuary_reader.tscn",
		"res://game/characters/armor/cloth_starless_vigil.tscn",
		"res://game/characters/armor/cloth_thorn_penitent.tscn",
	],
	"Gloves": [
		"res://game/characters/gloves/iron_cartwrights_scales.tscn",
		"res://game/characters/gloves/iron_catchers_guards.tscn",
		"res://game/characters/gloves/iron_dented_vambraces.tscn",
		"res://game/characters/gloves/iron_knocker_mitts.tscn",
		"res://game/characters/gloves/iron_nailers_splints.tscn",
		"res://game/characters/gloves/leather_bowyers_wraps.tscn",
		"res://game/characters/gloves/leather_briar_mitts.tscn",
		"res://game/characters/gloves/leather_rookhide_gloves.tscn",
		"res://game/characters/gloves/leather_snarers_gloves.tscn",
		"res://game/characters/gloves/leather_stringhand_guards.tscn",
		"res://game/characters/gloves/cloth_cantor_mitts.tscn",
		"res://game/characters/gloves/cloth_fen_bindings.tscn",
		"res://game/characters/gloves/cloth_ink_gloves.tscn",
		"res://game/characters/gloves/cloth_pilgrim_wraps.tscn",
		"res://game/characters/gloves/cloth_vestry_gloves.tscn",
	],
	"Belts": [
		"res://game/characters/belts/iron_buckled_girth.tscn",
		"res://game/characters/belts/iron_chain_keeper.tscn",
		"res://game/characters/belts/iron_latch_belt.tscn",
		"res://game/characters/belts/iron_rivet_strap.tscn",
		"res://game/characters/belts/iron_sentrys_belt.tscn",
		"res://game/characters/belts/leather_briar_sling.tscn",
		"res://game/characters/belts/leather_fallow_girdle.tscn",
		"res://game/characters/belts/leather_fletchers_belt.tscn",
		"res://game/characters/belts/leather_rookery_belt.tscn",
		"res://game/characters/belts/leather_trackers_belt.tscn",
		"res://game/characters/belts/cloth_archive_sash.tscn",
		"res://game/characters/belts/cloth_cantor_girdle.tscn",
		"res://game/characters/belts/cloth_fen_cord.tscn",
		"res://game/characters/belts/cloth_pilgrim_sash.tscn",
		"res://game/characters/belts/cloth_vestry_apron.tscn",
	],
	"Pants": [
		"res://game/characters/pants/iron_breach_tassets.tscn",
		"res://game/characters/pants/iron_ditch_splints.tscn",
		"res://game/characters/pants/iron_gatehouse_cuisses.tscn",
		"res://game/characters/pants/iron_scrapyard_scales.tscn",
		"res://game/characters/pants/iron_watchmans_kneeguards.tscn",
		"res://game/characters/pants/leather_brushguard_chaps.tscn",
		"res://game/characters/pants/leather_crowstep_trousers.tscn",
		"res://game/characters/pants/leather_hindtrack_leggings.tscn",
		"res://game/characters/pants/leather_switchback_breeches.tscn",
		"res://game/characters/pants/leather_trapper_slops.tscn",
		"res://game/characters/pants/cloth_archive_breeches.tscn",
		"res://game/characters/pants/cloth_cantor_skirt.tscn",
		"res://game/characters/pants/cloth_fen_hose.tscn",
		"res://game/characters/pants/cloth_pilgrim_wrap.tscn",
		"res://game/characters/pants/cloth_vestry_trousers.tscn",
	],
	"Boots": [
		"res://game/characters/boots/iron_coal_porters_boots.tscn",
		"res://game/characters/boots/iron_ferry_guard_boots.tscn",
		"res://game/characters/boots/iron_quarry_greaves.tscn",
		"res://game/characters/boots/iron_sappers_splints.tscn",
		"res://game/characters/boots/iron_tinkers_treads.tscn",
		"res://game/characters/boots/leather_charburner_boots.tscn",
		"res://game/characters/boots/leather_fellwalker_boots.tscn",
		"res://game/characters/boots/leather_hartpath_boots.tscn",
		"res://game/characters/boots/leather_mirehide_boots.tscn",
		"res://game/characters/boots/leather_otterbank_boots.tscn",
		"res://game/characters/boots/cloth_archive_slippers.tscn",
		"res://game/characters/boots/cloth_cantor_boots.tscn",
		"res://game/characters/boots/cloth_fen_boots.tscn",
		"res://game/characters/boots/cloth_pilgrim_boots.tscn",
		"res://game/characters/boots/cloth_vestry_shoes.tscn",
	],
	"One-handed": [
		"res://game/characters/weapons/iron_axe.tscn",
		"res://game/characters/weapons/iron_club.tscn",
		"res://game/characters/weapons/iron_crescent_axe.tscn",
		"res://game/characters/weapons/iron_dagger.tscn",
		"res://game/characters/weapons/iron_falchion_sword.tscn",
		"res://game/characters/weapons/iron_flanged_club.tscn",
		"res://game/characters/weapons/iron_rondel_dagger.tscn",
		"res://game/characters/weapons/iron_sword.tscn",
		"res://game/characters/weapons/wooden_axe.tscn",
		"res://game/characters/weapons/wooden_club.tscn",
		"res://game/characters/weapons/wooden_dagger.tscn",
		"res://game/characters/weapons/wooden_sword.tscn",
	],
	"Two-handed": [
		"res://game/characters/weapons/iron_sledge_two_handed_hammer.tscn",
		"res://game/characters/weapons/iron_two_handed_axe.tscn",
		"res://game/characters/weapons/iron_two_handed_hammer.tscn",
		"res://game/characters/weapons/wooden_two_handed_axe.tscn",
		"res://game/characters/weapons/wooden_two_handed_hammer.tscn",
		"res://game/characters/weapons/iron_two_handed_sword.tscn",
		"res://game/characters/weapons/wooden_two_handed_sword.tscn",
		"res://game/characters/weapons/iron_spear.tscn",
		"res://game/characters/weapons/wooden_spear.tscn",
	],
	"Shields": [
		"res://game/characters/weapons/iron_kite_large_shield.tscn",
		"res://game/characters/weapons/iron_large_shield.tscn",
		"res://game/characters/weapons/iron_small_shield.tscn",
		"res://game/characters/weapons/iron_wall_large_shield.tscn",
		"res://game/characters/weapons/wooden_large_shield.tscn",
		"res://game/characters/weapons/wooden_small_shield.tscn",
	],
}


## Keep the fitting selectors intact while giving each material and weapon
## type its own row. Variant names sit between the material and type.
static func display_rows() -> Array[Array]:
	var rows: Array[Array] = []
	for slot: String in GROUPS:
		var families := {}
		for path: String in GROUPS[slot]:
			var parts := path.get_file().get_basename().split("_")
			var kind := slot
			if slot in ["One-handed", "Two-handed"]:
				kind = parts[-1]
			elif slot == "Shields":
				kind = parts[-2]
			var materials: Dictionary = families.get_or_add(kind, {})
			var row: Array = materials.get_or_add(parts[0], [])
			row.append(path)
		for materials: Dictionary in families.values():
			rows.append_array(materials.values())
	return rows
