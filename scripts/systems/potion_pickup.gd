extends Area2D

@export var potion_data: PotionData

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
	if is_picked_up:
		return

	is_picked_up = true

	# Mostrar el nombre antes de eliminar la poción.
	if potion_data:
		show_pickup_label(
			potion_data.potion_name
		)

	# Sonido.
	if potion_data and potion_data.pickup_sound:
		AudioManager.play_sfx(
			potion_data.pickup_sound
		)

	queue_free()


func show_pickup_label(text: String) -> void:
	if text.is_empty():
		return

	var label := Label.new()

	label.text = text

	# Para que el nodo pueda sobrevivir después
	# de hacer queue_free() a la poción.
	get_tree().current_scene.add_child(label)

	label.global_position = global_position + Vector2(
		-45.0,
		-35.0
	)

	label.size = Vector2(
		90.0,
		25.0
	)

	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	label.z_index = 100

	# Aspecto del texto.
	label.add_theme_font_size_override(
		"font_size",
		14
	)

	label.add_theme_color_override(
		"font_color",
		Color.WHITE
	)

	label.add_theme_color_override(
		"font_shadow_color",
		Color(0, 0, 0, 0.8)
	)

	label.add_theme_constant_override(
		"shadow_offset_x",
		2
	)

	label.add_theme_constant_override(
		"shadow_offset_y",
		2
	)

	# Animación flotante.
	var tween := label.create_tween()

	tween.set_parallel(true)

	tween.tween_property(
		label,
		"position:y",
		label.position.y - 30.0,
		0.8
	).set_trans(
		Tween.TRANS_QUAD
	).set_ease(
		Tween.EASE_OUT
	)

	tween.tween_property(
		label,
		"modulate:a",
		0.0,
		0.8
	).set_delay(
		0.25
	)

	await tween.finished

	if is_instance_valid(label):
		label.queue_free()
