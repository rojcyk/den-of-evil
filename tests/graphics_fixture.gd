extends RefCounted

const Graphics := preload("res://game/graphics/graphics.gd")
const ViewportInput := preload("res://tests/viewport_input.gd")


static func plugin(tabs: TabContainer) -> Graphics:
	return tabs.get_node("Graphics/Graphics") as Graphics


static func click_tab(viewport: Viewport, tabs: TabContainer, tab: int) -> void:
	var bar := tabs.get_tab_bar()
	ViewportInput.click(viewport, bar.global_position + bar.get_tab_rect(tab).get_center())
