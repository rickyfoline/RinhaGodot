extends Node3D
## Pátio de teste da animação do personagem (sem rig). Abra
## scenes/characters/character_playground.tscn e aperte F6.
## WASD/setas andam, Shift corre, Espaço pula, botão direito + mouse gira a
## câmera, 1 = Herdeiro, 2 = Zé Ninguém. O jogador é o mesmo do hub
## (scenes/player/player.tscn); a animação está no nó Animator dele.

@export var looks: Array[CharacterLook] = []

@onready var player: Player = $Player


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var index: int = event.physical_keycode - KEY_1
		if index >= 0 and index < looks.size():
			player.body.look = looks[index]
