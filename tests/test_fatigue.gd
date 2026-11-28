extends SceneTree
## Teste de Fadiga, regeneração e mana por acerto:
##   godot --headless --path . --script res://tests/test_fatigue.gd

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


func _arena(data: RoosterData, opponent_file := "ze_do_brejo") -> BattleManager:
	BattleManager.next_player_data = data
	BattleManager.next_opponent = load("res://data/opponents/%s.tres" % opponent_file)
	var arena: Node = load("res://scenes/combat/match_arena.tscn").instantiate()
	root.add_child(arena)
	return arena.get_node("BattleManager")


func _init() -> void:
	await process_frame
	root.get_node("SaveManager").enabled = false  # não mexe no save do jogador
	var caipira := load("res://data/species/caipira.tres") as RoosterSpecies
	var rules := load("res://data/combat/match_rules.tres") as MatchRules

	# RoosterData: cansaço + desgaste.
	var data := RoosterData.create(caipira, "Carijó")
	data.tiredness = 20.0
	data.wear = 10.0
	_check(data.fatigue() == 30.0, "fadiga = cansaço + desgaste")
	data.apply_match_fatigue(55.0, 4.0)
	_check(is_equal_approx(data.tiredness, 45.0) and is_equal_approx(data.wear, 14.0), "depois da luta: +25 de cansaço e +4 de desgaste")
	var copy := RoosterData.from_dict(data.to_dict())
	_check(is_equal_approx(copy.tiredness, 45.0) and is_equal_approx(copy.wear, 14.0), "fadiga vai e volta do save")
	var tired := RoosterData.create(caipira, "Velho")
	tired.wear = 100.0
	_check(not tired.can_fight(), "fadiga máxima impede de lutar")

	# Galo esgotado não abre a aposta.
	var bm := _arena(tired)
	await process_frame
	bm._on_ability_chosen(0)
	_check(not bm._betting and bm.hud.bet_panel == null, "galo esgotado não entra na luta")
	bm.get_parent().queue_free()
	await process_frame

	# Fadiga sobe e a vida regenera durante o round.
	var fresh := RoosterData.create(caipira, "Novo")
	fresh.wear = 40.0
	bm = _arena(fresh)
	await process_frame
	_check(is_equal_approx(bm.player_rooster.current_fatigue, 40.0), "luta começa com a fadiga do galo")
	bm._on_ability_chosen(0)
	root.get_node("GameState").money = 100
	bm._on_bet_confirmed(5)  # aposta 0 não desgasta: aqui vale dinheiro
	await create_timer(1.3).timeout
	bm.player_rooster.current_health = 60.0
	var fat_before := bm.player_rooster.current_fatigue
	await create_timer(1.0).timeout
	_check(bm.player_rooster.current_fatigue > fat_before, "fadiga sobe durante o round")
	_check(bm.player_rooster.current_health > 60.0, "vida regenera durante o round (%.1f)" % bm.player_rooster.current_health)
	_check(is_equal_approx(rules.health_regen_for(1.0), 3.0), "regen de 3/s com fadiga 0")
	_check(rules.health_regen_for(0.0) > 0.0 and rules.health_regen_for(0.0) < 0.5, "regen nunca chega a 0 com fadiga máxima")
	_check(rules.health_regen_for(0.5) < rules.health_regen_for(0.9), "mais fadiga, regen menor")

	# Mana por acerto e ao levar golpe.
	bm.player_rooster.set_mana(0.0)
	bm.enemy_rooster.set_mana(0.0)
	var mana_hit_before := bm.player_rooster.current_mana
	bm.player_rooster.global_position = bm.enemy_rooster.global_position + Vector3(0.8, 0, 0)
	var stats := bm.player_rooster.stats
	var old_acc := stats.accuracy
	stats.accuracy = 100.0
	stats.miss_chance = 0.0
	bm._perform_attack(bm.player_rooster, bm.enemy_rooster)
	await create_timer(0.3).timeout
	_check(bm.player_rooster.current_mana >= rules.mana_per_hit - 0.5, "acerto dá mana (%.1f)" % bm.player_rooster.current_mana)
	_check(bm.enemy_rooster.current_mana >= rules.mana_when_hit - 0.5, "levar golpe dá um pouco de mana")
	stats.accuracy = old_acc

	# Esgotar o jogador no meio da luta = derrota parcial, mesmo com mais vida.
	bm.player_rooster.current_health = bm.player_rooster.stats.health
	bm.enemy_rooster.current_health = 10.0
	var done := [null, -1]
	bm.match_finished.connect(func(w: Rooster, r: int) -> void: done[0] = w; done[1] = r)
	bm.player_rooster.set_fatigue(rules.max_fatigue)
	var frames := 0
	while done[0] == null and frames < 600:
		await process_frame
		frames += 1
	_check(done[1] == BattleManager.MatchResult.LOSS_PARTIAL, "jogador esgotado = derrota parcial mesmo com mais vida")
	_check(fresh.wear >= 44.0 - 0.01, "desgaste permanente subiu depois da luta (%.1f)" % fresh.wear)
	bm.get_parent().queue_free()
	await process_frame

	# Oponente esgotado = vitória por pontos.
	bm = _arena(RoosterData.create(caipira, "Carijó"))
	await process_frame
	bm._on_ability_chosen(0)
	root.get_node("GameState").money = 100
	bm._on_bet_confirmed(5)  # aposta 0 não desgasta: aqui vale dinheiro
	await create_timer(1.3).timeout
	done = [null, -1]
	bm.match_finished.connect(func(w: Rooster, r: int) -> void: done[0] = w; done[1] = r)
	bm.enemy_rooster.set_fatigue(rules.max_fatigue)
	frames = 0
	while done[0] == null and frames < 600:
		await process_frame
		frames += 1
	_check(done[1] == BattleManager.MatchResult.WIN_POINTS, "oponente esgotado = vitória por pontos")
	_check(bm.hud.player_fatigue_bar != null, "barra de fadiga na HUD")

	print("FADIGA_OK" if _failures == 0 else "FADIGA_FALHOU (%d)" % _failures)
	quit(_failures)
