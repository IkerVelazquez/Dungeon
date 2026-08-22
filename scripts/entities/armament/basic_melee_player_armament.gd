extends Node2D

@export var damage := 10
@export var attack_animation := "swing"
@export var attack_cooldown := 1.0
@export var sound_effect : AudioStream
@export var time_to_activate_collision : float
@export var camera_shake: float

@onready var hitbox: Area2D = $Hitbox
@onready var collision: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var swing_animations : AnimatedSprite2D = $Swing

var can_attack := true
var is_attacking := false  # Importante: evitar ataques durante la animación
var collision_timer: Timer

var hit_enemies: Array[Node] = []


func _ready() -> void:
	if swing_animations:
		swing_animations.visible = false

	collision.set_deferred("disabled", true)

	if not hitbox.body_entered.is_connected(_on_hitbox_body_entered):
		hitbox.body_entered.connect(_on_hitbox_body_entered)

	collision_timer = Timer.new()
	collision_timer.one_shot = true
	add_child(collision_timer)

func attack() -> void:
	if not can_attack:
		return

	if is_attacking:
		return

	if not animation_player.has_animation(attack_animation):
		push_warning("No existe la animación: " + attack_animation)
		return

	var owner_player := get_owner_player()

	if owner_player and owner_player.has_method("on_player_attack"):
		owner_player.on_player_attack()

	can_attack = false
	is_attacking = true
	hit_enemies.clear()

	collision.disabled = true

	animation_player.stop()
	animation_player.play(attack_animation)
	
	if swing_animations:
		swing_animations.visible = true
		swing_animations.frame = 0
		swing_animations.play("default")

	AudioManager.play_sfx(sound_effect)

	collision_timer.start(time_to_activate_collision)
	await collision_timer.timeout

	collision.disabled = false

	await animation_player.animation_finished

	collision.disabled = true
	is_attacking = false
	if swing_animations:
		swing_animations.visible = false

	await get_tree().create_timer(attack_cooldown).timeout
	can_attack = true


func get_final_damage() -> int:
	var owner_player := get_owner_player()

	if owner_player:
		return int(round(
			damage
			* owner_player.melee_damage_multiplier
			* owner_player.get_total_damage_bonus()
		))

	return damage
	
func _on_hitbox_body_entered(body: Node) -> void:
	if collision.disabled:
		return

	if hit_enemies.has(body):
		return

	if body.has_method("take_damage"):
		hit_enemies.append(body)
		GameManager.shake_camera(camera_shake)
		body.take_damage(get_final_damage(), global_position)
		
func get_owner_player() -> Node2D:
	var node := get_parent()

	while node:
		if node is PlayerBase:
			return node

		node = node.get_parent()

	return null
	
	
