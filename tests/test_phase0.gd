extends SceneTree
## Teste da Fase 0 (roda sem abrir o editor):
##   godot --headless --path . --script res://tests/test_phase0.gd
## Confere: cena principal abre, autoloads existem, Input Map completo,
## modelos voxel carregam e o save grava/lê o mesmo estado.

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


func _init() -> void:
	await process_frame
	var gs: Node = root.get_node_or_null("GameState")
	var sm: Node = root.get_node_or_null("SaveManager")
	_check(gs != null, "autoload GameState")
	_check(sm != null, "autoload SaveManager")

	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	_check(main.get_node("%Info").text.begins_with("Fase 0 pronta"), "cena principal abre")

	for action in ["move_forward", "move_back", "move_left", "move_right", "run", "jump",
			"grab", "confirm", "cancel", "pause", "use_ability"]:
		_check(InputMap.has_action(action), "ação de input '%s'" % action)

	for path in ["res://art/roosters/caipira_rooster.glb", "res://art/roosters/colorful_rooster.glb"]:
		_check(load(path) is PackedScene, "modelo %s" % path.get_file())

	# Save: grava um estado, apaga da memória, carrega e compara.
	gs.reset_new_game()
	gs.money = 50
	gs.reputation = 3
	gs.character_type = gs.CharacterType.HEIR
	gs.inventory = {"feed_basic": 2}
	_check(sm.save_game(), "salvar")
	gs.reset_new_game()
	_check(sm.load_game(), "carregar")
	_check(gs.money == 50 and gs.reputation == 3, "dinheiro e reputação voltaram")
	_check(gs.character_type == gs.CharacterType.HEIR, "personagem voltou")
	_check(int(gs.inventory.get("feed_basic", 0)) == 2, "inventário voltou")
	sm.delete_save()
	_check(not sm.has_save(), "apagar save")

	print("FASE0_OK" if _failures == 0 else "FASE0_FALHOU (%d)" % _failures)
	quit(_failures)
