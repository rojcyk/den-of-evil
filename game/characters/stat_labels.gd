extends RefCounted
## Keep display names discoverable by Godot's translation template generator.
## Use the caller's translation domain for both Character and item inspection.


static func title(source: Object, stat: StringName) -> String:
	match stat:
		&"strength": return source.tr("Strength")
		&"dexterity": return source.tr("Dexterity")
		&"vitality": return source.tr("Vitality")
		&"intelligence": return source.tr("Intelligence")
		&"willpower": return source.tr("Willpower")
		&"max_health": return source.tr("Max Health")
		&"max_mana": return source.tr("Max Mana")
		&"armor": return source.tr("Armor")
		&"fire_resistance": return source.tr("Fire")
		&"cold_resistance": return source.tr("Cold")
		&"lightning_resistance": return source.tr("Lightning")
		&"poison_resistance": return source.tr("Poison")
		&"corruption_resistance": return source.tr("Corruption")
		&"accuracy": return source.tr("Accuracy")
		&"evasion": return source.tr("Evasion")
		&"critical_chance": return source.tr("Critical Chance")
		&"walking_speed": return source.tr("Walking Speed")
		&"sight_distance": return source.tr("Sight Distance")
		&"light_radius": return source.tr("Light Radius")
		&"light_duration": return source.tr("Light Duration")
		&"magic_find": return source.tr("Magic Find")
		&"gold_find": return source.tr("Gold Find")
		&"damage_percent": return source.tr("Damage")
		&"single_target_damage_percent": return source.tr("Single-target damage")
		&"area_damage_percent": return source.tr("Area damage")
	return source.tr(String(stat).capitalize())
