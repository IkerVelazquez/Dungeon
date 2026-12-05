extends EnemyBase
class_name IllusionClone


enum CurseType {
	SLOW,
	ICE
}

@export var spawn_sound:AudioStream
@export_group("Curse")

@export var slow_percent: float = 0.40
@export var slow_duration: float = 3.0

@export var ice_duration: float = 5.0

@export var cold_sound: AudioStream
@export var slow_sound: AudioStream

@export_group("Visual")

@export var disappear_animation: StringName = (
	&"disappear"
)

@export_group("Movement")

@export var flee_distance: float = 150.0
@export var flee_target_distance: float = 100.0

@export var repath_time: float = 0.25

@export var max_distance_from_spawn: float = 125.0

@onready var nav_agent: NavigationAgent2D = (
	$NavigationAgent2D
)


var spawn_origin: Vector2
var repath_timer: float = 0.0

var owner_illusionist: IllusionistEnemy = null

var clone_destroyed: bool = false


func _ready() -> void:
	can_be_resurrected = false

	coin_drop_chance = 0.0

	current_health = 1
	max_health = 1

	spawn_origin = global_position

	nav_agent.path_desired_distance = 8.0
	nav_agent.target_desired_distance = 12.0
	AudioManager.play_sfx_pooled(spawn_sound,4.0)

func _physics_process(delta: float) -> void:
	if clone_destroyed:
		velocity = Vector2.ZERO
		return

	var player: PlayerBase = (
		GameManager.current_player
		as PlayerBase
	)

	if player == null:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	repath_timer -= delta

	if repath_timer <= 0.0:
		repath_timer = repath_time

		update_flee_target(player)

	move_from_navigation()

	update_movement_animation()
	

func setup(
	illusionist: IllusionistEnemy
) -> void:
	owner_illusionist = illusionist


# =====================================================
# AL GOLPEAR UN CLON
# =====================================================

func take_damage(
	_amount: int,
	_from_position: Vector2 = global_position
) -> void:
	if clone_destroyed:
		return

	clone_destroyed = true

	var player: PlayerBase = (
		GameManager.current_player
		as PlayerBase
	)

	if player != null:
		apply_random_curse(player)

	disappear()


# =====================================================
# MALDICIÓN
# =====================================================

func apply_random_curse(
	player: PlayerBase
) -> void:
	var curse: CurseType

	if randi() % 2 == 0:
		curse = CurseType.SLOW
		AudioManager.play_sfx(slow_sound,7.0)
	else:
		curse = CurseType.ICE
		AudioManager.play_sfx(cold_sound,6.0)

	match curse:
		CurseType.SLOW:
			print(
				"🎭 CLON: lentitud aplicada"
			)

			if player.has_method(
				"apply_illusion_slow"
			):
				player.apply_illusion_slow(
					slow_percent,
					slow_duration,
				)

		CurseType.ICE:
			print(
				"🧊 CLON: hielo aplicado"
			)

			if player.has_method(
				"apply_illusion_ice"
			):
				player.apply_illusion_ice(
					ice_duration
				)


# =====================================================
# DESAPARECER
# =====================================================

func disappear() -> void:
	set_deferred(
		"collision_layer",
		0
	)

	set_deferred(
		"collision_mask",
		0
	)

	velocity = Vector2.ZERO

	if (
		animations != null
		and animations.sprite_frames != null
		and animations.sprite_frames.has_animation(
			disappear_animation
		)
	):
		animations.play(
			disappear_animation
		)

		await animations.animation_finished

	remove_clone()


func remove_clone() -> void:
	if (
		owner_illusionist != null
		and is_instance_valid(
			owner_illusionist
		)
	):
		owner_illusionist.notify_clone_removed(
			self
		)

	queue_free()


# =====================================================
# EL REAL LOS ELIMINA
# =====================================================

func remove_without_curse() -> void:
	if clone_destroyed:
		return

	clone_destroyed = true

	set_deferred(
		"collision_layer",
		0
	)

	set_deferred(
		"collision_mask",
		0
	)

	queue_free()


# =====================================================
# IMPORTANTE
# =====================================================
# Nunca permitimos que EnemyBase.die() se ejecute.
# Si ocurriera, alteraría los contadores.

func die() -> void:
	if clone_destroyed:
		return

	clone_destroyed = true
	remove_clone()

func update_flee_target(
	player: PlayerBase
) -> void:
	var distance_to_player: float = (
		global_position.distance_to(
			player.global_position
		)
	)

	if distance_to_player > flee_distance:
		nav_agent.target_position = global_position
		return


	var flee_direction: Vector2 = (
		player.global_position.direction_to(
			global_position
		)
	)

	if flee_direction == Vector2.ZERO:
		flee_direction = Vector2.RIGHT


	var desired_position: Vector2 = (
		global_position
		+ flee_direction
		* flee_target_distance
	)


	var from_origin: Vector2 = (
		desired_position
		- spawn_origin
	)

	if (
		from_origin.length()
		> max_distance_from_spawn
	):
		desired_position = (
			spawn_origin
			+ from_origin.normalized()
			* max_distance_from_spawn
		)


	var navigation_map: RID = (
		nav_agent.get_navigation_map()
	)

	if navigation_map.is_valid():
		desired_position = (
			NavigationServer2D.map_get_closest_point(
				navigation_map,
				desired_position
			)
		)


	nav_agent.target_position = (
		desired_position
	)


func move_from_navigation() -> void:
	if nav_agent.is_navigation_finished():
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var next_position: Vector2 = (
		nav_agent.get_next_path_position()
	)

	var direction: Vector2 = (
		global_position.direction_to(
			next_position
		)
	)

	velocity = direction * speed

	move_and_slide()
	
func reset_movement_origin() -> void:
	spawn_origin = global_position
