extends SceneTree
## Teste do tutorial e das dicas:
##   godot --headless --path . --script res://tests/test_tutorial.gd

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


func _frames(n := 3) -> void:
	for i in n:
		await physics_frame


func _init() -> void:
	await process_frame
	root.get_node("SaveManager").enabled = false
	var gs: Node = root.get_node("GameState")

	_check(Tutorial.topics().size() == 7, "Guia do Criador tem 7 assuntos")
	gs.start_new_game(load("res://data/characters/nobody.tres"))
	_check(Tutorial.steps().size() == 10, "Zé Ninguém tem 10 passos (com o galo)")
	gs.start_new_game(load("res://data/characters/heir.tres"))
	_check(Tutorial.steps().size() == 9, "Herdeiro tem 9 passos")

	var hub: Hub = load("res://scenes/world/hub.tscn").instantiate()
	hub.use_save = false
	root.add_child(hub)
	current_scene = hub
	await _frames(20)
	_check(Tutorial.current_step().event == &"moved", "começa em 'andar'")
	_check(hub.hud.tutorial_panel.visible, "painel do tutorial aparece")
	Input.action_press("move_right")
	await _frames(90)
	Input.action_release("move_right")
	await _frames(5)
	_check(Tutorial.current_step().event == &"camera_turned", "andar conclui o passo 1")
	hub.player.camera_yaw.rotation.y += 1.0
	await _frames()
	_check(Tutorial.current_step().event == &"jumped", "girar a câmera conclui o passo 2")
	Input.action_press("jump")
	await _frames(8)
	Input.action_release("jump")
	_check(Tutorial.current_step().event == &"feed_sack", "pular conclui o passo 3")
	_check(hub.hud.waypoint.target != Vector3.INF, "marcador aponta o saco de ração")
	hub._take_feed_sack()
	_check(Tutorial.current_step().event == &"coop_closed", "pegar o saco conclui o passo 4")

	# Dica de primeira vez no galinheiro.
	hub.open_coop()
	await _frames()
	var tip := hub.coop_screen.get_node_or_null("TipCard") as TipCard
	_check(tip != null, "galinheiro mostra a dica na primeira vez")
	tip.ok_button.pressed.emit()
	await _frames()
	hub.coop_screen.close()
	await _frames()
	hub.open_coop()
	await _frames()
	_check(hub.coop_screen.get_node_or_null("TipCard") == null, "a dica não repete")
	hub.coop_screen.close()
	await _frames()

	MissionLog.accept(MissionLog.get_mission(&"lost_eggs"))
	for i in 6:
		MissionLog.mark_done(i)
	MissionLog.complete()
	_check(Tutorial.current_step().event == &"shop_closed", "aceitar e concluir a missão: 2 passos")
	Tutorial.notify(&"shop_closed")
	var money: int = gs.money
	Tutorial.notify(&"arena_entered")
	_check(Tutorial.current_step() == null and gs.money == money + 10, "terminar paga R$10")
	Tutorial.restart()
	_check(Tutorial.current_step().event == &"moved", "Refazer tutorial recomeça (saco já pego conta)")
	for event in [&"moved", &"camera_turned", &"jumped", &"coop_closed", &"mission_accepted", &"mission_completed", &"shop_closed", &"arena_entered"]:
		Tutorial.notify(event)
	_check(Tutorial.current_step() == null and gs.money == money + 10, "o prêmio só sai uma vez")

	Tutorial.restart()
	Tutorial.skip()
	_check(Tutorial.current_step() == null, "Pular tutorial desliga")
	await _frames()
	_check(not hub.hud.tutorial_panel.visible, "painel some")

	# Guia.
	hub.open_guide()
	await _frames()
	_check(hub.overlay is GuideScreen, "Guia do Criador abre")
	(hub.overlay as GuideScreen).close()
	await _frames()

	# Balão da primeira habilidade na luta.
	gs.tutorial = {}
	BattleManager.next_player_data = gs.owned_roosters[0]
	BattleManager.next_opponent = load("res://data/opponents/ze_do_brejo.tres")
	hub.queue_free()
	await _frames()
	var arena: Node = load("res://scenes/combat/match_arena.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	await _frames(5)
	var bm: BattleManager = arena.get_node("BattleManager")
	_check(bm.hud.get_node_or_null("TipCard") != null, "primeira luta mostra a dica")
	bm._on_fight_confirmed(true)
	await create_timer(1.5).timeout
	bm.player_rooster.set_mana(100.0)
	await _frames()
	_check(bm.hud.ability_callout != null, "balão: 'Mana suficiente'")
	bm.try_activate_ability(bm.player_rooster, 0)
	await _frames()
	_check(bm.hud.ability_callout == null and Tutorial.has_seen(&"ability_used"), "usar a habilidade tira o balão de vez")

	print("TUTORIAL_OK" if _failures == 0 else "TUTORIAL_FALHOU (%d)" % _failures)
	quit(_failures)
