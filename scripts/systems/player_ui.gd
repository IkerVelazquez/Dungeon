extends Control

@export var flying_coin_texture: Texture2D
@export var flying_coin_size := Vector2(16, 16)
@export var fly_duration := 0.55
@export var coin_collect_sound: AudioStream

@export var weapon_icon_size := Vector2(32, 32)

@onready var coin_counter: Control = $CoinCounter
@onready var coin_icon: TextureRect = $CoinCounter/CoinIcon
@onready var coin_label: Label = $CoinCounter/CoinLabel

@onready var slot_1: Sprite2D = $Equipment/EquipmentSlot
@onready var slot_2: Sprite2D = $Equipment/EquipmentSlot2

@onready var icon_1: Sprite2D = $Equipment/EquipmentSlot/Icon
@onready var icon_2: Sprite2D = $Equipment/EquipmentSlot2/Icon


@onready var health_bar: ProgressBar = $Stats/HealthContainer/HealthBar
@onready var shield_bar: ProgressBar = $Stats/ShieldContainer/ShiedlBar

@onready var loot_toast_container: VBoxContainer = $LootToastContainer

@onready var passive_icon: TextureRect = $PassiveIcon

@onready var touch_controls: Control = $TouchControls
@onready var xbox_prompts: Control = $XboxPrompts

var player: PlayerBase


func _ready() -> void:
	await get_tree().process_frame

	player = GameManager.current_player
	GameManager.loot_collected.connect(_on_loot_collected)

	if player and player.has_signal("weapons_changed"):
		player.weapons_changed.connect(_on_player_weapons_changed)
		_on_player_weapons_changed(player.weapons, player.selected_weapon_index)
		
	if player:
		player.player_stats_changed.connect(_on_player_stats_changed)

		_on_player_stats_changed(
			player.current_health_points,
			player.max_health_points,
			player.current_shield_points,
			player.max_shield_points
		)
		
	coin_counter.pivot_offset = coin_counter.size / 2.0
	GameManager.coin_reward_requested.connect(_on_coin_reward_requested)
	GameManager.coins_changed.connect(_on_coins_changed)

	_on_coins_changed(GameManager.coins)
	
	if GameManager.selected_passive and GameManager.selected_passive.icon:
		passive_icon.texture = GameManager.selected_passive.icon
	else:
		passive_icon.visible = false
		
	GameManager.input_mode_changed.connect(_on_input_mode_changed)
	# Aplicar el estado inicial apenas cargue la escena.
	_on_input_mode_changed(GameManager.current_mode)

func _on_input_mode_changed(mode: GameManager.InputMode) -> void:
	var using_xbox := (mode == GameManager.InputMode.XBOX)

	# Si hay mando de Xbox, oculta los botones táctiles y muestra los iconos de Xbox.
	#touch_controls.visible = not using_xbox
	xbox_prompts.visible = using_xbox
	
func _on_player_weapons_changed(
	weapons: Array[WeaponData],
	selected_index: int
) -> void:

	icon_1.texture = null
	icon_2.texture = null

	if weapons.size() > 0 and weapons[0]:
		icon_1.texture = weapons[0].icon
		fit_weapon_icon(icon_1)

	if weapons.size() > 1 and weapons[1]:
		icon_2.texture = weapons[1].icon
		fit_weapon_icon(icon_2)

	slot_1.modulate = Color.WHITE
	slot_2.modulate = Color.WHITE

	if selected_index == 0:
		slot_1.modulate = Color.YELLOW
	elif selected_index == 1:
		slot_2.modulate = Color.YELLOW

func _on_player_stats_changed(
	current_health: int,
	max_health: int,
	current_shield: int,
	max_shield: int
) -> void:
	health_bar.max_value = max_health
	health_bar.value = current_health

	shield_bar.max_value = max_shield
	shield_bar.value = current_shield

func _on_coin_reward_requested(world_position: Vector2, amount: int) -> void:
	spawn_flying_coin(world_position, amount)


func _on_coins_changed(new_amount: int) -> void:
	coin_label.text = str(new_amount)
	
func spawn_flying_coin(world_position: Vector2, amount: int) -> void:
	if flying_coin_texture == null:
		GameManager.add_coins(amount)
		play_coin_counter_bounce()
		return

	var coin := TextureRect.new()
	coin.texture = flying_coin_texture
	coin.custom_minimum_size = flying_coin_size
	coin.size = flying_coin_size
	coin.pivot_offset = flying_coin_size / 2.0
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	add_child(coin)

	var start_pos := world_to_ui_position(world_position)
	var target_pos := coin_icon.global_position + coin_icon.size / 2.0

	coin.global_position = start_pos - flying_coin_size / 2.0

	var tween := create_tween()
	tween.set_parallel(true)

	tween.tween_property(
		coin,
		"global_position",
		target_pos - flying_coin_size / 2.0,
		fly_duration
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	tween.tween_property(
		coin,
		"scale",
		Vector2(0.4, 0.4),
		fly_duration
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)

	await tween.finished

	coin.queue_free()
	AudioManager.play_sfx(coin_collect_sound, 8.0)
	GameManager.add_coins(amount)
	play_coin_counter_bounce()

func world_to_ui_position(world_position: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * world_position
	
func play_coin_counter_bounce() -> void:
	var original_scale := coin_counter.scale

	var tween := create_tween()
	tween.tween_property(
		coin_counter,
		"scale",
		original_scale * 1.18,
		0.08
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	tween.tween_property(
		coin_counter,
		"scale",
		original_scale,
		0.12
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_loot_collected(item_name: String, rarity: ItemRarity.Rarity) -> void:
	var label := Label.new()
	label.text = item_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.modulate = ItemRarity.get_color(rarity)

	loot_toast_container.add_child(label)
	animate_loot_label(label)
	
func animate_loot_label(label: Label) -> void:
	label.modulate.a = 1.0

	var start_position := label.position
	var target_position := start_position + Vector2(0, -18)

	var tween := create_tween()
	tween.set_parallel(true)

	tween.tween_property(label, "position", target_position, 0.8)
	tween.tween_property(label, "modulate:a", 0.0, 0.8)

	await tween.finished

	if is_instance_valid(label):
		label.queue_free()

func fit_weapon_icon(icon: Sprite2D) -> void:
	if icon.texture == null:
		return

	var texture_size := icon.texture.get_size()

	var scale_factor: float = min(
		weapon_icon_size.x / texture_size.x,
		weapon_icon_size.y / texture_size.y
	)

	icon.scale = Vector2.ONE * scale_factor
