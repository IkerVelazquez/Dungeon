extends Area2D

@export var common_loot: Array[Resource] = []
@export var weapon_loot: Array[WeaponData] = []

@export var min_items := 2
@export var max_items := 4

@export_range(0.0, 1.0)
var weapon_chance := 0.10

@export var min_coins := 3
@export var max_coins := 5

@export var open_animation := "open"
@export var opened_animation := "opened"

@export_group("Loot Burst")
@export var loot_fly_distance_min := 45.0
@export var loot_fly_distance_max := 80.0
@export var loot_fly_duration := 0.45
@export var loot_spin_min := 1.5
@export var loot_spin_max := 3.5
@export var loot_scale_start := 0.65
@export var loot_vertical_jump := 22.0
@export var loot_delay_between_items := 0.06

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var drop_point: Marker2D = $DropPoint

var is_opened := false
var burst_index := 0

var burst_directions: Array[Vector2] = [
	Vector2.UP,
	Vector2(1, -1).normalized(),
	Vector2.RIGHT,
	Vector2(1, 1).normalized(),
	Vector2.DOWN,
	Vector2(-1, 1).normalized(),
	Vector2.LEFT,
	Vector2(-1, -1).normalized()
]


func _ready() -> void:
	# El cofre se abre automáticamente al aparecer.
	call_deferred("open_chest")


func open_chest() -> void:
	if is_opened:
		return

	is_opened = true

	if (
		sprite.sprite_frames
		and sprite.sprite_frames.has_animation(open_animation)
	):
		sprite.play(open_animation)
		await sprite.animation_finished

	if (
		sprite.sprite_frames
		and sprite.sprite_frames.has_animation(opened_animation)
	):
		sprite.play(opened_animation)

	drop_rewards()


func drop_rewards() -> void:
	burst_index = randi_range(
		0,
		burst_directions.size() - 1
	)

	var item_count := randi_range(
		min_items,
		max_items
	)

	for i in range(item_count):
		drop_random_common_item()

		await get_tree().create_timer(
			loot_delay_between_items
		).timeout

	if randf() <= weapon_chance:
		drop_random_weapon()

		await get_tree().create_timer(
			loot_delay_between_items
		).timeout

	var coins := randi_range(
		min_coins,
		max_coins
	)

	GameManager.request_coin_reward(
		global_position,
		coins
	)


func drop_random_common_item() -> void:
	if common_loot.is_empty():
		return

	var loot: Resource = (
		common_loot.pick_random()
		as Resource
	)

	spawn_loot_resource(loot)


func drop_random_weapon() -> void:
	if weapon_loot.is_empty():
		return

	var weapon_data: WeaponData = (
		weapon_loot.pick_random()
		as WeaponData
	)

	spawn_weapon_pickup(weapon_data)


func spawn_loot_resource(resource: Resource) -> void:
	if resource == null:
		return

	if resource is WeaponData:
		spawn_weapon_pickup(
			resource as WeaponData
		)
		return

	if not ("pickup_scene" in resource):
		print("❌ Recurso sin pickup_scene: ", resource)
		return

	if resource.pickup_scene == null:
		print("❌ pickup_scene vacío: ", resource)
		return

	var instance = resource.pickup_scene.instantiate()

	if instance == null:
		return

	if not instance is Node2D:
		instance.queue_free()
		return

	var pickup := instance as Node2D

	get_parent().add_child(pickup)

	pickup.global_position = get_drop_origin()

	if pickup.has_method("set_potion_data"):
		pickup.set_potion_data(resource)

		print(
			"🧪 PotionData asignado correctamente: ",
			resource
		)

	elif pickup.has_method("set_item_data"):
		pickup.set_item_data(resource)

		print(
			"📦 ItemData asignado correctamente: ",
			resource
		)

	else:
		print(
			"⚠️ El pickup no tiene set_potion_data ni set_item_data: ",
			pickup.name
		)

	launch_loot(pickup)


func spawn_weapon_pickup(
	weapon_data: WeaponData
) -> void:

	if weapon_data == null:
		return

	if weapon_data.pickup_scene == null:
		return

	var pickup := (
		weapon_data.pickup_scene.instantiate()
		as Node2D
	)

	if pickup == null:
		return

	get_parent().add_child(pickup)

	pickup.global_position = get_drop_origin()

	if pickup.has_method("set_weapon_data"):
		pickup.set_weapon_data(
			weapon_data
		)

	launch_loot(pickup)


func launch_loot(pickup: Node2D) -> void:
	if pickup == null:
		return

	var start_position: Vector2 = get_drop_origin()
	var direction: Vector2 = get_next_burst_direction()

	direction = direction.rotated(
		randf_range(-0.12, 0.12)
	)

	var distance: float = randf_range(
		loot_fly_distance_min,
		loot_fly_distance_max
	)

	var target_position: Vector2 = (
		start_position
		+ direction * distance
	)

	var middle_position: Vector2 = start_position.lerp(
		target_position,
		0.5
	)

	middle_position.y -= loot_vertical_jump

	var original_scale: Vector2 = pickup.scale
	var original_rotation: float = pickup.rotation

	pickup.scale = original_scale * loot_scale_start

	# ----------------------------------------------------
	# DESACTIVAR RECOGIDA MIENTRAS VUELA
	# ----------------------------------------------------

	var pickup_area := pickup as Area2D

	if pickup_area:
		pickup_area.set_deferred(
			"monitoring",
			false
		)

		pickup_area.set_deferred(
			"monitorable",
			false
		)

	var spin_direction := 1.0

	if randf() < 0.5:
		spin_direction = -1.0

	var spin_amount: float = randf_range(
		loot_spin_min,
		loot_spin_max
	)

	spin_amount *= TAU
	spin_amount *= spin_direction

	# ----------------------------------------------------
	# MOVIMIENTO
	# ----------------------------------------------------

	var movement_tween := create_tween()

	movement_tween.tween_property(
		pickup,
		"global_position",
		middle_position,
		loot_fly_duration * 0.45
	).set_trans(
		Tween.TRANS_QUAD
	).set_ease(
		Tween.EASE_OUT
	)

	movement_tween.tween_property(
		pickup,
		"global_position",
		target_position,
		loot_fly_duration * 0.55
	).set_trans(
		Tween.TRANS_BOUNCE
	).set_ease(
		Tween.EASE_OUT
	)

	# ----------------------------------------------------
	# ROTACIÓN
	# ----------------------------------------------------

	var rotation_tween := create_tween()

	rotation_tween.tween_property(
		pickup,
		"rotation",
		original_rotation + spin_amount,
		loot_fly_duration
	).set_trans(
		Tween.TRANS_QUAD
	).set_ease(
		Tween.EASE_OUT
	)

	# ----------------------------------------------------
	# ESCALA
	# ----------------------------------------------------

	var scale_tween := create_tween()

	scale_tween.tween_property(
		pickup,
		"scale",
		original_scale,
		loot_fly_duration * 0.35
	).set_trans(
		Tween.TRANS_BACK
	).set_ease(
		Tween.EASE_OUT
	)

	# Esperamos hasta que termine de caer.
	await movement_tween.finished

	# Dejamos exactamente la posición final.
	pickup.global_position = target_position
	pickup.scale = original_scale

	# ----------------------------------------------------
	# REACTIVAR PICKUP
	# ----------------------------------------------------

	if is_instance_valid(pickup_area):
		pickup_area.set_deferred(
			"monitoring",
			true
		)

		pickup_area.set_deferred(
			"monitorable",
			true
		)

	print(
		"✅ Loot listo para recoger: ",
		pickup.name
	)


func get_next_burst_direction() -> Vector2:
	if burst_directions.is_empty():
		return Vector2.RIGHT

	var direction: Vector2 = (
		burst_directions[
			burst_index
			% burst_directions.size()
		]
	)

	burst_index += 1

	return direction


func get_drop_origin() -> Vector2:
	if drop_point:
		return drop_point.global_position

	return global_position
