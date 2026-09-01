extends CharacterBody2D
class_name EnemyBase

@export var max_health: int = 30
@export var current_health: int = 30
@export var speed: float = 50.0
@export var damage: int = 10
@export var xp_reward: int = 50
@export var death_animation_name := "death"
@export var idle_animation_name := "idle"
@export var walk_animation_name := "walking"
@export var drop_health_potion_chance: float = 0.5
@export var drop_shield_potion_chance: float = 0.3
@export var health_potion_scene: PackedScene
@export var shield_potion_scene: PackedScene
@export var hit_sound: AudioStream
@export var death_sound: AudioStream

@export var knockback_force := 250.0
@export var knockback_friction := 800.0
@export var invulnerability_time := 0.2

@export_range(0.0, 1.0) var coin_drop_chance := 0.25
@export var coin_reward_amount := 1

@onready var animations: AnimatedSprite2D = get_node_or_null("Animations")
@onready var death_effect: AnimatedSprite2D = get_node_or_null("DeathEffect")

signal health_changed(new_health, max_health)
signal died()

var is_dead := false

var knockback_velocity := Vector2.ZERO
var can_take_damage := true

var coin_amount := coin_reward_amount
var is_poisoned := false


# -------------------------
# 💥 DAMAGE SYSTEM
# -------------------------
func take_damage(amount: int, from_position: Vector2 = global_position) -> void:
	if is_dead or not can_take_damage:
		return

	can_take_damage = false

	AudioManager.play_sfx(hit_sound,-4.0)

	current_health -= amount
	health_changed.emit(current_health, max_health)

	apply_knockback(from_position, knockback_force)
	damage_flash()

	if current_health <= 0:
		die()
		return

	# ⏱️ i-frames
	await get_tree().create_timer(invulnerability_time).timeout
	can_take_damage = true


# -------------------------
# 💥 KNOCKBACK
# -------------------------
func apply_knockback(from_position: Vector2, force: float) -> void:
	var dir = (global_position - from_position).normalized()
	knockback_velocity = dir * force


# -------------------------
# ⚡ DAMAGE FLASH
# -------------------------
func damage_flash() -> void:
	if animations == null:
		return

	var tween = create_tween()

	animations.modulate = Color(2, 2, 2) # blanco fuerte
	tween.tween_property(animations, "modulate", Color(1, 1, 1), 0.1)


# -------------------------
# 🧠 MOVEMENT + KNOCKBACK
# -------------------------
func _physics_process(delta: float) -> void:
	# Aplica knockback primero
	if knockback_velocity.length() > 0.1:
		velocity = knockback_velocity
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * delta)

	move_and_slide()

	update_movement_animation()


# -------------------------
# ☠️ DEATH
# -------------------------
func die() -> void:
	if is_dead:
		return

	is_dead = true
	velocity = Vector2.ZERO
	$Animations.visible = false
	$Armament.visible = false

	died.emit()
	GameManager.enemy_died()

	try_drop_coin_reward()
	on_death()

	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)

	await play_death_effect()

	queue_free()


func on_death() -> void:
	pass


func play_death_effect() -> void:
	if death_effect == null:
		return

	death_effect.visible = true
	death_effect.frame = 0
	death_effect.play(death_animation_name)

	await death_effect.animation_finished


# -------------------------
# 🎬 ANIMATIONS
# -------------------------
func update_movement_animation() -> void:
	if animations == null:
		return

	if velocity.length() > 1.0:
		play_enemy_animation(walk_animation_name)
	else:
		play_enemy_animation(idle_animation_name)


func play_enemy_animation(animation_name: String) -> void:
	if animations == null:
		return

	if animations.animation == animation_name:
		return

	if animations.sprite_frames and animations.sprite_frames.has_animation(animation_name):
		animations.play(animation_name)

func try_drop_coin_reward() -> void:
	if randf() > coin_drop_chance:
		return

	if GameManager.current_player and GameManager.current_player.has_method("modify_coin_drop_amount"):
		coin_amount = GameManager.current_player.modify_coin_drop_amount(coin_amount)

	GameManager.request_coin_reward(global_position, coin_amount)

func apply_poison(total_damage: int, seconds: float) -> void:
	if is_dead or is_poisoned:
		return

	is_poisoned = true

	var ticks := total_damage

	for i in range(ticks):
		if is_dead:
			return

		if animations:
			animations.modulate = Color.GREEN

		take_damage(1)

		await get_tree().create_timer(seconds).timeout

	if animations:
		animations.modulate = Color.WHITE

	is_poisoned = false
