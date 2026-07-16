extends EnemyBase

@export var detection_range := 600.0
@export var preferred_distance := 180.0
@export var too_close_distance := 100.0

@export var weapon_scene: PackedScene
@export var weapon_distance := 14.0

@export var shoot_cooldown := 1.2
@export var idle_animation := "idle"
@export var walk_animation := "walk"
@export var repath_time := 0.25

@onready var animation: AnimatedSprite2D = $Animations
@onready var nav_agent: NavigationAgent2D = get_node_or_null("NavigationAgent2D")
@onready var weapon_pivot: Node2D = $Weapon_pivot
@onready var weapon_holder: Node2D = $Weapon_pivot/Weapon_holder
@onready var shoot_timer: Timer = $Shoot_timer

var player_ref: PlayerBase
var move_direction := Vector2.ZERO
var can_shoot := true
var repath_timer := 0.0
var weapon_instance: Node2D = null



func _ready() -> void:
	player_ref = GameManager.current_player
	equip_weapon()
	shoot_timer.wait_time = shoot_cooldown
	shoot_timer.one_shot = true
	shoot_timer.timeout.connect(_on_shoot_timer_timeout)


func _physics_process(delta: float) -> void:
	if not player_ref:
		player_ref = GameManager.current_player
		return

	var distance := global_position.distance_to(player_ref.global_position)

	if distance <= detection_range:
		aim_at_player()
		update_ranged_movement(delta, distance)

		if can_shoot and weapon_instance and has_clear_shot():
			shoot()
	else:
		stop_moving()

	move_and_slide()
	flip_sprite()
	update_animation()

func equip_weapon() -> void:
	if weapon_instance:
		weapon_instance.queue_free()
		weapon_instance = null

	if weapon_scene == null:
		push_warning("El enemigo ranged no tiene weapon_scene asignada.")
		return

	weapon_instance = weapon_scene.instantiate() as Node2D
	weapon_holder.add_child(weapon_instance)
	weapon_instance.position = Vector2.ZERO


func aim_at_player() -> void:
	var direction := global_position.direction_to(player_ref.global_position)
	weapon_pivot.rotation = direction.angle()
	weapon_holder.position = Vector2(weapon_distance, 0)
	

func update_ranged_movement(delta: float, distance: float) -> void:
	var target_position := global_position

	if distance < too_close_distance:
		var away_dir := player_ref.global_position.direction_to(global_position)
		target_position = global_position + away_dir * preferred_distance
	elif distance > preferred_distance:
		target_position = player_ref.global_position
	else:
		stop_moving()
		return

	if nav_agent:
		repath_timer -= delta

		if repath_timer <= 0.0:
			repath_timer = repath_time
			nav_agent.target_position = target_position

		if nav_agent.is_navigation_finished():
			stop_moving()
			return

		var next_pos := nav_agent.get_next_path_position()
		move_direction = global_position.direction_to(next_pos)
	else:
		move_direction = global_position.direction_to(target_position)

	velocity = move_direction * speed



func has_clear_shot() -> bool:
	# De momento siempre dispara si está en rango.
	# Luego puedes usar RayCast2D para evitar disparar contra paredes.
	return true


func shoot() -> void:
	if weapon_instance == null:
		push_warning("No hay arma instanciada en el enemigo ranged.")
		return

	if not weapon_instance.has_method("attack"):
		push_warning("El arma no tiene método attack().")
		return

	can_shoot = false
	shoot_timer.start()

	weapon_instance.attack(player_ref)


func _on_shoot_timer_timeout() -> void:
	can_shoot = true


func stop_moving() -> void:
	move_direction = Vector2.ZERO
	velocity = Vector2.ZERO


func flip_sprite() -> void:
	if player_ref.global_position.x < global_position.x:
		animation.flip_h = true
	else:
		animation.flip_h = false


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
