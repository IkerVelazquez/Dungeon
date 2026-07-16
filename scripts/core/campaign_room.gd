extends Node2D

@export var close_doors_on_enter := true
@export var open_doors_on_clear := true

@export var doors: Array[Node2D] = []

@onready var enemy_spawner = $Spawner
@onready var trigger_area: Area2D = $Spawner/Active_spawner

var activated := false


func _ready() -> void:
	trigger_area.body_entered.connect(_on_trigger_area_body_entered)

	if enemy_spawner:
		enemy_spawner.room_cleared.connect(_on_room_cleared)


func _on_trigger_area_body_entered(body: Node2D) -> void:
	if activated:
		return

	if not body.is_in_group("player"):
		return

	activated = true

	if close_doors_on_enter:
		close_doors()

	if enemy_spawner:
		enemy_spawner.start_room_combat()


func _on_room_cleared() -> void:
	if open_doors_on_clear:
		open_doors()


func close_doors() -> void:
	for door in doors:
		if door and door.has_method("close"):
			door.close()


func open_doors() -> void:
	for door in doors:
		if door and door.has_method("open"):
			door.open()
