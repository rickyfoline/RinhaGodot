extends Node3D
## Vitrine dos personagens: mostra cada CharacterLook lado a lado, girando.
## Abra scenes/characters/character_preview.tscn e aperte F6.
## Setas esquerda/direita giram; Espaço pausa o giro.

@export var looks: Array[CharacterLook] = []
@export var spacing: float = 1.6
@export var spin_speed: float = 0.6

var _spinning := true
var _characters: Array[VoxelCharacter] = []


func _ready() -> void:
	var start_x := -spacing * (looks.size() - 1) / 2.0
	for i in looks.size():
		var character := VoxelCharacter.new()
		character.name = looks[i].display_name.validate_node_name()
		character.look = looks[i]
		character.position = Vector3(start_x + i * spacing, 0, 0)
		add_child(character)
		_characters.append(character)
		var label := Label3D.new()
		label.text = looks[i].display_name
		label.font_size = 48
		label.outline_size = 12
		label.position = character.position + Vector3(0, 2.0, 0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(label)


func _process(delta: float) -> void:
	var turn := 0.0
	if _spinning:
		turn += spin_speed * delta
	turn += Input.get_axis("move_left", "move_right") * 2.0 * delta
	for character in _characters:
		character.rotate_y(turn)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("jump"):
		_spinning = not _spinning
