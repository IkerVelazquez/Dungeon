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

@onready var weapon_pivot: Node2D = $WeaponPivot
@onready var weapon_holder: Node2D = $WeaponPivot/WeaponHolder
@onready var animations: AnimatedSprite2D = $Sprite

var shooting: bool = false
var can_shoot: bool = false
var current_weapon_type: WeaponType = WeaponType.BOW
var current_weapon: Node2D = null
var weapons: Array[WeaponData] = []
var selected_weapon_index := 0
var current_weapon_instance: Node2D = null

signal weapons_changed(weapons: Array[WeaponData], selected_index: int)

func _ready() -> void:
	super._ready()
	GameManager.register_player(self)
	
	if GameManager.selected_character:
		apply_character_data(GameManager.selected_character)
		
	for weapon_data in starter_weapons:
		if weapons.size() < max_weapons:
			weapons.append(weapon_data)

	equip_weapon_index(0)
	weapons_changed.emit(weapons, selected_weapon_index)
	
func _physics_process(delta: float) -> void:
	handle_movement(delta)
	handle_weapon_rotation()
	handle_weapon_switch()
	handle_attack()
	update_animation()

func handle_movement(delta: float) -> void:
	move_direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = move_direction * speed
	move_and_slide()

func shoot_bow() -> void:
	shooting = true
	
	# EXACTAMENTE igual que el debug
	var mouse_local = to_local(get_global_mouse_position())
	
	# Dirección basada en el debug (clave)
	var direction = mouse_local.normalized()
	
	var bala = bullet_scene.instantiate()
	
	# Posición inicial (player)
	bala.global_position = global_position
	
	#Convertir dirección LOCAL a GLOBAL correctamente
	bala.direction = direction.rotated(global_rotation)
	
	get_parent().add_child(bala)
	
	await get_tree().create_timer(0.15).timeout
	shooting = false

func handle_weapon_rotation() -> void:
	var mouse_direction := get_global_mouse_position() - global_position

	if mouse_direction.length() <= 0.1:
		return

	var weapon_data := get_current_weapon_data()

	var distance := fallback_weapon_distance
	var rotation_offset := fallback_weapon_rotation_offset

	if weapon_data:
		distance = weapon_data.weapon_distance
		rotation_offset = weapon_data.weapon_rotation_offset

	weapon_pivot.rotation = mouse_direction.angle() + rotation_offset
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

func drop_weapon(weapon_data: WeaponData) -> void:
	if weapon_data == null:
		return

	if weapon_data.pickup_scene == null:
		return

	var pickup: Node2D = weapon_data.pickup_scene.instantiate() as Node2D
	get_parent().add_child(pickup)

	pickup.global_position = global_position + Vector2(28, 0).rotated(weapon_pivot.rotation)

	if pickup.has_method("set_weapon_data"):
		pickup.set_weapon_data(weapon_data)

	if pickup.has_method("set_pickup_delay"):
		pickup.set_pickup_delay(0.5)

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
