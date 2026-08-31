extends Node


enum CombatType {
	MELEE,
	RANGED
}


enum TacticalRole {
	PRESSURE,
	FLANK_LEFT,
	FLANK_RIGHT,
	CUT_OFF,

	BACKLINE,
	ORBIT_LEFT,
	ORBIT_RIGHT,

	HOLD
}


@export_group("Coordination")
@export var coordination_radius: float = 600.0
@export var reassignment_interval: float = 0.75


@export_group("Melee")
@export var max_simultaneous_melee_attackers: int = 2

# Distancia del anillo melee
@export var melee_slot_radius: float = 11.0

# Número de posiciones alrededor del jugador
@export var melee_slot_count: int = 8


@export_group("Ranged")

# Distancia del anillo ranged
@export var ranged_slot_radius: float = 190.0

@export var ranged_slot_count: int = 10


@export_group("Slot Behaviour")

# Qué tan cerca debe estar de su slot
# para considerarlo alcanzado.
@export var slot_arrival_distance: float = 18.0

# Los anillos pueden rotar lentamente.
@export var rotate_slots: bool = true

# Velocidad angular.
@export var slot_rotation_speed: float = 0.18

@export var slot_angle_randomness: float = 0.12
@export var slot_radius_randomness: float = 12.0


var _enemies: Dictionary = {}

var _roles: Dictionary = {}

# enemy_id -> slot index
var _enemy_slots: Dictionary = {}

# slot key -> enemy id
#
# Ejemplo:
# "melee_0" -> 123456
# "ranged_4" -> 987654
var _occupied_slots: Dictionary = {}


var _active_melee_attackers: Dictionary = {}


var _reassignment_timer: float = 0.0

var _slot_rotation: float = 0.0

var _slot_angle_offsets: Dictionary = {}
var _slot_radius_offsets: Dictionary = {}



func _process(delta: float) -> void:

	if rotate_slots:
		_slot_rotation += slot_rotation_speed * delta


	_cleanup_invalid_enemies()
	_cleanup_attackers()


	_reassignment_timer -= delta

	if _reassignment_timer <= 0.0:

		_reassignment_timer = reassignment_interval

		_assign_roles_and_slots()



# ============================================================
# REGISTRATION
# ============================================================

func register_enemy(
	enemy: Node2D,
	combat_type: CombatType
) -> void:

	if enemy == null:
		return

	var id: int = enemy.get_instance_id()

	_enemies[id] = {
		"ref": weakref(enemy),
		"type": combat_type
	}

	_roles[id] = TacticalRole.HOLD

	_slot_angle_offsets[id] = randf_range(
		-slot_angle_randomness,
		slot_angle_randomness
	)

	_slot_radius_offsets[id] = randf_range(
		-slot_radius_randomness,
		slot_radius_randomness
	)



func unregister_enemy(enemy: Node2D) -> void:

	if enemy == null:
		return

	var id: int = enemy.get_instance_id()

	_release_slot_by_enemy_id(id)

	_enemies.erase(id)
	_roles.erase(id)
	_active_melee_attackers.erase(id)

	_slot_angle_offsets.erase(id)
	_slot_radius_offsets.erase(id)



# ============================================================
# CLEANUP
# ============================================================

func _cleanup_invalid_enemies() -> void:

	var ids := _enemies.keys()


	for id in ids:

		var data: Dictionary = _enemies[id]

		var enemy_ref: WeakRef = data["ref"]

		var enemy = enemy_ref.get_ref()


		if enemy == null or not is_instance_valid(enemy):

			_release_slot_by_enemy_id(id)

			_enemies.erase(id)
			_roles.erase(id)
			_active_melee_attackers.erase(id)

			_slot_angle_offsets.erase(id)
			_slot_radius_offsets.erase(id)



func _cleanup_attackers() -> void:

	var ids := _active_melee_attackers.keys()


	for id in ids:

		var enemy_ref: WeakRef = _active_melee_attackers[id]

		var enemy = enemy_ref.get_ref()


		if enemy == null or not is_instance_valid(enemy):

			_active_melee_attackers.erase(id)

			continue


		if enemy.get("is_dead") == true:

			_active_melee_attackers.erase(id)



# ============================================================
# ROLE + SLOT ASSIGNMENT
# ============================================================

func _assign_roles_and_slots() -> void:

	var player = GameManager.current_player


	if player == null or not is_instance_valid(player):
		return


	var melee_enemies: Array[Node2D] = []

	var ranged_enemies: Array[Node2D] = []


	for id in _enemies.keys():

		var data: Dictionary = _enemies[id]

		var enemy_ref: WeakRef = data["ref"]

		var enemy = enemy_ref.get_ref()


		if enemy == null:
			continue


		if not is_instance_valid(enemy):
			continue


		if not (enemy is Node2D):
			continue


		if enemy.get("is_dead") == true:
			continue


		var enemy_2d := enemy as Node2D


		var distance_to_player: float = (
			enemy_2d.global_position.distance_to(
				player.global_position
			)
		)


		if distance_to_player > coordination_radius:

			_roles[id] = TacticalRole.HOLD

			_release_slot_by_enemy_id(id)

			continue


		var combat_type: int = int(
			data["type"]
		)


		if combat_type == CombatType.MELEE:

			melee_enemies.append(
				enemy_2d
			)

		elif combat_type == CombatType.RANGED:

			ranged_enemies.append(
				enemy_2d
			)



	_assign_melee_roles(
		melee_enemies
	)


	_assign_ranged_roles(
		ranged_enemies,
		melee_enemies.size()
	)


	_assign_slots(
		melee_enemies,
		CombatType.MELEE
	)


	_assign_slots(
		ranged_enemies,
		CombatType.RANGED
	)



# ============================================================
# ROLES
# ============================================================

func _assign_melee_roles(
	enemies: Array[Node2D]
) -> void:

	for i in range(
		enemies.size()
	):

		var enemy: Node2D = enemies[i]

		var id: int = enemy.get_instance_id()


		match i % 4:

			0:
				_roles[id] = TacticalRole.PRESSURE

			1:
				_roles[id] = TacticalRole.FLANK_LEFT

			2:
				_roles[id] = TacticalRole.FLANK_RIGHT

			3:
				_roles[id] = TacticalRole.CUT_OFF



func _assign_ranged_roles(
	enemies: Array[Node2D],
	melee_count: int
) -> void:

	for i in range(
		enemies.size()
	):

		var enemy: Node2D = enemies[i]

		var id: int = enemy.get_instance_id()


		if melee_count > 0:

			match i % 5:

				0:
					_roles[id] = TacticalRole.BACKLINE

				1:
					_roles[id] = TacticalRole.FLANK_LEFT

				2:
					_roles[id] = TacticalRole.FLANK_RIGHT

				3:
					_roles[id] = TacticalRole.ORBIT_LEFT

				4:
					_roles[id] = TacticalRole.ORBIT_RIGHT

		else:

			match i % 5:

				0:
					_roles[id] = TacticalRole.PRESSURE

				1:
					_roles[id] = TacticalRole.FLANK_LEFT

				2:
					_roles[id] = TacticalRole.FLANK_RIGHT

				3:
					_roles[id] = TacticalRole.ORBIT_LEFT

				4:
					_roles[id] = TacticalRole.ORBIT_RIGHT



func get_role(
	enemy: Node2D
) -> TacticalRole:

	if enemy == null:
		return TacticalRole.HOLD


	var id: int = enemy.get_instance_id()


	if not _roles.has(id):
		return TacticalRole.HOLD


	return _roles[id]



# ============================================================
# SLOT ASSIGNMENT
# ============================================================

func _assign_slots(
	enemies: Array[Node2D],
	combat_type: CombatType
) -> void:

	for enemy in enemies:

		var id: int = enemy.get_instance_id()


		# Si ya tiene un slot válido,
		# no lo cambiamos.
		if _enemy_slots.has(id):

			var current_slot: int = int(
				_enemy_slots[id]
			)

			var current_key := _get_slot_key(
				combat_type,
				current_slot
			)


			if _occupied_slots.get(
				current_key,
				-1
			) == id:

				continue


		var new_slot := _find_best_free_slot(
			enemy,
			combat_type
		)


		if new_slot != -1:

			_reserve_slot(
				enemy,
				combat_type,
				new_slot
			)



func _find_best_free_slot(
	enemy: Node2D,
	combat_type: CombatType
) -> int:

	var player = GameManager.current_player


	if player == null:
		return -1


	var count := melee_slot_count


	if combat_type == CombatType.RANGED:

		count = ranged_slot_count


	var best_slot := -1

	var best_distance := INF


	for slot_index in range(count):

		var key := _get_slot_key(
			combat_type,
			slot_index
		)


		if _occupied_slots.has(key):
			continue


		var slot_position := _calculate_slot_position(
			combat_type,
			slot_index
		)


		var distance: float = (
			enemy.global_position.distance_to(
				slot_position
			)
		)


		if distance < best_distance:

			best_distance = distance

			best_slot = slot_index


	return best_slot



func _reserve_slot(
	enemy: Node2D,
	combat_type: CombatType,
	slot_index: int
) -> void:

	var id: int = enemy.get_instance_id()


	_release_slot_by_enemy_id(id)


	var key := _get_slot_key(
		combat_type,
		slot_index
	)


	_enemy_slots[id] = slot_index

	_occupied_slots[key] = id



func _release_slot_by_enemy_id(
	enemy_id: int
) -> void:

	if not _enemy_slots.has(enemy_id):
		return


	var data = _enemies.get(
		enemy_id,
		null
	)


	if data != null:

		var combat_type: int = int(
			data["type"]
		)


		var slot_index: int = int(
			_enemy_slots[enemy_id]
		)


		var key := _get_slot_key(
			combat_type,
			slot_index
		)


		_occupied_slots.erase(key)


	_enemy_slots.erase(enemy_id)



func _get_slot_key(
	combat_type: CombatType,
	slot_index: int
) -> String:

	if combat_type == CombatType.MELEE:

		return "melee_%d" % slot_index


	return "ranged_%d" % slot_index



# ============================================================
# SLOT POSITION
# ============================================================

func _calculate_slot_position(
	combat_type: CombatType,
	slot_index: int
) -> Vector2:

	var player = GameManager.current_player


	if player == null:
		return Vector2.ZERO


	var slot_count: int = melee_slot_count

	var radius: float = melee_slot_radius

	var rotation_offset: float = 0.0


	if combat_type == CombatType.RANGED:

		slot_count = ranged_slot_count

		radius = ranged_slot_radius

		if rotate_slots:
			rotation_offset = _slot_rotation


	if slot_count <= 0:

		return player.global_position


	var angle_step: float = (
		TAU / float(slot_count)
	)


	var angle: float = (
		float(slot_index) * angle_step
		+ rotation_offset
	)


	var direction: Vector2 = Vector2.RIGHT.rotated(
		angle
	)


	return (
		player.global_position
		+ direction * radius
	)


func get_slot_position(
	enemy: Node2D
) -> Vector2:

	if enemy == null:
		return Vector2.ZERO

	var id: int = enemy.get_instance_id()

	if not _enemy_slots.has(id):
		return enemy.global_position

	if not _enemies.has(id):
		return enemy.global_position

	var data: Dictionary = _enemies[id]

	var combat_type: int = int(
		data["type"]
	)

	var slot_index: int = int(
		_enemy_slots[id]
	)

	var base_position: Vector2 = _calculate_slot_position(
		combat_type,
		slot_index
	)

	var player = GameManager.current_player

	if player == null:
		return base_position

	var direction: Vector2 = (
		player.global_position.direction_to(
			base_position
		)
	)

	var angle_offset: float = float(
		_slot_angle_offsets.get(
			id,
			0.0
		)
	)

	var radius_offset: float = float(
		_slot_radius_offsets.get(
			id,
			0.0
		)
	)

	direction = direction.rotated(
		angle_offset
	)

	var radius: float = (
		player.global_position.distance_to(
			base_position
		)
		+ radius_offset
	)

	return (
		player.global_position
		+ direction * radius
	)


func has_slot(
	enemy: Node2D
) -> bool:

	if enemy == null:
		return false


	return _enemy_slots.has(
		enemy.get_instance_id()
	)



func is_at_slot(
	enemy: Node2D
) -> bool:

	if not has_slot(enemy):
		return false


	var slot_position := get_slot_position(
		enemy
	)


	return (
		enemy.global_position.distance_to(
			slot_position
		)
		<= slot_arrival_distance
	)



# ============================================================
# MELEE ATTACK COORDINATION
# ============================================================

func request_melee_attack(
	enemy: Node2D
) -> bool:

	if enemy == null:
		return false


	_cleanup_attackers()


	var id: int = enemy.get_instance_id()


	if _active_melee_attackers.has(id):
		return true


	if _active_melee_attackers.size() \
	>= max_simultaneous_melee_attackers:

		return false


	_active_melee_attackers[id] = weakref(
		enemy
	)


	return true



func release_melee_attack(
	enemy: Node2D
) -> void:

	if enemy == null:
		return


	_active_melee_attackers.erase(
		enemy.get_instance_id()
	)

func get_melee_approach_position(
	enemy: Node2D,
	desired_distance: float
) -> Vector2:

	if enemy == null:
		return Vector2.ZERO

	var player = GameManager.current_player

	if player == null:
		return enemy.global_position

	var id: int = enemy.get_instance_id()

	if not _enemy_slots.has(id):
		return player.global_position

	if not _enemies.has(id):
		return player.global_position

	var data: Dictionary = _enemies[id]

	var combat_type: int = int(
		data["type"]
	)

	if combat_type != CombatType.MELEE:
		return get_slot_position(enemy)

	var slot_index: int = int(
		_enemy_slots[id]
	)

	if melee_slot_count <= 0:
		return player.global_position

	var angle_step: float = TAU / float(
		melee_slot_count
	)

	var angle: float = (
		float(slot_index) * angle_step
	)

	var direction: Vector2 = Vector2.RIGHT.rotated(
		angle
	)

	var angle_offset: float = float(
		_slot_angle_offsets.get(
			id,
			0.0
		)
	)

	direction = direction.rotated(
		angle_offset
	)

	return (
		player.global_position
		+ direction * desired_distance
	)
