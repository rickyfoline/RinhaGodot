extends SceneTree
## Teste da Fase 5 (Economia):
##   godot --headless --path . --script res://tests/test_phase5.gd
## Confere aposta, validação de saldo, os 4 pagamentos, reputação, HUD de
## dinheiro e a janela de aposta dentro da luta.

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


func _init() -> void:
	await process_frame
	root.get_node("SaveManager").enabled = false  # não mexe no save do jogador
	var gs: Node = root.get_node("GameState")
	var eco := load("res://data/economy/economy_rules.tres") as EconomyRules
	var M := BattleManager.MatchResult
	_check(root.get_node_or_null("MoneyHud") != null, "HUD de dinheiro é autoload")

	# Os 4 resultados com R$50 em caixa e aposta de R$20 (montante R$40).
	var expected := {
		M.WIN_KNOCKOUT: [70, 3],   # 50 - 20 + 40
		M.WIN_POINTS: [60, 2],     # 50 - 20 + 30
		M.LOSS_PARTIAL: [34, 0],   # 50 - 20 + 4
		M.LOSS_TOTAL: [30, -1],    # 50 - 20 + 0
	}
	var names := {M.WIN_KNOCKOUT: "nocaute", M.WIN_POINTS: "pontos", M.LOSS_PARTIAL: "derrota parcial", M.LOSS_TOTAL: "derrota total"}
	for result in expected:
		gs.reset_new_game()
		gs.money = 50
		gs.reputation = 5
		_check(gs.place_bet(20) and gs.money == 30 and gs.current_bet == 20, "%s: aposta de R$20 sai do saldo" % names[result])
		gs.settle_bet(eco.winnings(gs.current_bet, result), eco.reputation_for(result))
		_check(gs.money == expected[result][0], "%s: saldo final R$%d (deu R$%d)" % [names[result], expected[result][0], gs.money])
		_check(gs.reputation == 5 + expected[result][1], "%s: reputação %+d" % [names[result], expected[result][1]])
		_check(gs.current_bet == 0, "%s: aposta zerada depois" % names[result])

	gs.reset_new_game()
	gs.money = 10
	_check(not gs.place_bet(15), "não deixa apostar mais que o saldo")
	_check(not gs.place_bet(-5), "não deixa apostar valor negativo")
	_check(gs.place_bet(10) and gs.money == 0, "pode apostar tudo")
	gs.cancel_bet()
	_check(gs.money == 10 and gs.current_bet == 0, "cancelar devolve a aposta")

	# Janela de aposta dentro da luta.
	gs.reset_new_game()
	gs.money = 40
	BattleManager.next_player_data = RoosterData.create(load("res://data/species/caipira.tres"), "Carijó")
	BattleManager.next_opponent = load("res://data/opponents/ze_do_brejo.tres")
	var arena: Node = load("res://scenes/combat/match_arena.tscn").instantiate()
	var bm: BattleManager = arena.get_node("BattleManager")
	root.add_child(arena)
	await process_frame
	bm._on_ability_chosen(0)
	_check(bm.hud.bet_panel != null, "escolher a habilidade abre a janela de aposta")
	_check(gs.money == 40, "luta de verdade não ganha dinheiro de teste")
	bm._on_bet_confirmed(100)
	_check(bm._betting and gs.money == 40, "aposta maior que o saldo é recusada")
	bm._is_test_run = true  # luta avulsa: Cancelar reabre a aposta (na arena, volta ao mundo)
	bm._on_bet_cancelled()
	_check(bm._betting and bm.hud.bet_panel != null and gs.money == 40, "Cancelar não gasta e reabre a aposta")
	bm._on_bet_confirmed(15)
	_check(not bm._betting and gs.money == 25 and gs.current_bet == 15, "Confirmar tira R$15 e começa a luta")
	# Fecha a luta como vitória por pontos.
	await create_timer(1.2).timeout
	bm._running = false
	bm._last_round_reason = BattleManager.RoundEndReason.TIME_LEAD
	bm._wins[bm.player_rooster] = 2
	bm._finish_match(bm.player_rooster)
	_check(bm.result == M.WIN_POINTS, "resultado: vitória por pontos")
	_check(gs.money == 25 + 23 and bm.last_winnings == 23, "recebe 75%% de R$30 = R$23 (saldo R$%d)" % gs.money)
	_check(gs.reputation == 2, "reputação +2")
	_check(bm.hud.result_panel != null, "tela de resultado aparece")
	arena.queue_free()
	await process_frame

	# Cena aberta direto (F6) dá dinheiro de teste.
	gs.reset_new_game()
	arena = load("res://scenes/combat/match_arena.tscn").instantiate()
	bm = arena.get_node("BattleManager")
	root.add_child(arena)
	await process_frame
	bm._on_ability_chosen(0)
	_check(gs.money == bm.test_money, "F6 sem dinheiro: recebe R$%d para testar" % bm.test_money)
	arena.queue_free()

	print("FASE5_OK" if _failures == 0 else "FASE5_FALHOU (%d)" % _failures)
	quit(_failures)
