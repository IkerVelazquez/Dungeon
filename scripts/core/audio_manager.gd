extends Node

# Canales de audio
@onready var music_player = AudioStreamPlayer.new()
@onready var sfx_player = AudioStreamPlayer.new()
@onready var voice_player = AudioStreamPlayer.new()
@onready var ambient_player = AudioStreamPlayer.new()

var sfx_pool = []
var pool_size = 10
# Volúmenes por categoría (en dB)
var music_volume: float = 0.0      # -20 a 5 dB
var sfx_volume: float = 0.0
var voice_volume: float = 0.0
var ambient_volume: float = 0.0
var master_volume: float = 0.0
var music_tween: Tween = null

# Diccionario para almacenar referencias a sonidos cargados
var sound_cache = {}

# Señales para notificar cambios de volumen
signal volume_changed(category: String, new_volume: float)

func _ready():
	# Crear pool de reproductores SFX
	for i in pool_size:
		var player = AudioStreamPlayer.new()
		player.name = "SFX_Pool_" + str(i)
		player.bus = "SFX"
		add_child(player)
		sfx_pool.append(player)
	# Configurar cada reproductor
	_setup_audio_player(music_player, "Music")
	_setup_audio_player(sfx_player, "SFX")
	_setup_audio_player(voice_player, "Voice")
	_setup_audio_player(ambient_player, "Ambient")
	
	# Agregar los players como hijos
	add_child(music_player)
	add_child(sfx_player)
	add_child(voice_player)
	add_child(ambient_player)
	
	# Cargar configuración guardada (si existe)
	load_audio_settings()

func _setup_audio_player(player: AudioStreamPlayer, bus_name: String):
	player.name = bus_name
	player.bus = bus_name
	player.volume_db = 0.0

# ============================================
# MÉTODOS PARA REPRODUCIR SONIDOS
# ============================================

## Reproduce música con fade (opcional)
func play_music(
	stream: AudioStream,
	fade_out_time: float = 0.5,
	fade_in_time: float = 1.0
) -> void:
	if stream == null:
		return

	# Si ya está sonando exactamente esta canción, no reiniciarla.
	if music_player.stream == stream and music_player.playing:
		return

	# Detener una transición anterior si todavía existe.
	if music_tween and music_tween.is_valid():
		music_tween.kill()

	# Si actualmente hay música, primero hacer fade out.
	if music_player.playing:
		music_tween = create_tween()

		music_tween.tween_property(
			music_player,
			"volume_db",
			-80.0,
			fade_out_time
		)

		await music_tween.finished

		music_player.stop()

	# Cambiar canción.
	music_player.stream = stream
	music_player.volume_db = -80.0
	music_player.play()

	# Fade in hasta el volumen configurado.
	music_tween = create_tween()

	music_tween.tween_property(
		music_player,
		"volume_db",
		music_volume + master_volume,
		fade_in_time
	)

## Reproduce un efecto de sonido (SFX)
func play_sfx(stream: AudioStream, volume_override: float = 0.0):
	play_sfx_pooled(stream, volume_override)

## Reproduce una voz/diálogo
func play_voice(stream: AudioStream, volume_override: float = 0.0):
	if not stream:
		return
	voice_player.stream = stream
	voice_player.volume_db = voice_volume + volume_override
	voice_player.play()

## Reproduce sonido ambiente
func play_ambient(stream: AudioStream):
	if not stream:
		return
	ambient_player.stream = stream
	ambient_player.volume_db = ambient_volume
	ambient_player.play()

# ============================================
# MÉTODOS PARA DETENER SONIDOS
# ============================================

func stop_music(fade_time: float = 0.5) -> void:
	if not music_player.playing:
		return

	if music_tween and music_tween.is_valid():
		music_tween.kill()

	if fade_time <= 0.0:
		music_player.stop()
		music_player.volume_db = music_volume + master_volume
		return

	music_tween = create_tween()

	music_tween.tween_property(
		music_player,
		"volume_db",
		-80.0,
		fade_time
	)

	await music_tween.finished

	music_player.stop()
	music_player.volume_db = music_volume + master_volume

func stop_sfx():
	sfx_player.stop()

func stop_voice():
	voice_player.stop()

func stop_ambient():
	ambient_player.stop()

func stop_all():
	for player in [music_player, sfx_player, voice_player, ambient_player]:
		player.stop()

# ============================================
# CONTROL DE VOLUMEN
# ============================================

func set_master_volume(value: float):
	master_volume = clamp(value, -20, 5)
	_apply_volume_to_all()

func set_music_volume(value: float):
	music_volume = clamp(value, -20, 5)
	music_player.volume_db = music_volume + master_volume
	emit_signal("volume_changed", "music", music_volume)

func set_sfx_volume(value: float):
	sfx_volume = clamp(value, -20, 5)
	sfx_player.volume_db = sfx_volume + master_volume
	emit_signal("volume_changed", "sfx", sfx_volume)

func set_voice_volume(value: float):
	voice_volume = clamp(value, -20, 5)
	voice_player.volume_db = voice_volume + master_volume
	emit_signal("volume_changed", "voice", voice_volume)

func set_ambient_volume(value: float):
	ambient_volume = clamp(value, -20, 5)
	ambient_player.volume_db = ambient_volume + master_volume
	emit_signal("volume_changed", "ambient", ambient_volume)

func _apply_volume_to_all():
	music_player.volume_db = music_volume + master_volume
	sfx_player.volume_db = sfx_volume + master_volume
	voice_player.volume_db = voice_volume + master_volume
	ambient_player.volume_db = ambient_volume + master_volume

# ============================================
# FUNCIONES DE FADE (Transiciones suaves)
# ============================================

func _fade_in(player: AudioStreamPlayer, duration: float):
	var tween = create_tween()
	tween.tween_method(
		func(vol): player.volume_db = vol,
		-80,  # Silencio
		player.volume_db,
		duration
	)
	player.play()

func _fade_out(player: AudioStreamPlayer, duration: float):
	var tween = create_tween()
	tween.tween_method(
		func(vol): player.volume_db = vol,
		player.volume_db,
		-80,
		duration
	)
	tween.tween_callback(player.stop)

# ============================================
# CACHÉ DE SONIDOS (Optimización)
# ============================================

func load_sound(path: String) -> AudioStream:
	if sound_cache.has(path):
		return sound_cache[path]
	
	var stream = load(path)
	if stream:
		sound_cache[path] = stream
		return stream
	else:
		push_error("No se pudo cargar el sonido: ", path)
		return null

# ============================================
# GUARDAR/CARGAR CONFIGURACIÓN
# ============================================

func save_audio_settings():
	var config = ConfigFile.new()
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("audio", "music_volume", music_volume)
	config.set_value("audio", "sfx_volume", sfx_volume)
	config.set_value("audio", "voice_volume", voice_volume)
	config.set_value("audio", "ambient_volume", ambient_volume)
	config.save("user://audio_settings.cfg")

func load_audio_settings():
	var config = ConfigFile.new()
	if config.load("user://audio_settings.cfg") != OK:
		return
	
	master_volume = config.get_value("audio", "master_volume", 0.0)
	music_volume = config.get_value("audio", "music_volume", 0.0)
	sfx_volume = config.get_value("audio", "sfx_volume", 0.0)
	voice_volume = config.get_value("audio", "voice_volume", 0.0)
	ambient_volume = config.get_value("audio", "ambient_volume", 0.0)
	
	_apply_volume_to_all()

func play_sfx_pooled(stream: AudioStream, volume_override: float = 0.0):
	if not stream:
		return

	for player: AudioStreamPlayer in sfx_pool:
		if not player.playing:
			player.stream = stream
			player.volume_db = sfx_volume + master_volume + volume_override
			player.pitch_scale = randf_range(0.96, 1.04)
			player.play()
			return

	var player: AudioStreamPlayer = sfx_pool[0]
	player.stop()
	player.stream = stream
	player.volume_db = sfx_volume + master_volume + volume_override
	player.pitch_scale = randf_range(0.96, 1.04)
	player.play()
