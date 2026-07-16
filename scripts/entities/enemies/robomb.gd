extends EnemyBase

@export var detection_range := 600.0
@export var explode_distance := 36.0
@export var explosion_damage := 2
@export var explosion_delay := 1.0

@export var idle_animation := "idle"
@export var walk_animation := "walking"
@export var death_animation := "death"
#@export var explosion_animation := "explode"

@export var repath_time := 0.2

@onready var animation: AnimatedSprite2D = $Animations
@onready var nav_agent: NavigationAgent2D = get_node_or_null("NavigationAgent2D")
@onready var explosion_area: Area2D = $Explosion_area
@onready var explosion_collision: CollisionShape2D = $Explosion_area/CollisionShape2D
@onready var explosion_effect: AnimatedSprite2D = get_node_or_null("ExplosionEffect")

var player_ref: PlayerBase
var move_direction := Vector2.ZERO
var is_exploding := false
var repath_timer := 0.0


func _ready() -> void:
	player_ref = GameManager.current_player

	explosion_collision.disabled = true
	explosion_area.monitoring = false

	if explosion_effect:
		explosion_effect.visible = false

	play_animation(idle_animation)


func _physics_process(delta: float) -> void:
	if is_exploding:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if not player_ref:
		player_ref = GameManager.current_player
		play_animation(idle_animation)
		return

	var distance := global_position.distance_to(player_ref.global_position)

	if distance <= explode_distance:
		start_explosion_sequence()
		return

	if distance <= detection_range:
		chase_player(delta)
	else:
		stop_moving()

	move_and_slide()
	flip_sprite()
	update_animation()


func chase_player(delta: float) -> void:
	if nav_agent:
		repath_timer -= delta

		if repath_timer <= 0.0:
			repath_timer = repath_time
			nav_agent.target_position = player_ref.global_position

		if nav_agent.is_navigation_finished():
			stop_moving()
			return

		var next_pos := nav_agent.get_next_path_position()
		move_direction = global_position.direction_to(next_pos)
	else:
		move_direction = global_position.direction_to(player_ref.global_position)

	velocity = move_direction * speed


func stop_moving() -> void:
	move_direction = Vector2.ZERO
	velocity = Vector2.ZERO


func flip_sprite() -> void:
	if not player_ref:
		return

	if player_ref.global_position.x < global_position.x:
		animation.flip_h = false
	else:
		animation.flip_h = true


func update_animation() -> void:
	if velocity.length() > 1.0:
		play_animation(walk_animation)
	else:
		play_animation(idle_animation)


func play_animation(anim_name: String) -> void:
	if animation.animation == anim_name:
		return

	if animation.sprite_frames and animation.sprite_frames.has_animation(anim_name):
		animation.play(anim_name)


func take_damage(amount: int) -> void:
	if is_exploding:
		return

	super.take_damage(amount)


func die() -> void:
	if is_exploding:
		return

	start_explosion_sequence()


func start_explosion_sequence() -> void:
	if is_exploding:
		return

	is_exploding = true
	velocity = Vector2.ZERO

	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)

	play_animation(death_animation)

	await get_tree().create_timer(explosion_delay).timeout

	explode()


func explode() -> void:
	if explosion_effect:
		explosion_effect.visible = true

		#if explosion_effect.sprite_frames and explosion_effect.sprite_frames.has_animation(explosion_animation):
			#explosion_effect.play(explosion_animation)

	explosion_area.monitoring = true
	explosion_collision.disabled = false

	await get_tree().physics_frame

	for body in explosion_area.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(explosion_damage)

	explosion_collision.disabled = true
	explosion_area.monitoring = false

	#if explosion_effect and explosion_effect.sprite_frames and explosion_effect.sprite_frames.has_animation(explosion_animation):
		#await explosion_effect.animation_finished

	GameManager.enemy_died()
	died.emit()
	queue_free()
