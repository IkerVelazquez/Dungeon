extends RefCounted
class_name ItemRarity

enum Rarity {
	COMMON,
	RARE,
	EPIC,
	LEGENDARY,
	UNIQUE
}

static func get_color(rarity: Rarity) -> Color:
	match rarity:
		Rarity.COMMON:
			return Color(0.85, 0.85, 0.85)
		Rarity.RARE:
			return Color(0.25, 0.55, 1.0)
		Rarity.EPIC:
			return Color(0.65, 0.25, 1.0)
		Rarity.LEGENDARY:
			return Color(1.0, 0.72, 0.15)
		Rarity.UNIQUE:
			return Color(0.45, 0.0, 0.05)

	return Color.WHITE
