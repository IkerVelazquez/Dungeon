extends "res://scripts/entities/base/player_base.gd"

enum WeaponType {
	BOW,
	SWORD
}


@export var bullet_scene: PackedScene
@export var sword_scene: PackedScene
@export var starter_weapons: Array[WeaponData] = []
@export var max_weapons := 2
@export var fallback_weapon_distance := 28.0
@export var fallback_weapon_rotation_offset := 0.0

@export var controller_aim_distance := 25.0

@export_group("Mira")
@export var normal_reticle_texture: Texture2D
@export var kill_reticle_texture: Texture2D
@export var kill_confirm_duration := 0.15

@onready var aim_reticle: Sprite2D = $AimReticle
@onready var kill_confirm_timer: Timer = $KillConfirmTimer

@onready var weapon_pivot: Node2D = $WeaponPivot
@onready var weapon_holder: Node2D = $WeaponPivot/WeaponHolder
@onready var animations: AnimatedSprite2D = $Sprite

#Solo si tiene la animación de caminar
@onready var walk_animation: AnimatedSprite2D = get_node_or_null("WalkAnimation") as AnimatedSprite2D

var shooting: bool = false
var can_shoot: bool = false
var current_weapon_type: WeaponType = WeaponType.BOW
var current_weapon: Node2D = null
var weapons: Array[WeaponData] = []
var selected_weapon_index := 0
var current_weapon_instance: Node2D = null


var end_position := global_position + get_drop_direction() * 40.0

signal weapons_changed(weapons: Array[WeaponData], selected_index: int)

func _ready() -> void:
	super._ready()

	GameManager.register_player(self)

	print("PLAYER CONTROLLER ID: ", get_instance_id())
	print("GAME MANAGER PLAYER ID: ", GameManager.current_player.get_instance_id())

	if GameManager.selected_character:
		apply_character_data(GameManager.selected_character)

	for weapon_data in starter_weapons:
		if weapons.size() < max_weapons:
			weapons.append(weapon_data)

	print("ARMAS PLAYER READY: ", weapons.size())

	for weapon in weapons:
		print(" - ", weapon.weapon_name)

	equip_weapon_index(0)

	weapons_changed.emit(weapons, selected_weapon_index)
	
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	aim_reticle.visible = true
	aim_reticle.texture = normal_reticle_texture

	kill_confirmed.connect(_on_kill_confirmed)
	kill_confirm_timer.timeout.connect(_on_kill_confirm_timer_timeout)
	
func _physics_process(delta: float) -> void:
	handle_movement(delta)
	handle_aim_input()
	handle_weapon_rotation()
	handle_weapon_switch()
	handle_attack()
	update_animation()
	handle_walk_effect()

func handle_movement(delta: float) -> void:
	move_direction = Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	velocity = move_direction * speed
	move_and_slide()

	handle_walk_effect()
	
func handle_walk_effect() -> void:
	if walk_animation == null:
		return

	if move_direction.length() > 0.1:
		walk_animation.visible = true

		# Dirección derecha
		if move_direction.x > 0:
			walk_animation.flip_h = false
			walk_animation.position = Vector2(-2, 10)

		# Dirección izquierda
		elif move_direction.x < 0:
			walk_animation.flip_h = true
			walk_animation.position = Vector2(7, 10)

		# Reproducir sin reiniciar constantemente
		if not walk_animation.is_playing():
			walk_animation.play("walk")

	else:
		walk_animation.stop()
		walk_animation.frame = 0
		walk_animation.visible = false

func handle_aim_input() -> void:
	var stick_direction := Input.get_vector(
		"aim_left",
		"aim_right",
		"aim_up",
		"aim_down"
	)

	if stick_direction.length() > 0.25:
		aim_mode = AimMode.CONTROLLER
		controller_aim_direction = stick_direction.normalized()

	# MANDO
	if aim_mode == AimMode.CONTROLLER:
		var target_position := (
			controller_aim_direction *
			controller_aim_distance
		)

		aim_reticle.position = aim_reticle.position.lerp(
			target_position,
			0.25
		)

	# MOUSE
	else:
		aim_reticle.global_position = get_global_mouse_position()

		
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if event.relative.length() > 0.5:
			aim_mode = AimMode.MOUSE
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
			
func shoot_bow() -> void:
	shooting = true

	var direction: Vector2 = get_aim_direction()

	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT

	var bala = bullet_scene.instantiate()

	bala.global_position = global_position
	bala.direction = direction

	get_parent().add_child(bala)

	await get_tree().create_timer(0.15).timeout
	shooting = false

func handle_weapon_rotation() -> void:
	var aim_dir: Vector2 = get_aim_direction()

	if aim_dir.length() <= 0.1:
		return

	var weapon_data := get_current_weapon_data()

	var distance: float = fallback_weapon_distance
	var rotation_offset: float = fallback_weapon_rotation_offset

	if weapon_data:
		distance = weapon_data.weapon_distance
		rotation_offset = weapon_data.weapon_rotation_offset

	weapon_pivot.rotation = aim_dir.angle() + rotation_offset
	weapon_holder.position = Vector2(distance, 0)
	
func handle_weapon_switch() -> void:
	if Input.is_action_just_pressed("switch_weapon"):
		if weapons.size() <= 1:
			return

		var next_index := (selected_weapon_index + 1) % weapons.size()
		equip_weapon_index(next_index)
			
func equip_sword(enabled: bool) -> void:
	if current_weapon:
		current_weapon.queue_free()
		current_weapon = null

	if not enabled:
		return

	if sword_scene == null:
		push_warning("No hay sword_scene asignada.")
		return

	current_weapon = sword_scene.instantiate()
	weapon_holder.add_child(current_weapon)
	current_weapon.position = Vector2.ZERO
	current_weapon.rotation = 0
	
func handle_attack() -> void:
	if not Input.is_action_just_pressed("shoot"):
		return

	if current_weapon_instance and current_weapon_instance.has_method("attack"):
		current_weapon_instance.attack()
				
func equip_weapon_index(index: int) -> void:
	if index < 0 or index >= weapons.size():
		return
	
	selected_weapon_index = index

	if current_weapon_instance:
		current_weapon_instance.queue_free()
		current_weapon_instance = null

	var weapon_data := weapons[selected_weapon_index]

	match weapon_data.kind:
		WeaponData.WeaponKind.RANGED:
			current_weapon_type = WeaponType.BOW

		WeaponData.WeaponKind.MELEE:
			current_weapon_type = WeaponType.SWORD

	if weapon_data.weapon_scene:
		current_weapon_instance = weapon_data.weapon_scene.instantiate()
		weapon_holder.add_child(current_weapon_instance)
		current_weapon_instance.position = Vector2.ZERO

	weapons_changed.emit(weapons, selected_weapon_index)

func pickup_weapon(new_weapon: WeaponData) -> void:
	if new_weapon == null:
		return

	if weapons.size() < max_weapons:
		weapons.append(new_weapon)
		equip_weapon_index(weapons.size() - 1)
		return

	var old_weapon := weapons[selected_weapon_index]
	drop_weapon(old_weapon)

	weapons[selected_weapon_index] = new_weapon
	equip_weapon_index(selected_weapon_index)

func get_safe_drop_position() -> Vector2:
	var direction := get_aim_direction()

	if direction.length() <= 0.1:
		direction = Vector2.RIGHT

	direction = direction.normalized()

	var drop_distance := 48.0
	var wall_margin := 12.0
	var minimum_distance := 16.0

	var start_position := global_position
	var desired_position := start_position + direction * drop_distance

	var query := PhysicsRayQueryParameters2D.create(
		start_position,
		desired_position
	)

	query.exclude = [get_rid()]
	query.collision_mask = 1

	var result := get_world_2d().direct_space_state.intersect_ray(query)

	if result.is_empty():
		return desired_position

	var collision_position: Vector2 = result["position"]

	var safe_position := collision_position - direction * wall_margin

	if start_position.distance_to(safe_position) < minimum_distance:
		safe_position = start_position

	return safe_position

func drop_weapon(weapon_data: WeaponData) -> void:
	if weapon_data == null:
		return

	if weapon_data.pickup_scene == null:
		return

	var pickup: Node2D = weapon_data.pickup_scene.instantiate() as Node2D

	if "weapon_data" in pickup:
		pickup.weapon_data = weapon_data

	get_parent().add_child(pickup)

	var start_position := global_position
	var end_position := get_safe_drop_position()

	pickup.global_position = start_position

	if pickup.has_method("set_pickup_delay"):
		pickup.set_pickup_delay(0.7)

	animate_weapon_drop(pickup, start_position, end_position)
	
func animate_weapon_drop(
	pickup: Node2D,
	start_position: Vector2,
	end_position: Vector2
) -> void:

	var middle_position := (start_position + end_position) / 2.0
	middle_position.y -= 30.0

	var movement := create_tween()

	movement.tween_property(
		pickup,
		"global_position",
		middle_position,
		0.18
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	movement.tween_property(
		pickup,
		"global_position",
		end_position,
		0.22
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	var rotation_tween := create_tween()

	rotation_tween.tween_property(
		pickup,
		"rotation",
		pickup.rotation + TAU,
		0.4
	)

func get_current_weapon_data() -> WeaponData:
	if selected_weapon_index < 0 or selected_weapon_index >= weapons.size():
		return null

	return weapons[selected_weapon_index]

func update_animation() -> void:
	if move_direction.length() > 0.1:
		play_animation("walk")
	else:
		play_animation("idle")

	if move_direction.x < 0:
		animations.flip_h = true
	elif move_direction.x > 0:
		animations.flip_h = false


func play_animation(anim_name: String) -> void:
	if animations.animation == anim_name:
		return

	if animations.sprite_frames and animations.sprite_frames.has_animation(anim_name):
		animations.play(anim_name)

func get_drop_direction() -> Vector2:
	var direction := get_aim_direction()

	if direction.length() <= 0.1:
		direction = Vector2.RIGHT

	return direction.normalized()

func _on_kill_confirmed() -> void:
	if kill_reticle_texture == null:
		return

	aim_reticle.texture = kill_reticle_texture

	kill_confirm_timer.stop()
	kill_confirm_timer.start(kill_confirm_duration)


func _on_kill_confirm_timer_timeout() -> void:
	aim_reticle.texture = normal_reticle_texture
