extends Node2D

@export var projectile_scene: PackedScene
@export var damage := 8
@export var melee_damage := 6
@export var projectile_speed := 360.0
@export var attack_cooldown := 0.6

@export var shoot_animation := "shoot"
@export var fire_effect_animation := "default"
@export var dash_animation := "default"

@export var sound_effect: AudioStream
@export var dash_hitbox_active_time := 0.18

@onready var fire_point: Marker2D = $FirePoint
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var fire_effect: AnimatedSprite2D = $Container/fire_effect
@onready var dash: AnimatedSprite2D = $Dash
@onready var dash_hitbox: Area2D = $Container/DashHitbox
@onready var dash_collision: CollisionShape2D = $Container/DashHitbox/CollisionShape2D

var can_attack := true
var hit_bodies: Array[Node] = []


func _ready() -> void:
	dash.visible = false
	dash_collision.set_deferred("disabled", true)

	if not dash_hitbox.body_entered.is_connected(_on_dash_hitbox_body_entered):
		dash_hitbox.body_entered.connect(_on_dash_hitbox_body_entered)

	if fire_effect.sprite_frames and fire_effect.sprite_frames.has_animation(fire_effect_animation):
		fire_effect.play(fire_effect_animation)


func attack() -> void:
	if not can_attack:
		return

	if projectile_scene == null:
		return

	var owner_player := get_owner_player()

	if owner_player and owner_player.has_method("on_player_attack"):
		owner_player.on_player_attack()

	can_attack = false
	hit_bodies.clear()

	play_attack_visuals()
	AudioManager.play_sfx(sound_effect)

	spawn_eight_projectiles()
	activate_dash_hitbox()

	await get_tree().create_timer(attack_cooldown).timeout
	can_attack = true


func play_attack_visuals() -> void:
	if animation_player and animation_player.has_animation(shoot_animation):
		animation_player.stop()
		animation_player.play(shoot_animation)

	dash.visible = true
	dash.frame = 0

	if dash.sprite_frames and dash.sprite_frames.has_animation(dash_animation):
		dash.play(dash_animation)

	if not dash.animation_finished.is_connected(_on_dash_animation_finished):
		dash.animation_finished.connect(_on_dash_animation_finished)


func _on_dash_animation_finished() -> void:
	dash.visible = false


func activate_dash_hitbox() -> void:
	dash_collision.set_deferred("disabled", false)

	await get_tree().create_timer(dash_hitbox_active_time).timeout

	dash_collision.set_deferred("disabled", true)


func spawn_eight_projectiles() -> void:
	var directions: Array[Vector2] = [
		Vector2.RIGHT,
		Vector2.LEFT,
		Vector2.UP,
		Vector2.DOWN,
		Vector2(1, -1).normalized(),
		Vector2(1, 1).normalized(),
		Vector2(-1, -1).normalized(),
		Vector2(-1, 1).normalized()
	]

	for dir in directions:
		spawn_projectile(dir)


func spawn_projectile(direction: Vector2) -> void:
	var projectile := projectile_scene.instantiate() as Node2D
	get_tree().current_scene.add_child(projectile)

	projectile.global_position = fire_point.global_position

	if projectile.has_method("setup"):
		projectile.setup(direction, get_final_damage(), projectile_speed)
		return

	if "direction" in projectile:
		projectile.direction = direction

	if "damage" in projectile:
		projectile.damage = get_final_damage()

	if "speed" in projectile:
		projectile.speed = projectile_speed


func get_final_damage() -> int:
	var owner_player := get_owner_player()

	if owner_player and "ranged_damage_multiplier" in owner_player:
		return int(round(damage * owner_player.ranged_damage_multiplier * owner_player.temporary_damage_bonus))

	return damage


func get_final_melee_damage() -> int:
	var owner_player := get_owner_player()

	if owner_player and "melee_damage_multiplier" in owner_player:
		return int(round(melee_damage * owner_player.melee_damage_multiplier * owner_player.temporary_damage_bonus))

	return melee_damage


func get_owner_player() -> Node2D:
	var node := get_parent()

	while node:
		if node is PlayerBase:
			return node

		node = node.get_parent()

	return null


func _on_dash_hitbox_body_entered(body: Node2D) -> void:
	if dash_collision.disabled:
		return

	if hit_bodies.has(body):
		return

	if body.has_method("take_damage") and body.is_in_group("enemy"):
		hit_bodies.append(body)
		body.take_damage(get_final_melee_damage(), global_position)
