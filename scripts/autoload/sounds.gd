class_name Sounds
## Atalho para tocar efeitos de qualquer script: Sounds.play(&"hit").
## Usa o autoload "Sfx" (scripts/autoload/sfx.gd); sem ele (ex.: cena isolada), não faz nada.


static func play(id: StringName, volume_db := 0.0, pitch_jitter := 0.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var sfx := tree.root.get_node_or_null("Sfx") if tree else null
	if sfx:
		sfx.play(id, volume_db, pitch_jitter)
