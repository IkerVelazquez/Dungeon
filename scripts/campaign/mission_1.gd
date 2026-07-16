extends Node2D

@export var theme : AudioStream

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	AudioManager.play_music(theme)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
