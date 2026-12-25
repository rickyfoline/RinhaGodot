extends SceneTree
## Teste da Fase 4 (Combate):
##   godot --headless --path . --script res://tests/test_phase4.gd
## Confere resultado e pagamento, IA do oponente, estrelas, habilidades virando
## status e uma luta inteira simulada até a tela de resultado.

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


func _init() -> void:
	await process_frame
	root.get_node("SaveManager").enabled = false  # não mexe no save do jogador
	Tutorial.enabled = false  # sem cartões de dica no meio do teste
	var BM := BattleManager
	_check(BM.match_result_for(true, true) == BM.MatchResult.WIN_KNOCKOUT, "vitória por nocaute")
	_check(BM.match_result_for(true, false) == BM.MatchResult.WIN_POINTS, "vitória por pontos")
	_check(BM.match_result_for(false, false) == BM.MatchResult.LOSS_PARTIAL, "derrota parcial")
	_check(BM.match_result_for(false, true) == BM.MatchResult.LOSS_TOTAL, "derrota total")
	var eco := load("res://data/economy/economy_rules.tres") as EconomyRules
	_check(eco.payout_for(BM.MatchResult.WIN_POINTS) == 0.75 and eco.payout_for(BM.MatchResult.LOSS_PARTIAL) == 0.1, "pagamentos do GDD (75% e 10%)")

	for file in ["ze_do_brejo", "tiao_espora", "coronel_bento"]:
		var opp := load("res://data/opponents/%s.tres" % file) as OpponentProfile
		_check(opp != null and opp.species != null and opp.ability != null, "oponente %s completo" % file)

	# Arena com o Tião (Esperto, Esporada) e um galo do jogador com 3 estrelas.
	var mine := RoosterData.create(load("res://data/species/caipira.tres"), "Carijó")
	mine.stars = 3
	BM.next_player_data = mine
	BM.next_opponent = load("res://data/opponents/tiao_espora.tres")
	var arena: Node = load("res://scenes/combat/match_arena.tscn").instantiate()
	var bm: BattleManager = arena.get_node("BattleManager")
	root.add_child(arena)
	await process_frame
	_check(bm.player_rooster.display_name() == "Carijó", "galo do jogador vem do RoosterData")
	_check(bm.enemy_rooster.display_name() == "Tião Espora", "oponente vem do OpponentProfile")
	_check(bm.enemy_ability.kind == AbilityData.Kind.BLEED, "habilidade do oponente é a do perfil")
	bm._on_ability_chosen(2)  # Fúria
	bm._on_fight_confirmed()
	await create_timer(1.2).timeout
	_check(is_equal_approx(bm.player_rooster.current_mana, 30.0) or bm.player_rooster.current_mana > 30.0,
		"3 estrelas = luta começa com 30 de mana (mana %.0f)" % bm.player_rooster.current_mana)

	# Habilidades viram status.
	bm.player_rooster.set_mana(100.0)
	var speed_before := bm.player_rooster.stats.attack_speed
	_check(bm.try_activate_ability(bm.player_rooster), "Fúria ativa com mana")
	_check(bm.player_rooster.status.has_status(&"rage"), "Fúria virou status no galo")
	_check(is_equal_approx(bm.player_rooster.stats.attack_speed, speed_before * 1.7), "Fúria: +70% de velocidade")
	_check(is_equal_approx(bm.player_rooster.current_mana, 60.0), "Fúria gasta só 40 de mana")
	bm.enemy_rooster.set_mana(100.0)
	bm.try_activate_ability(bm.enemy_rooster)
	_check(bm.player_rooster.status.has_status(&"bleed"), "Esporada do oponente faz o jogador sangrar")

	# IA: Esperto guarda a mana quando está ganhando com folga.
	var ai := EnemyAi.new(OpponentProfile.AiLevel.SMART, 1)
	var rage: AbilityData = load("res://data/abilities/rage.tres")
	bm.player_rooster.status.clear_all()
	bm.enemy_rooster.status.clear_all()
	bm.enemy_rooster.current_health = bm.enemy_rooster.stats.health
	bm.player_rooster.current_health = bm.player_rooster.stats.health * 0.6
	_check(not ai.wants_to_use(bm.enemy_rooster, bm.player_rooster, rage, 20.0), "Esperto guarda a Fúria quando está ganhando")
	bm.player_rooster.current_health = bm.player_rooster.stats.health * 0.3
	_check(ai.wants_to_use(bm.enemy_rooster, bm.player_rooster, rage, 20.0), "Esperto usa a Fúria para terminar")
	var peck: AbilityData = load("res://data/abilities/precise_peck.tres")
	bm.player_rooster.current_health = bm.player_rooster.stats.health
	bm.enemy_rooster.current_health = bm.enemy_rooster.stats.health
	_check(not ai.wants_to_use(bm.enemy_rooster, bm.player_rooster, peck, 20.0), "Esperto guarda a Bicada se ela não derruba")
	bm.player_rooster.current_health = 15.0
	_check(ai.wants_to_use(bm.enemy_rooster, bm.player_rooster, peck, 20.0), "Esperto usa a Bicada quando ela derruba")
	var hasty := EnemyAi.new(OpponentProfile.AiLevel.HASTY, 1)
	bm.player_rooster.current_health = bm.player_rooster.stats.health * 0.6
	_check(hasty.wants_to_use(bm.enemy_rooster, bm.player_rooster, rage, 20.0), "Afobado usa sempre")
	arena.queue_free()
	await process_frame

	# Luta inteira acelerada até a tela de resultado.
	Engine.time_scale = 8.0
	BM.next_opponent = load("res://data/opponents/ze_do_brejo.tres")
	arena = load("res://scenes/combat/match_arena.tscn").instantiate()
	bm = arena.get_node("BattleManager")
	root.add_child(arena)
	await process_frame
	bm._on_ability_chosen(1)
	bm._on_fight_confirmed()
	var done := [false]
	bm.match_finished.connect(func(_w: Rooster, _r: int) -> void: done[0] = true)
	var frames := 0
	while not done[0] and frames < 60 * 90:
		await process_frame
		frames += 1
		if bm._running and bm.can_afford_ability(bm.player_rooster):
			bm.try_activate_ability(bm.player_rooster)
	Engine.time_scale = 1.0
	_check(done[0], "luta completa termina")
	_check(bm.hud.result_panel != null and bm.hud.result_panel.find_child("Pr*xima*", true, false) != null,
		"tela de resultado com o botão Próxima luta")
	_check(bm.hud.result_panel != null and bm.hud.result_panel.find_child("Voltar*", true, false) != null,
		"tela de resultado com o botão Voltar ao galinheiro")

	print("FASE4_OK" if _failures == 0 else "FASE4_FALHOU (%d)" % _failures)
	quit(_failures)
