extends Area2D
class_name PotionPickup

@export var potion_data: PotionData
@export var pick_up_sound: AudioStreamPlayer

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

var is_picked_up := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	update_visuals()


func set_potion_data(data: PotionData) -> void:
	potion_data = data
	update_visuals()


func update_visuals() -> void:
	if not is_node_ready():
		return

	if potion_data == null:
		return

	if sprite and potion_data.icon:
		sprite.texture = potion_data.icon


func _on_body_entered(body: Node) -> void:
	if is_picked_up:
		return

	if body is PlayerBase:
		_try_apply_effect(body)


func _try_apply_effect(player: PlayerBase) -> void:
	if potion_data == null:
		return

	match potion_data.potion_type:
		PotionData.PotionType.HEALTH:
			if player.current_health_points >= player.max_health_points:
				return

			player.heal(potion_data.amount)
			_pick_up()

		PotionData.PotionType.SHIELD:
			if player.current_shield_points >= player.max_shield_points:
				return

			player.recover_shield(potion_data.amount)
			_pick_up()


func _pick_up() -> void:
	is_picked_up = true

	if potion_data:
		GameManager.notify_loot_collected(
			potion_data.potion_name,
			potion_data.rarity
		)

	if pick_up_sound:
		pick_up_sound.play()
		await pick_up_sound.finished

	queue_free()
