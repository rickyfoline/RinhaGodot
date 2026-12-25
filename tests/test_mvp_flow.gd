extends SceneTree
## Playtest automático do critério de "pronto" do MVP (Fase 9):
##   godot --headless --path . --script res://tests/test_mvp_flow.gd
## Menu → escolhe o Herdeiro → mundo → arena → 3 lutas valendo prêmio (vence a 1,
## perde a 2, repete e vence, vence a 3) → prêmio → volta ao galinheiro.
## As lutas rodam de verdade (acelerado); o teste só decide quem cai em cada round.

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _init() -> void:
	await process_frame
	root.get_node("SaveManager").enabled = false  # não mexe no save do jogador
	Tutorial.enabled = false  # sem cartões de dica no meio do teste
	var gs: Node = root.get_node("GameState")
	gs.reset_new_game()

	change_scene_to_file("res://ui/main_menu.tscn")
	await _frames(5)
	var menu := current_scene as MainMenu
	_check(menu != null, "abre no menu principal")
	menu.start_new_game()
	await _frames(5)
	var select := current_scene as CharacterSelect
	_check(select != null, "Iniciar → escolha de personagem")
	select.choose(select.options[0])
	await _frames(2)
	select.begin()
	await _frames(10)
	var hub := current_scene as Hub
	_check(hub != null and gs.character_type == 1 and gs.money == 50, "Herdeiro no mundo com R$50")
	hub.use_save = false

	# Entra na arena pela porta.
	for item in hub.interactables:
		if item.action == &"arena":
			item.interact(hub.player)
	await _frames(10)
	Engine.time_scale = 6.0
	# vence, perde, vence (repete a 2), vence (a 3)
	var plan := [true, false, true, true]
	var expected_fight := [0, 1, 1, 2]
	for i in plan.size():
		var bm := current_scene.get_node_or_null("BattleManager") as BattleManager
		_check(bm != null, "luta %d abre a arena" % (i + 1))
		if bm == null:
			break
		bm._is_test_run = true
		_check(bm.fight_index == expected_fight[i], "é a Luta %d/3 (%s)" % [expected_fight[i] + 1, bm.opponent.display_name])
		var money_before: int = gs.money
		bm._on_fight_confirmed()
		_check(gs.money == money_before, "lutar não custa dinheiro")
		var won: bool = plan[i]
		var finished := [false]
		bm.match_finished.connect(func(_w, _r) -> void: finished[0] = true)
		var frames := 0
		while not finished[0] and frames < 60 * 120:
			await process_frame
			frames += 1
			if bm._running:
				var loser: Rooster = bm.enemy_rooster if won else bm.player_rooster
				if loser.is_alive() and loser.current_health > 0.0:
					loser.take_damage(loser.current_health, false)
		_check(finished[0], "luta %d termina (%d frames)" % [i + 1, frames])
		await _frames(3)
		_check(bm._last_player_won == won, "luta %d: %s" % [i + 1, "vitória" if won else "derrota"])
		_check(bm.last_winnings > 0 if won else bm.last_winnings == 0, "prêmio: R$%d" % bm.last_winnings)
		_check(gs.money == money_before + bm.last_winnings, "saldo depois da luta: R$%d" % gs.money)
		_check(bm.hud.result_panel != null and bm.hud.result_panel.visible, "tela de resultado aparece")
		if i < plan.size() - 1:
			bm._on_next_match()
			await _frames(10)
	var last := current_scene.get_node_or_null("BattleManager") as BattleManager
	_check(last != null and last.arena_completed, "arena completa depois da Luta 3")
	_check(gs.active_rooster().stars >= 1, "o galo ganhou a estrela da arena")
	Engine.time_scale = 1.0
	last._on_back_to_coop()
	await _frames(15)
	hub = current_scene as Hub
	_check(hub != null, "volta ao mundo")
	_check(hub != null and hub.coop_screen != null, "galinheiro abre na volta")
	_check(ArenaRun.next_fight(load("res://data/world/farm_arena.tres")) == 0, "progresso da arena zerado")
	print("Saldo final: R$%d, reputação %d" % [gs.money, gs.reputation])

	print("MVP_OK" if _failures == 0 else "MVP_FALHOU (%d)" % _failures)
	quit(1 if _failures > 0 else 0)
