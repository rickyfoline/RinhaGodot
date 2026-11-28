extends SceneTree
## Teste da Fase 8 (Galinheiro):
##   godot --headless --path . --script res://tests/test_coop.gd
## Confere o Bolso, a fome na luta, a saciedade que cai com a luta e a tela do
## galinheiro (alimentar e descansar). Critério do MVP: galo com fome luta pior
## e, depois de comer, volta ao normal.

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
	var gs: Node = root.get_node("GameState")
	gs.reset_new_game()
	var rules := load("res://data/combat/match_rules.tres") as MatchRules
	var coop := load("res://data/coop/coop_rules.tres") as CoopRules
	var feed := coop.feed_item
	_check(feed != null and feed.id == &"feed_corn" and feed.satiety_gain == 35.0, "Ração de Milho dá +35")
	_check(feed.shops.has(&"farm_store"), "Ração é vendida na Loja Agro")

	# --- Bolso ---
	_check(gs.add_item(&"feed_corn", 2) and gs.item_count(&"feed_corn") == 2, "Bolso guarda 2 rações")
	_check(gs.remove_item(&"feed_corn") and gs.item_count(&"feed_corn") == 1, "usar 1 deixa 1")
	_check(not gs.remove_item(&"feed_corn", 5), "não tira mais do que tem")
	gs.inventory_capacity = 2
	_check(gs.add_item(&"a") and not gs.add_item(&"b"), "Bolso cheio recusa um tipo novo")
	_check(gs.add_item(&"a", 3), "mesmo tipo sempre cabe")
	gs.reset_new_game()
	_check(gs.inventory.is_empty(), "jogo novo zera o Bolso")
	var saved: Dictionary = gs.to_dict()
	gs.add_item(&"feed_corn", 4)
	saved = gs.to_dict()
	gs.reset_new_game()
	gs.from_dict(saved)
	_check(gs.item_count(&"feed_corn") == 4, "Bolso vai e volta do save")

	# --- Fome ---
	var caipira := load("res://data/species/caipira.tres") as RoosterSpecies
	var r := RoosterData.create(caipira, "Teste")
	_check(is_equal_approx(r.performance(0.3), 1.0), "papo cheio = 100%")
	r.satiety = 0.0
	_check(is_equal_approx(r.performance(0.3), 0.7), "papo vazio = 70%")
	r.satiety = 50.0
	var hungry := r.fight_stats(0.3)
	_check(is_equal_approx(hungry.strength, r.stats.strength * 0.85) and is_equal_approx(hungry.attack_speed, r.stats.attack_speed * 0.85), "meio papo: Força e Vel. de ataque a 85%")
	_check(is_equal_approx(hungry.health, r.stats.health) and is_equal_approx(r.stats.strength, caipira.base_stats.strength), "vida igual e atributos do galo intactos")
	r.satiety = 90.0
	_check(is_equal_approx(r.feed(35.0), 10.0) and r.satiety == 100.0, "comer não passa de 100")

	# --- Descanso ---
	r.satiety = 100.0
	r.tiredness = 60.0
	r.wear = 12.0
	_check(is_equal_approx(r.rest(coop.rest_recovery, coop.rest_satiety_cost), 40.0) and is_equal_approx(r.tiredness, 20.0), "descansar de papo cheio tira 40 de cansaço")
	_check(is_equal_approx(r.satiety, 90.0) and r.wear == 12.0, "descanso gasta 10 de saciedade e não mexe no desgaste")
	r.satiety = 0.0
	r.tiredness = 60.0
	_check(is_equal_approx(r.rest(coop.rest_recovery, coop.rest_satiety_cost), 20.0), "com fome descansa pela metade")

	# --- Luta: fome entra e a saciedade cai no fim ---
	var fighter := RoosterData.create(caipira, "Faminto")
	fighter.satiety = 0.0
	BattleManager.next_player_data = fighter
	BattleManager.next_opponent = load("res://data/opponents/ze_do_brejo.tres")
	var arena_scene: Node = load("res://scenes/combat/match_arena.tscn").instantiate()
	root.add_child(arena_scene)
	await _frames(5)
	var bm := arena_scene.get_node("BattleManager") as BattleManager
	var s := bm.player_rooster.stats
	_check(is_equal_approx(s.strength, caipira.base_stats.strength * 0.7), "na luta, faminto bate a 70%% (%.1f)" % s.strength)
	_check(bm.hud.fight_info_label != null and bm.hud.fight_info_label.text.contains("Com fome"), "HUD avisa a fome na luta")
	fighter.satiety = 60.0
	bm._is_test_run = true  # não grava o save do jogador
	gs.current_bet = 10  # luta valendo dinheiro (aposta 0 não gasta saciedade)
	bm._wins = {bm.player_rooster: 2, bm.enemy_rooster: 0}
	bm._finish_match(bm.player_rooster)
	_check(is_equal_approx(fighter.satiety, 60.0 - rules.satiety_per_match), "luta gasta %d de saciedade" % roundi(rules.satiety_per_match))
	arena_scene.queue_free()
	await _frames(3)
	# Depois de comer, volta ao normal.
	fighter.feed(100.0)
	BattleManager.next_player_data = fighter
	BattleManager.next_opponent = load("res://data/opponents/ze_do_brejo.tres")
	arena_scene = load("res://scenes/combat/match_arena.tscn").instantiate()
	root.add_child(arena_scene)
	await _frames(5)
	bm = arena_scene.get_node("BattleManager") as BattleManager
	_check(is_equal_approx(bm.player_rooster.stats.strength, caipira.base_stats.strength), "depois de comer, luta a 100%")
	arena_scene.queue_free()
	await _frames(3)

	# --- Galo esgotado na arena: tem saída ---
	var tired := RoosterData.create(caipira, "Esgotado")
	tired.tiredness = 60.0
	tired.wear = 40.0
	BattleManager.next_player_data = tired
	BattleManager.next_arena = load("res://data/world/farm_arena.tres")
	arena_scene = load("res://scenes/combat/match_arena.tscn").instantiate()
	root.add_child(arena_scene)
	await _frames(5)
	bm = arena_scene.get_node("BattleManager") as BattleManager
	var panel := bm.hud.get_node_or_null("ExhaustedPanel")
	_check(panel != null, "galo esgotado vê a tela GALO ESGOTADO")
	if panel:
		_check(panel.find_child("Voltar*", true, false) is Button and panel.find_child("Ir*", true, false) is Button, "tela tem Voltar ao galinheiro e Ir ao mundo")
	_check(not bm._choosing and not bm._betting, "não abre escolha de habilidade nem aposta")
	# Resultado com o galo esgotado no fim: some o botão de lutar de novo.
	tired.tiredness = 0.0
	bm._is_test_run = true
	bm._wins = {bm.player_rooster: 0, bm.enemy_rooster: 2}
	bm.player_rooster.current_fatigue = 100.0
	gs.current_bet = 10
	bm._finish_match(bm.enemy_rooster)
	await _frames(2)
	var result_panel := bm.hud.get_node_or_null("ResultPanel")
	_check(result_panel != null and result_panel.find_child("Pr*xima*", true, false) == null, "resultado esgotado não oferece Próxima luta")
	_check(result_panel != null and result_panel.find_child("Voltar*", true, false) != null, "resultado esgotado oferece Voltar ao galinheiro")
	# "Voltar ao galinheiro" leva ao quintal com a tela do galinheiro aberta.
	bm._on_back_to_coop()
	await _frames(20)
	var hub := current_scene as Hub
	_check(hub != null and hub.coop_screen != null, "Voltar ao galinheiro abre a tela do galinheiro no quintal")
	if hub:
		hub.use_save = false
		if hub.coop_screen:
			hub.coop_screen.close()
		hub.queue_free()
	await _frames(3)

	# --- Tela do galinheiro ---
	gs.reset_new_game()
	var pet := RoosterData.create(caipira, "Carijó")
	pet.satiety = 40.0
	pet.tiredness = 50.0
	gs.owned_roosters.append(pet)
	gs.add_item(&"feed_corn", 1)
	var screen := CoopScreen.new()
	screen.rules = coop
	root.add_child(screen)
	await _frames(2)
	_check(screen.slot_buttons[0]["feed"].text.contains("×1") and not screen.slot_buttons[0]["feed"].disabled, "botão mostra 1 ração")
	screen.slot_buttons[0]["feed"].pressed.emit()
	_check(is_equal_approx(pet.satiety, 75.0) and gs.item_count(&"feed_corn") == 0, "alimentar: +35 e gasta a ração")
	_check(screen.slot_buttons[0]["feed"].disabled, "sem ração, botão desliga")
	screen.feed()
	screen.slot_buttons[0]["rest"].pressed.emit()
	_check(pet.tiredness < 50.0 and screen.message_text().contains("descansou"), "descansar tira cansaço")
	var closed := [false]
	screen.closed.connect(func() -> void: closed[0] = true)
	screen.close_button.pressed.emit()
	_check(closed[0], "Fechar avisa o mundo")

	print("GALINHEIRO_OK" if _failures == 0 else "GALINHEIRO_FALHOU (%d)" % _failures)
	quit(_failures)
