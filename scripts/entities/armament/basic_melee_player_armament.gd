extends Node2D
class_name MeleeWeapon

# =========================================================
# CONFIGURACIÓN DEL ARMA
# =========================================================

@export_group("Weapon Stats")

@export var damage: int = 10
@export var attack_cooldown: float = 0.55
@export var attack_animation: StringName = &"swing"
@export var camera_shake: float = 0.15

@export_group("Weapon Audio")

@export var sound_effect: AudioStream

@export_group("Projectile Settings")

@export var shoots_projectile: bool = false
@export var projectile_scene: PackedScene
@export var projectile_speed: float = 450.0
@export var projectile_damage: int = 10
@export var spawn_point: Marker2D # Opcional: si se deja vacío, sale desde el origen del arma

# =========================================================
# NODOS
# =========================================================

@onready var hitbox: Area2D = $Hitbox
@onready var collision: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var animation_player: AnimationPlayer = $AnimationPlayer

@onready var swing_animations: AnimatedSprite2D = get_node_or_null("Swing")

# =========================================================
# ESTADO DEL ARMA
# =========================================================

var can_attack: bool = true
var is_attacking: bool = false

var cooldown_finished: bool = true

var hit_enemies: Array[Node] = []

var cooldown_timer: Timer


# =========================================================
# INICIALIZACIÓN
# =========================================================

func _ready() -> void:

	# Desactivar hitbox inicialmente.
	collision.set_deferred("disabled", true)

	# Ocultar animación secundaria si existe.
	if swing_animations:
		swing_animations.visible = false

	# Conectar detección de enemigos.
	if not hitbox.body_entered.is_connected(_on_hitbox_body_entered):
		hitbox.body_entered.connect(_on_hitbox_body_entered)

	# Conectar finalización de animaciones.
	if not animation_player.animation_finished.is_connected(_on_animation_finished):
		animation_player.animation_finished.connect(_on_animation_finished)

	# Crear temporizador del cooldown.
	cooldown_timer = Timer.new()
	cooldown_timer.one_shot = true
	cooldown_timer.timeout.connect(_on_cooldown_finished)

	add_child(cooldown_timer)


# =========================================================
# SISTEMA DE ATAQUE
# =========================================================

func attack() -> void:

	# No permitir ataques simultáneos.
	if not can_attack or is_attacking:
		return

	# Comprobar que existe la animación.
	if not animation_player.has_animation(attack_animation):
		push_warning("No existe la animación: " + str(attack_animation))
		return

	var owner_player := get_owner_player()

	# Notificar al jugador que comenzó un ataque.
	if owner_player and owner_player.has_method("on_player_attack"):
		owner_player.on_player_attack()

	# Actualizar estados.
	can_attack = false
	is_attacking = true
	cooldown_finished = false

	# Limpiar enemigos del ataque anterior.
	hit_enemies.clear()

	# Garantizar que el hitbox comience desactivado.
	disable_hitbox()

	# Iniciar cooldown desde el comienzo del ataque.
	if attack_cooldown > 0.0:
		cooldown_timer.start(attack_cooldown)
	else:
		cooldown_finished = true

	# Reproducir animación.
	animation_player.play(attack_animation)

	# Reproducir sonido.
	if sound_effect:
		AudioManager.play_sfx(sound_effect)

	# Animación secundaria opcional.
	if swing_animations:
		swing_animations.visible = true
		swing_animations.frame = 0
		swing_animations.play("default")


# =========================================================
# CONTROL DEL HITBOX Y PROYECTILES
# ESTAS FUNCIONES SE LLAMAN DESDE ANIMATIONPLAYER
# =========================================================

func enable_hitbox() -> void:

	if not is_attacking:
		return

	collision.set_deferred("disabled", false)


func disable_hitbox() -> void:

	collision.set_deferred("disabled", true)


func shoot_projectile() -> void:

	if not shoots_projectile or not is_attacking:
		return

	if not projectile_scene:
		push_warning("shoots_projectile es true, pero falta asignar projectile_scene en el Inspector.")
		return

	var projectile := projectile_scene.instantiate()
	get_tree().current_scene.add_child(projectile)

	# Posición de salida (Marker2D si existe, si no, la posición del arma).
	projectile.global_position = spawn_point.global_position if spawn_point else global_position

	# Dirección hacia donde apunta el arma (funciona tanto si rota como si se voltea con scale.x = -1).
	var shoot_direction := global_transform.x.normalized()

	if projectile.has_method("setup"):
		projectile.setup(shoot_direction, projectile_damage, projectile_speed)


# =========================================================
# DETECCIÓN DE IMPACTOS
# =========================================================

func _on_hitbox_body_entered(body: Node) -> void:

	if not is_attacking:
		return

	if collision.disabled:
		return

	# Evitar golpear dos veces al mismo enemigo.
	if hit_enemies.has(body):
		return

	# Comprobar que el objetivo pueda recibir daño.
	if not body.has_method("take_damage"):
		return

	hit_enemies.append(body)

	# Aplicar daño.
	var final_damage := get_final_damage()

	body.take_damage(final_damage, global_position)


	GameManager.shake_camera(camera_shake)


# =========================================================
# CÁLCULO DE DAÑO
# =========================================================

func get_final_damage() -> int:

	var owner_player := get_owner_player()

	if owner_player and owner_player.has_method("get_final_melee_damage"):
		return owner_player.get_final_melee_damage(damage)

	return damage


# =========================================================
# FINALIZACIÓN DE ANIMACIÓN
# =========================================================

func _on_animation_finished(anim_name: StringName) -> void:

	# Ignorar otras animaciones.
	if anim_name != attack_animation:
		return

	# Finalizar ataque.
	is_attacking = false

	disable_hitbox()

	# Ocultar efecto secundario.
	if swing_animations:
		swing_animations.stop()
		swing_animations.visible = false

	# Si el cooldown ya terminó, permitir atacar.
	if cooldown_finished:
		can_attack = true


# =========================================================
# FINALIZACIÓN DEL COOLDOWN
# =========================================================

func _on_cooldown_finished() -> void:

	cooldown_finished = true

	# No permitir atacar mientras la animación siga activa.
	if not is_attacking:
		can_attack = true


# =========================================================
# CANCELAR ATAQUE
# =========================================================

func cancel_attack() -> void:

	if not is_attacking:
		return

	animation_player.stop()

	disable_hitbox()

	is_attacking = false

	if swing_animations:
		swing_animations.stop()
		swing_animations.visible = false

	if cooldown_finished:
		can_attack = true


# =========================================================
# OBTENER JUGADOR PROPIETARIO
# =========================================================

func get_owner_player() -> Node2D:

	var node := get_parent()

	while node:

		if node is PlayerBase:
			return node

		node = node.get_parent()

	return null
