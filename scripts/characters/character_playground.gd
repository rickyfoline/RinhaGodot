extends Node3D
## Pátio de teste do personagem jogável. Abra
## scenes/characters/character_playground.tscn e aperte F6.
## WASD/setas andam, Shift corre, Espaço pula, 1 = Herdeiro, 2 = Zé Ninguém.
## A câmera segue o personagem de cima, em 3/4 (provisória; a câmera de
## 3ª pessoa com SpringArm3D é outra tarefa da Fase 2).

@export var looks: Array[CharacterLook] = []
## Distância da câmera ao personagem (atrás e acima).
@export var camera_offset: Vector3 = Vector3(0, 4.2, 6.0)
## Quão rápido a câmera alcança o personagem.
@export var camera_follow_speed: float = 5.0

@onready var player: PlayerCharacter = $PlayerCharacter
@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	player.camera = camera
	camera.global_position = player.global_position + camera_offset
	camera.look_at(player.global_position + Vector3.UP * 0.9)


func _process(delta: float) -> void:
	var target := player.global_position + camera_offset
	camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-camera_follow_speed * delta))
	camera.look_at(camera.global_position - camera_offset + Vector3.UP * 0.9)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var index: int = event.physical_keycode - KEY_1
		if index >= 0 and index < looks.size():
			player.look = looks[index]
