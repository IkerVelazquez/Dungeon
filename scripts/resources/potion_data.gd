extends Resource
class_name PotionData

enum PotionType {
	HEALTH,
	SHIELD
}

@export var potion_name := ""
@export var potion_type: PotionType = PotionType.HEALTH
@export var amount := 1
@export var icon: Texture2D
@export var pickup_scene: PackedScene
@export var rarity: ItemRarity.Rarity = ItemRarity.Rarity.COMMON

@export_group("Audio")
@export var pickup_sound: AudioStream
