extends Resource
class_name WeaponData

enum WeaponKind {
	RANGED,
	MELEE
}

@export var weapon_name := ""
@export var kind: WeaponKind = WeaponKind.MELEE
@export var icon: Texture2D
@export var weapon_scene: PackedScene
@export var pickup_scene: PackedScene
@export var weapon_distance := 28.0
@export var weapon_rotation_offset := 0.0
@export var rarity: ItemRarity.Rarity = ItemRarity.Rarity.COMMON
