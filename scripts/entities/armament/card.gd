extends Node2D


enum CardType {
	SPADE,
	HEART,
	DIAMOND,
	CLUB,
	JOKER
}


@export var speed := 420.0
@export var damage := 5
@export var lifetime := 2.0

@export_group("Efectos")

@export_range(0.0, 1.0) var heart_heal_chance := 0.08
@export_range(0.0, 1.0) var diamond_coin_chance := 0.25
@export_range(0.0, 1.0) var club_pierce_chance := 0.35

@export var spade_damage_multiplier := 1.35
@export var joker_damage_multiplier := 2.5

@export var rotation_speed := 12.0


var direction := Vector2.RIGHT

var card_type: CardType = CardType.SPADE

var hit_targets: Array[Node] = []

var should_pierce := false


@onready var hitbox: Area2D = $Hitbox
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	hitbox.body_entered.connect(_on_hitbox_body_entered)

	setup_card_visual()
	setup_card_effect()

	await get_tree().create_timer(lifetime).timeout

	queue_free()


func setup_card_visual() -> void:
	match card_type:

		CardType.SPADE:
			play_card_animation("spade")

		CardType.HEART:
			play_card_animation("heart")

		CardType.DIAMOND:
			play_card_animation("diamond")

		CardType.CLUB:
			play_card_animation("club")

		CardType.JOKER:
			play_card_animation("joker")


func play_card_animation(animation_name: String) -> void:
	if sprite.sprite_frames == null:
		return

	if sprite.sprite_frames.has_animation(animation_name):
		sprite.play(animation_name)


func setup_card_effect() -> void:
	should_pierce = false

	match card_type:

		CardType.CLUB:
			should_pierce = randf() <= club_pierce_chance

		CardType.JOKER:
			should_pierce = true

	if GameManager.current_player:
		if GameManager.current_player.has_method("should_projectile_pierce"):

			if GameManager.current_player.should_projectile_pierce():
				should_pierce = true


func _physics_process(delta: float) -> void:
	global_position += direction.normalized() * speed * delta

	sprite.rotation += rotation_speed * delta

func get_card_damage() -> int:
	var final_damage := damage

	match card_type:
		CardType.SPADE:
			final_damage = int(round(final_damage * spade_damage_multiplier))

		CardType.JOKER:
			final_damage = int(round(final_damage * joker_damage_multiplier))

	var player := GameManager.current_player

	if player and player.has_method("get_final_ranged_damage"):
		final_damage = player.get_final_ranged_damage(final_damage)

	return final_damage


func _on_hitbox_body_entered(body: Node2D) -> void:
	if hit_targets.has(body):
		return

	if body.has_method("take_damage") and body.is_in_group("enemy"):

		hit_targets.append(body)

		var card_damage := get_card_damage()

		body.take_damage(
			card_damage,
			global_position
		)

		apply_card_effect(body)

		if GameManager.current_player:
			if GameManager.current_player.has_method("try_apply_projectile_poison"):
				GameManager.current_player.try_apply_projectile_poison(body)

		if not should_pierce:
			queue_free()

		return


	if body is StaticBody2D or body is TileMapLayer:
		queue_free()


func apply_card_effect(enemy: Node2D) -> void:
	match card_type:

		CardType.HEART:
			try_heart_effect()

		CardType.DIAMOND:
			try_diamond_effect(enemy)

		CardType.SPADE:
			pass

		CardType.CLUB:
			pass

		CardType.JOKER:
			pass


func try_heart_effect() -> void:
	if randf() > heart_heal_chance:
		return

	var player := GameManager.current_player

	if player == null:
		return

	if player.current_health_points >= player.max_health_points:
		return

	player.heal(1)


func try_diamond_effect(enemy: Node2D) -> void:
	if enemy == null:
		return

	if "current_health" not in enemy:
		return

	# Solamente funciona si este golpe lo mató
	if enemy.current_health > 0:
		return

	if randf() > diamond_coin_chance:
		return

	GameManager.coin_reward_requested.emit(global_position, 1)


func give_bonus_coin() -> void:
	GameManager.coins += 1
	GameManager.coins_changed.emit(GameManager.coins)
