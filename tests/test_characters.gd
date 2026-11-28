extends SceneTree
## Teste headless do personagem voxel modular.
## Rodar: godot --headless --path . --script res://tests/test_characters.gd

const LOOKS := ["res://data/characters/looks/heir_look.tres", "res://data/characters/looks/nobody_look.tres"]
const PARTS := ["Head", "Torso", "ArmL", "ArmR", "LegL", "LegR"]


var _frames := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 2:
		return false  # Espera a árvore de cenas ficar pronta.
	var ok := true
	for path in LOOKS:
		var look := load(path) as CharacterLook
		if look == null:
			push_error("Look não carregou: %s" % path); ok = false; continue
		var character := VoxelCharacter.new()
		character.look = look
		root.add_child(character)
		for part in PARTS:
			var mi := character.get_part(part)
			if mi == null or mi.mesh == null or mi.mesh.get_surface_count() == 0:
				push_error("%s sem a parte %s" % [look.display_name, part]); ok = false
		# Trocar o look remonta a base sem duplicar partes.
		character.look = load(LOOKS[0])
		if character.get_child_count() != PARTS.size():
			push_error("Partes duplicadas ao trocar o look"); ok = false
		character.queue_free()
	var preview := load("res://scenes/characters/character_preview.tscn")
	if preview == null:
		push_error("Cena de vitrine não carregou"); ok = false
	print("CHARACTERS_OK" if ok else "CHARACTERS_FAIL")
	quit(0 if ok else 1)
	return true
