extends EnemyBase
class_name SlimeEnemy

# =========================================================
# CONFIGURACIÓN DEL SLIME
# =========================================================

@export_group("Movement")
@export var move_speed: float = 65.0

@export_group("Explosion Attack")
@export var damage_type: DamageType.Type
@export var damage_frame: int = 2 # Fotograma de la animación "attack" donde detona

@export_group("Animations")
@export var idle_animation: StringName = &"idle"
@export var walk_animation: StringName = &"walk"
@export var attack_animation: StringName = &"attack" # Animación previa a explotar (hincharse/aviso)
@export var death_animation: StringName = &"death"   # Animación de explosión/muerte

# =========================================================
# NODOS
# =========================================================

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var attack_range: Area2D = $AttackRange
@onready var attack_shape: CollisionShape2D = $AttackRange/CollisionShape2D

# =========================================================
# ESTADO
# =========================================================

var player: PlayerBase = null
var player_in_range: bool = false
var is_exploding: bool = false


# =========================================================
# INICIALIZACIÓN
# =========================================================

func _ready() -> void:
	player = GameManager.current_player

	# Asegurar que attack y death NO estén en bucle.
	if sprite and sprite.sprite_frames:
		if sprite.sprite_frames.has_animation(attack_animation):
			sprite.sprite_frames.set_animation_loop(attack_animation, false)
		if sprite.sprite_frames.has_animation(death_animation):
			sprite.sprite_frames.set_animation_loop(death_animation, false)

	attack_range.body_entered.connect(_on_attack_range_body_entered)
	attack_range.body_exited.connect(_on_attack_range_body_exited)
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.frame_changed.connect(_on_sprite_frame_changed)


# =========================================================
# FÍSICAS Y PERSECUCIÓN
# =========================================================

func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if player == null or not is_instance_valid(player):
		player = GameManager.current_player
		if player == null:
			velocity = Vector2.ZERO
			_play_anim(idle_animation)
			return

	# Si ya inició la secuencia de explosión, se queda quieto hasta detonar.
	if is_exploding:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	# Knockback heredado de EnemyBase.
	if knockback_velocity.length() > 0.1:
		velocity = knockback_velocity
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * delta)
		move_and_slide()
		return

	# Si entra en rango del jugador, iniciar secuencia de explosión.
	if player_in_range:
		start_explosion_sequence()
		return

	# Perseguir al jugador.
	var direction := global_position.direction_to(player.global_position)
	velocity = direction * move_speed
	move_and_slide()

	_face_player()
	_play_anim(walk_animation)


func _face_player() -> void:
	if player == null or sprite == null:
		return

	var diff_x := player.global_position.x - global_position.x
	if abs(diff_x) > 1.0:
		sprite.flip_h = diff_x < 0.0


# =========================================================
# DETECCIÓN DE RANGO Y EXPLOSIÓN
# =========================================================

func _on_attack_range_body_entered(body: Node2D) -> void:
	if body is PlayerBase:
		player_in_range = true


func _on_attack_range_body_exited(body: Node2D) -> void:
	if body is PlayerBase:
		player_in_range = false


func start_explosion_sequence() -> void:
	if is_exploding or is_dead:
		return

	is_exploding = true
	velocity = Vector2.ZERO
	_face_player()

	if sprite.sprite_frames and sprite.sprite_frames.has_animation(attack_animation):
		sprite.play(attack_animation)
	else:
		# Si no tiene animación de aviso, detona al instante.
		detonate()


func _on_sprite_frame_changed() -> void:
	if not is_exploding or is_dead:
		return

	if sprite.animation != attack_animation:
		return

	var total_frames := sprite.sprite_frames.get_frame_count(attack_animation)
	var target_frame := mini(damage_frame, total_frames - 1)

	if sprite.frame == target_frame:
		detonate()


func detonate() -> void:
	if is_dead:
		return

	# Solo daña al jugador si sigue dentro del área al momento de explotar.
	if player_in_range and player != null and is_instance_valid(player):
		if player.has_method("take_damage"):
			player.take_damage(damage, damage_type)

	# Ejecutar muerte/explosión (emite "died" y borra el nodo tras la animación).
	die()


# =========================================================
# MUERTE / EXPLOSIÓN FINAL
# =========================================================

func die() -> void:
	if is_dead:
		return

	is_dead = true
	is_exploding = false
	velocity = Vector2.ZERO

	# Desactivar colisiones inmediatamente.
	if body_collision:
		body_collision.set_deferred("disabled", true)
	if attack_shape:
		attack_shape.set_deferred("disabled", true)

	# Avisar al manejador de hordas para que cuente como baja.
	died.emit()

	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(death_animation):
		sprite.play(death_animation)
		await sprite.animation_finished

	queue_free()


# =========================================================
# CALLBACKS Y HELPERS
# =========================================================

func _on_animation_finished() -> void:
	if is_dead:
		return

	# Respaldo por si la animación de ataque termina sin haber alcanzado damage_frame.
	if sprite.animation == attack_animation and is_exploding:
		detonate()


func _play_anim(anim_name: StringName) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return

	if sprite.sprite_frames.has_animation(anim_name) and sprite.animation != anim_name:
		sprite.play(anim_name)
