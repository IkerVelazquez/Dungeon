extends Resource
class_name PassiveData

enum PassiveType {
	DAMAGE_ON_KILL,
	DODGE_EVERY_N_HITS,
	DOUBLE_COIN_DROP,
	SHIELD_BREAK_INVULNERABILITY,
	PROJECTILE_PIERCE_CHANCE,
	METEOR_EVERY_N_ATTACKS,
	HEAL_EVERY_N_KILLS,
	POISON_PROJECTILE_CHANCE,
	SCALING_HEALTH_ON_KILL,
	BLOOD_FURY,
	MIRACLE,
	BLOOD_THIRST,
	ADRENALINE
}

@export var passive_name := ""
@export_multiline var description := ""
@export var icon: Texture2D
@export var type: PassiveType
