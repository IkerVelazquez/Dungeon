extends Node

signal input_mode_changed(new_mode: InputMode)

enum InputMode {
	TOUCH,
	XBOX
}
var using_gamepad: bool:
	get:
		return current_mode == InputMode.XBOX
var current_mode: InputMode = InputMode.TOUCH
var active_joypad_id: int = -1
var current_player: PlayerBase = null
var current_camera: Camera2D = null
var selected_character: CharacterData = null
var current_dungeon: Node2D
var enemies_in_current_room: int = 0
var coins := 0
var current_checkpoint_position := Vector2.ZERO
var remaining_lives := 3

var saved_weapons: Array[WeaponData] = []
var saved_selected_weapon_index := 0

var player_level := 1
var extra_health_bonus := 0
var extra_shield_bonus := 0
var extra_speed_bonus := 0.0

var selected_passive: PassiveData = null

var current_minimap: Control = null

var unlocked_characters: Dictionary = {
	"default": true
}

signal coin_reward_requested(world_position: Vector2, amount: int)
signal coins_changed(new_amount: int)

signal loot_collected(item_name: String, rarity: ItemRarity.Rarity)


func _ready() -> void:
	# Conectar señal de conexión/desconexión en tiempo real (Bluetooth / USB).
	Input.joy_connection_changed.connect(_on_joy_connection_changed)

	# Revisar si el control de Xbox ya estaba conectado antes de abrir el juego.
	_check_initial_joypads()
	
func _check_initial_joypads() -> void:
	var connected_pads := Input.get_connected_joypads()

	for device_id in connected_pads:
		if is_xbox_controller(device_id):
			active_joypad_id = device_id
			_set_mode(InputMode.XBOX)
			return

	_set_mode(InputMode.TOUCH)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		if is_xbox_controller(device):
			active_joypad_id = device
			_set_mode(InputMode.XBOX)
	else:
		# Si se desconectó el mando activo, buscar si queda otro o volver a táctil.
		if device == active_joypad_id:
			active_joypad_id = -1
			_check_initial_joypads()


func is_xbox_controller(device: int) -> bool:
	var joy_name := Input.get_joy_name(device).to_lower()
	var joy_guid := Input.get_joy_guid(device).to_lower()

	# En Android/iOS/PC los mandos de Xbox reportan "Xbox Wireless Controller", "XInput", etc.
	# El ID de fabricante de Microsoft en el GUID es 045e (o 5e04 en little-endian).
	return (
		"xbox" in joy_name
		or "xinput" in joy_name
		or "045e" in joy_guid
		or "5e04" in joy_guid
	)


func _set_mode(new_mode: InputMode) -> void:
	if current_mode == new_mode:
		return

	current_mode = new_mode
	input_mode_changed.emit(current_mode)
	
func register_dungeon(dungeon: Node2D) -> void:
	current_dungeon = dungeon
	print("✅ Dungeon registrado")

func enemy_spawned() -> void:
	enemies_in_current_room += 1

func enemy_died(
	counts_for_rewards: bool = true
) -> void:

	enemies_in_current_room -= 1

	enemies_in_current_room = max(
		enemies_in_current_room,
		0
	)

	if counts_for_rewards:
		if (
			current_player
			and current_player.has_method(
				"on_enemy_killed"
			)
		):
			current_player.on_enemy_killed()

	if enemies_in_current_room <= 0:
		on_room_cleared()

func on_room_cleared():
	# Buscar la sala actual y limpiarla
	if current_player:
		var parent = current_player.get_parent()
		if parent and parent.has_method("on_room_cleared"):
			parent.on_room_cleared()

func player_entered_room(room: Node2D) -> void:
	enemies_in_current_room = count_enemies_in_room(room)
	print("🚪 Entraste a nueva sala. Enemigos: ", enemies_in_current_room)

func count_enemies_in_room(room: Node2D) -> int:
	var count = 0
	var all_enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in all_enemies:
		if room.get_rect().has_point(enemy.global_position):
			count += 1
	return count

func is_character_unlocked(character_data: CharacterData) -> bool:
	if character_data == null:
		return false

	return unlocked_characters.get(character_data.character_id, false)


func unlock_character(character_data: CharacterData) -> bool:
	if character_data == null:
		return false

	if is_character_unlocked(character_data):
		return true

	if coins < character_data.unlock_cost:
		return false

	coins -= character_data.unlock_cost
	unlocked_characters[character_data.character_id] = true
	return true


func select_character(character_data: CharacterData) -> void:
	if character_data == null:
		return

	if not is_character_unlocked(character_data):
		return

	selected_character = character_data

func register_player(player: PlayerBase) -> void:
	current_player = player


func unregister_player(player: PlayerBase) -> void:
	if current_player == player:
		current_player = null


func save_player_state(player) -> void:
	if player == null:
		return

	if "weapons" in player:
		saved_weapons = player.weapons.duplicate()

	if "selected_weapon_index" in player:
		saved_selected_weapon_index = player.selected_weapon_index


func restore_player_state(player) -> void:
	if player == null:
		return

	if player.has_method("apply_character_data") and selected_character:
		player.apply_character_data(selected_character)

	var weapons_to_restore: Array[WeaponData] = []

	if not saved_weapons.is_empty():
		weapons_to_restore = saved_weapons.duplicate()
	elif selected_character and not selected_character.starter_weapons.is_empty():
		weapons_to_restore = selected_character.starter_weapons.duplicate()

	if "weapons" in player:
		player.weapons = weapons_to_restore

	if "selected_weapon_index" in player:
		if not saved_weapons.is_empty():
			player.selected_weapon_index = clamp(
				saved_selected_weapon_index,
				0,
				max(player.weapons.size() - 1, 0)
			)
		elif selected_character:
			player.selected_weapon_index = clamp(
				selected_character.starter_selected_weapon_index,
				0,
				max(player.weapons.size() - 1, 0)
			)

	if player.has_method("equip_weapon_index") and player.weapons.size() > 0:
		player.equip_weapon_index(player.selected_weapon_index)

func shake_camera(amount: float):
	if current_camera and current_camera.has_method("shake"):
		current_camera.shake(amount)
		
func request_coin_reward(world_position: Vector2, amount: int) -> void:
	coin_reward_requested.emit(world_position, amount)


func add_coins(amount: int) -> void:
	coins += amount
	coins_changed.emit(coins)

func notify_loot_collected(item_name: String, rarity: ItemRarity.Rarity) -> void:
	loot_collected.emit(item_name, rarity)

func select_passive(passive: PassiveData) -> void:
	selected_passive = passive

func set_input_mode(new_mode: InputMode) -> void:
	_set_mode(new_mode)
