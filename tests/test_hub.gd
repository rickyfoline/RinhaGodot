extends SceneTree
## Teste do mundo (HUB, Fases 2 e 7):
##   godot --headless --path . --script res://tests/test_hub.gd
## Confere o jogo novo, as 4 zonas, o jogador andando e colidindo, o texto
## "E: ...", o "em breve", a progressão da arena e a entrada na arena.

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _init() -> void:
	await process_frame
	root.get_node("SaveManager").enabled = false  # não mexe no save do jogador
	Tutorial.enabled = false  # sem cartões de dica no meio do teste
	var gs: Node = root.get_node("GameState")
	gs.reset_new_game()
	var arena := load("res://data/world/farm_arena.tres") as ArenaData

	# --- Progressão da arena (sem cena) ---
	_check(arena.fight_count() == 3, "Arena da Fazenda tem 3 lutas")
	_check(ArenaRun.next_fight(arena) == 0, "começa na Luta 1")
	_check(not ArenaRun.record_result(arena, 0, true) and ArenaRun.next_fight(arena) == 1, "venceu a 1: próxima é a 2")
	_check(not ArenaRun.record_result(arena, 1, false) and ArenaRun.next_fight(arena) == 1, "perdeu a 2: repete a 2")
	_check(ArenaRun.record_result(arena, 1, true) == false and ArenaRun.next_fight(arena) == 2, "venceu a 2: próxima é a 3")
	_check(ArenaRun.record_result(arena, 2, true) and ArenaRun.next_fight(arena) == 0, "venceu a 3: arena completa e zera")
	ArenaRun.set_fight(arena, 2)
	ArenaRun.reset()
	_check(ArenaRun.next_fight(arena) == 0, "galinheiro zera o progresso")

	# --- Mundo ---
	gs.start_new_game(load("res://data/characters/heir.tres"))  # como se viesse do menu
	ArenaRun.set_fight(arena, 1)  # Progresso guardado ao sair para o mundo.
	Hub.spawn_point = &"arena"
	var hub: Hub = load("res://scenes/world/hub.tscn").instantiate()
	hub.use_save = false
	root.add_child(hub)
	current_scene = hub
	await _frames(30)
	_check(gs.owned_roosters.size() == 1 and gs.owned_roosters[0].nickname == "Carijó", "jogo novo ganha o galo Carijó")
	_check(gs.money == 50 and gs.character_type == 1, "jogo novo: R$50 e Herdeiro")
	_check(ArenaRun.next_fight(arena) == 1, "voltar ao mundo mantém a Luta 2")

	var actions := {}
	for item in hub.interactables:
		actions[item.action] = actions.get(item.action, 0) + 1
	for a in [&"arena", &"coop", &"farm_store", &"bar", &"newsstand", &"home", &"breeding", &"barn"]:
		_check(actions.has(a), "existe interação '%s'" % a)
	_check(actions.get(&"neighbor", 0) == 4, "4 vizinhos no bairro")
	var mmi := hub.get_node("Voxels") as MultiMeshInstance3D
	_check(mmi.multimesh.instance_count > 1500, "mundo voxel montado (%d cubos)" % mmi.multimesh.instance_count)

	var player := hub.player
	_check(player.global_position.distance_to(Vector3(6, 0, -18.5)) < 1.0, "volta da arena aparece na porta da arena")
	_check(player.is_on_floor() and absf(player.global_position.y) < 0.15, "jogador fica de pé no chão (y=%.2f)" % player.global_position.y)

	# Andar até o portão da arena: o texto "E: Entrar..." aparece.
	player.global_position = Vector3(7, 0.05, -21.0)
	await _frames(10)
	_check(hub.hud.prompt_text().begins_with("E: Entrar na Arena da Fazenda"), "perto do portão: '%s'" % hub.hud.prompt_text())

	# Parede da arena bloqueia: empurrar para o norte a partir do portão lateral não atravessa.
	player.global_position = Vector3(13.5, 0.05, -24.0)
	await _frames(5)
	Input.action_press("move_left")
	await _frames(60)
	Input.action_release("move_left")
	# (a direção depende da câmera; só garante que ninguém afunda no chão)
	_check(player.global_position.y > -0.2, "andar não atravessa o chão")

	# A Banca ainda não existe: "em breve".
	for item in hub.interactables:
		if item.action == &"newsstand":
			item.interact(player)
			break
	_check(hub.hud.toast_text().contains("em breve"), "Banca mostra 'em breve'")

	# Galinheiro: zera a arena e abre a tela do slot (o jogador fica parado).
	for item in hub.interactables:
		if item.action == &"coop":
			item.interact(player)
			break
	await _frames(3)
	_check(ArenaRun.next_fight(arena) == 0, "galinheiro zera a arena")
	_check(hub.coop_screen != null and not player.is_physics_processing(), "galinheiro abre a tela e trava o jogador")
	_check(gs.item_count(&"feed_corn") == 3, "jogo novo tem 3 Rações de Milho")
	if hub.coop_screen:
		hub.coop_screen.close()
	await _frames(3)
	_check(hub.coop_screen == null and player.is_physics_processing(), "fechar a tela solta o jogador")

	# Galo exausto não entra.
	gs.owned_roosters[0].wear = 100.0
	for item in hub.interactables:
		if item.action == &"arena":
			item.interact(player)
			break
	await _frames(3)
	_check(current_scene == hub and hub.hud.toast_text().contains("exausto"), "galo exausto não entra na arena")
	gs.owned_roosters[0].wear = 8.0

	# Entrar na arena abre a luta 1 da Arena da Fazenda.
	for item in hub.interactables:
		if item.action == &"arena":
			item.interact(player)
			break
	await _frames(20)
	var bm := current_scene.get_node_or_null("BattleManager") as BattleManager if current_scene else null
	print("  cena atual: %s" % (current_scene.name if current_scene else "nenhuma"))
	_check(bm != null, "entrar abre a cena da luta")
	if bm:
		_check(bm.arena_data == arena and bm.fight_index == 0, "luta é a 1 da Arena da Fazenda")
		_check(bm.opponent.display_name == arena.opponents[0].display_name, "oponente: %s" % bm.opponent.display_name)
		_check(bm.player_data == gs.owned_roosters[0], "luta usa o galo do jogador")
		# "Ir ao mundo" volta ao HUB, na porta da arena.
		bm._on_go_to_world()
		await _frames(20)
		var back := current_scene as Hub
		_check(back != null, "'Ir ao mundo' volta ao HUB")
		if back:
			_check(back.player.global_position.distance_to(Vector3(6, 0, -18.5)) < 1.0, "reaparece na porta da arena")

	print("HUB_OK" if _failures == 0 else "HUB_FALHOU (%d)" % _failures)
	quit(_failures)
