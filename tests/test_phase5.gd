extends SceneTree
## Teste da Fase 5 (Economia):
##   godot --headless --path . --script res://tests/test_phase5.gd
## Confere os prêmios fixos por resultado (sem apostas), reputação, o cartão antes da
## luta, o treino e o HUD de dinheiro.

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


func _open_fight(opponent: String) -> BattleManager:
	BattleManager.next_player_data = RoosterData.create(load("res://data/species/caipira.tres"), "Carijó")
	BattleManager.next_opponent = load("res://data/opponents/%s.tres" % opponent)
	var arena: Node = load("res://scenes/combat/match_arena.tscn").instantiate()
	root.add_child(arena)
	return arena.get_node("BattleManager")


## Fecha a luta como vitória por pontos.
func _win_on_points(bm: BattleManager) -> void:
	await create_timer(1.2).timeout
	bm._running = false
	bm._last_round_reason = BattleManager.RoundEndReason.TIME_LEAD
	bm._wins[bm.player_rooster] = 2
	bm._finish_match(bm.player_rooster)


func _init() -> void:
	await process_frame
	root.get_node("SaveManager").enabled = false  # não mexe no save do jogador
	Tutorial.enabled = false
	var gs: Node = root.get_node("GameState")
	var eco := load("res://data/economy/economy_rules.tres") as EconomyRules
	var M := BattleManager.MatchResult
	_check(root.get_node_or_null("MoneyHud") != null, "HUD de dinheiro é autoload")

	# Os 4 resultados contra um oponente que vale R$20.
	var expected := {M.WIN_KNOCKOUT: [20, 3], M.WIN_POINTS: [15, 2], M.LOSS_PARTIAL: [2, 0], M.LOSS_TOTAL: [0, -1]}
	var names := {M.WIN_KNOCKOUT: "nocaute", M.WIN_POINTS: "pontos", M.LOSS_PARTIAL: "derrota parcial", M.LOSS_TOTAL: "derrota total"}
	for result in expected:
		gs.reset_new_game()
		gs.money = 50
		gs.reputation = 5
		gs.apply_match_result(eco.prize_for(20, result), eco.reputation_for(result))
		_check(gs.money == 50 + expected[result][0], "%s: prêmio R$%d, saldo R$%d" % [names[result], expected[result][0], gs.money])
		_check(gs.reputation == 5 + expected[result][1], "%s: reputação %+d" % [names[result], expected[result][1]])

	# Cartão antes da luta.
	gs.reset_new_game()
	var bm := _open_fight("ze_do_brejo")
	await process_frame
	_check(bm.hud.fight_card != null and bm._previewing, "a luta abre no cartão com o prêmio")
	_check(bm.hud.fight_card.find_child("Fight", true, false) is Button and bm.hud.fight_card.find_child("Training", true, false) is Button, "cartão tem Lutar e Treinar")
	bm._is_test_run = true  # luta avulsa: Voltar não sai da cena
	bm._on_fight_cancelled()
	_check(bm._previewing, "na luta avulsa o cartão continua aberto")
	bm._on_fight_confirmed()
	_check(not bm._previewing and gs.money == 0, "Lutar começa a luta sem cobrar nada")
	await _win_on_points(bm)
	_check(bm.result == M.WIN_POINTS, "resultado: vitória por pontos")
	_check(gs.money == 11 and bm.last_winnings == 11, "recebe 75%% de R$15 = R$11 (saldo R$%d)" % gs.money)
	_check(gs.reputation == 2, "reputação +2")
	_check(bm.hud.result_panel != null, "tela de resultado aparece")
	bm.get_parent().queue_free()
	await process_frame

	# Treino: não paga, não cansa e não conta.
	gs.reset_new_game()
	bm = _open_fight("tiao_espora")
	await process_frame
	bm._is_test_run = true
	bm._on_fight_confirmed(true)
	await _win_on_points(bm)
	_check(gs.money == 0 and gs.reputation == 0 and bm.last_winnings == 0, "treino não paga nem muda a reputação")
	_check(bm.player_data.satiety == 100.0 and bm.player_data.wear == 0.0, "treino não cansa o galo")
	bm.get_parent().queue_free()
	await process_frame

	# Abandonar no meio cansa o galo; treino não devolve curas; luta decidida não se desfaz.
	gs.reset_new_game()
	gs.heal_uses_left = 0
	bm = _open_fight("ze_do_brejo")
	await process_frame
	bm._is_test_run = true
	bm._on_fight_confirmed(true)
	_check(gs.heal_uses_left == 0, "treino não devolve os usos de cura")
	bm.get_parent().queue_free()
	await process_frame
	bm = _open_fight("ze_do_brejo")
	await process_frame
	bm._is_test_run = true
	bm._on_fight_confirmed()
	await create_timer(1.2).timeout
	bm.forfeit()
	_check(bm.player_data.wear > 0.0 and bm.player_data.satiety < 100.0, "abandonar no meio cansa o galo")
	bm.get_parent().queue_free()
	await process_frame
	bm = _open_fight("ze_do_brejo")
	await process_frame
	bm._is_test_run = true
	bm._on_fight_confirmed()
	await create_timer(1.2).timeout
	bm._running = false
	bm._wins[bm.enemy_rooster] = 1
	bm._finish_round(bm.enemy_rooster, BattleManager.RoundEndReason.KNOCKOUT, true)
	bm.forfeit()  # Sair bem na hora do nocaute.
	_check(bm._match_over and gs.reputation == -1, "sair depois do nocaute conta a derrota")

	print("FASE5_OK" if _failures == 0 else "FASE5_FALHOU (%d)" % _failures)
	quit(_failures)
