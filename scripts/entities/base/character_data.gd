extends Resource
class_name CharacterData

enum CharacterType {
	MELEE,
	RANGED,
	MAGE,
	TANK,
	HYBRID
}

@export var character_id := ""
@export var character_name := ""
@export var character_type: CharacterType = CharacterType.MELEE
@export var rarity: ItemRarity.Rarity = ItemRarity.Rarity.COMMON
@export_multiline var description := ""

@export var icon: Texture2D
@export var locked_icon: Texture2D
@export var preview_frames: SpriteFrames
@export var preview_scale: Vector2 = Vector2.ONE

@export var player_scene: PackedScene
@export var unlock_cost := 0

@export_group("Presentation")
@export var unlock_art: Texture2D
@export var unlock_art_scale := Vector2.ONE
@export var unlock_art_offset := Vector2.ZERO

@export_group("Passives")
@export var possible_passives: Array[PassiveData] = []

@export_group("Starter Equipment")
@export var starter_weapons: Array[WeaponData] = []
@export var starter_selected_weapon_index := 0

@export_group("Base Stats")
@export var base_health := 6
@export var base_shield := 3
@export var base_speed := 90.0

@export_group("Bonuses")
@export var health_bonus_percent := 0.0
@export var shield_bonus_percent := 0.0
@export var speed_bonus_percent := 0.0
@export var melee_damage_bonus_percent := 0.0
@export var ranged_damage_bonus_percent := 0.0
@export var magic_damage_bonus_percent := 0.0

@export_group("Penalties")
@export var health_penalty_percent := 0.0
@export var shield_penalty_percent := 0.0
@export var speed_penalty_percent := 0.0

@export var melee_damage_penalty_percent := 0.0
@export var ranged_damage_penalty_percent := 0.0
@export var magic_damage_penalty_percent := 0.0

@export var melee_resistance_penalty_percent := 0.0
@export var projectile_resistance_penalty_percent := 0.0
@export var magic_resistance_penalty_percent := 0.0

@export_group("Resistances")
@export var melee_resistance_percent := 0.0
@export var projectile_resistance_percent := 0.0
@export var magic_resistance_percent := 0.0
