extends Area2D

@export var common_loot: Array[Resource] = []
@export var weapon_loot: Array[WeaponData] = []

@export var min_items := 2
@export var max_items := 4

@export_range(0.0, 1.0) var weapon_chance := 0.10

@export var min_coins := 3
@export var max_coins := 5

@export var open_animation := "open"
@export var opened_animation := "opened"

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var drop_point: Marker2D = $DropPoint

var player_in_range: Node2D = null
var is_opened := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _process(_delta: float) -> void:
	if is_opened:
		return

	if player_in_range == null:
		return

	if Input.is_action_just_pressed("interact"):
		open_chest()


func open_chest() -> void:
	if is_opened:
		return

	is_opened = true

	if sprite.sprite_frames and sprite.sprite_frames.has_animation(open_animation):
		sprite.play(open_animation)
		await sprite.animation_finished

	if sprite.sprite_frames and sprite.sprite_frames.has_animation(opened_animation):
		sprite.play(opened_animation)

	drop_rewards()


func drop_rewards() -> void:
	var item_count := randi_range(min_items, max_items)

	for i in range(item_count):
		drop_random_common_item()

	if randf() <= weapon_chance:
		drop_random_weapon()

	var coins := randi_range(min_coins, max_coins)
	GameManager.request_coin_reward(global_position, coins)


func drop_random_common_item() -> void:
	if common_loot.is_empty():
		return

	var loot: Resource = common_loot.pick_random() as Resource
	spawn_loot_resource(loot)


func drop_random_weapon() -> void:
	if weapon_loot.is_empty():
		return

	var weapon_data: WeaponData = weapon_loot.pick_random() as WeaponData
	spawn_weapon_pickup(weapon_data)


func spawn_loot_resource(resource: Resource) -> void:
	if resource == null:
		return

	if "pickup_scene" in resource and resource.pickup_scene:
		var pickup: Node2D = resource.pickup_scene.instantiate() as Node2D
		get_parent().add_child(pickup)
		pickup.global_position = get_drop_position()

		if pickup.has_method("set_item_data"):
			pickup.set_item_data(resource)
		elif pickup.has_method("set_potion_data"):
			pickup.set_potion_data(resource)

		return

	if resource is WeaponData:
		spawn_weapon_pickup(resource as WeaponData)


func spawn_weapon_pickup(weapon_data: WeaponData) -> void:
	if weapon_data == null:
		return

	if weapon_data.pickup_scene == null:
		return

	var pickup: Node2D = weapon_data.pickup_scene.instantiate() as Node2D
	get_parent().add_child(pickup)
	pickup.global_position = get_drop_position()

	if pickup.has_method("set_weapon_data"):
		pickup.set_weapon_data(weapon_data)


func get_drop_position() -> Vector2:
	var random_offset := Vector2(
		randf_range(-20.0, 20.0),
		randf_range(-12.0, 12.0)
	)

	if drop_point:
		return drop_point.global_position + random_offset

	return global_position + random_offset


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = body


func _on_body_exited(body: Node2D) -> void:
	if body == player_in_range:
		player_in_range = null
