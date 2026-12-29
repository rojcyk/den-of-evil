extends RefCounted

const Graphics := preload("res://game/graphics/graphics.gd")
const ViewportInput := preload("res://tests/viewport_input.gd")


static func plugin(tabs: TabContainer) -> Graphics:
	return tabs.get_node("Graphics/Graphics") as Graphics


static func click_tab(viewport: Viewport, tabs: TabContainer, tab: int) -> void:
	var bar := tabs.get_tab_bar()
	ViewportInput.click(viewport, bar.global_position + bar.get_tab_rect(tab).get_center())


static func roof_matches(model: Node3D, cut_away: bool) -> bool:
	if not model or not model.is_visible_in_tree():
		return false
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if cut_away \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	return not meshes.is_empty() and meshes.all(func(mesh: MeshInstance3D) -> bool:
		return mesh.is_visible_in_tree() and mesh.cast_shadow == mode)
