extends Resource
class_name EnemySpawnData

@export var enemy_name: String = "Enemy"
@export var enemy_scene: PackedScene

@export var min_count: int = 1
@export var max_count: int = 3

@export_range(0.0, 100.0) var spawn_chance := 100.0
@export_range(0.0, 100.0) var chance_increase_per_round := 0.0
@export_range(0.0, 100.0) var max_spawn_chance := 100.0
