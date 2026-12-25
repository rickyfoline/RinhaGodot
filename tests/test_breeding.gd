extends SceneTree
## Teste de galos únicos, criação e venda:
##   godot --headless --path . --script res://tests/test_breeding.gd
## Atributos sorteados e 1–2 habilidades, as 2 habilidades na luta (teclas 1 e 2),
## treino sem desgaste, 2 baias, descanso de 10 min, ovo e Mercado Negro.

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
	var caipira := load("res://data/species/caipira.tres") as RoosterSpecies
	var coop_rules := load("res://data/coop/coop_rules.tres") as CoopRules
	var rng := RandomNumberGenerator.new()
	rng.seed = 42

	# --- Galos únicos ---
	var strengths := {}
	var counts := {1: 0, 2: 0}
	var in_range := true
	for i in 60:
		var r := RoosterData.create_random(caipira, "", rng)
		strengths[snappedf(r.stats.strength, 0.01)] = true
		counts[r.abilities.size()] = counts.get(r.abilities.size(), 0) + 1
		var ratio := r.stats.strength / caipira.base_stats.strength
		if ratio < 0.849 or ratio > 1.151 or r.abilities.size() < 1 or r.abilities.size() > 2:
			in_range = false
	_check(strengths.size() > 20, "atributos variam de galo para galo (%d forças diferentes)" % strengths.size())
	_check(in_range, "atributos entre −15% e +15% da espécie, 1 ou 2 habilidades")
	_check(counts[1] > 0 and counts[2] > 0, "sai galo com 1 e com 2 habilidades (%d / %d)" % [counts[1], counts[2]])
	var two := RoosterData.create_random(caipira, "Duplo", rng)
	while two.abilities.size() < 2:
		two = RoosterData.create_random(caipira, "Duplo", rng)
	var copy := RoosterData.from_dict(two.to_dict())
	_check(copy.abilities.size() == 2 and copy.abilities[0] == two.abilities[0] and copy.origin == two.origin, "habilidades e origem vão e voltam do save")
	gs.start_new_game(load("res://data/characters/heir.tres"))
	_check(not gs.owned_roosters[0].abilities.is_empty(), "o Carijó do Herdeiro também nasce com habilidades")

	# --- Luta: 2 habilidades nas teclas 1 e 2 ---
	two.abilities = [load("res://data/abilities/rage.tres"), load("res://data/abilities/spur_slash.tres")] as Array[AbilityData]
	gs.reset_new_game()
	gs.owned_roosters.append(two)
	BattleManager.next_player_data = two
	BattleManager.next_opponent = load("res://data/opponents/ze_do_brejo.tres")
	var arena: Node = load("res://scenes/combat/match_arena.tscn").instantiate()
	root.add_child(arena)
	await _frames(5)
	var bm := arena.get_node("BattleManager") as BattleManager
	bm._is_test_run = true
	_check(bm._previewing and bm.hud.fight_card != null, "sem escolha de habilidade: a luta abre direto no cartão")
	_check(bm.hud.ability_button.text.begins_with("1") and bm.hud.ability_button_2.text.begins_with("2"), "botões '1 • Fúria' e '2 • Esporada'")
	bm._on_fight_confirmed(true)
	await create_timer(1.3).timeout
	_check(bm.player_slots.size() == 2 and bm.hud.ability_button_2.visible, "HUD mostra as 2 habilidades do galo")
	bm.player_rooster.set_mana(100.0)
	var key1 := InputEventKey.new()
	key1.keycode = KEY_1
	key1.pressed = true
	bm._unhandled_input(key1)
	_check(bm.player_rooster.status.has_status(&"rage"), "tecla 1 usa Fúria")
	_check(is_equal_approx(bm.player_rooster.current_mana, 60.0), "Fúria gasta 40 de mana")
	bm.player_rooster.set_mana(100.0)
	var key2 := InputEventKey.new()
	key2.keycode = KEY_2
	key2.pressed = true
	bm._unhandled_input(key2)
	_check(bm.enemy_rooster.status.has_status(&"bleed"), "tecla 2 usa Esporada na mesma luta")
	_check(is_equal_approx(bm.player_rooster.current_mana, 30.0), "Esporada gasta 70 de mana")
	# Treino: não desgasta nem gasta saciedade.
	two.tiredness = 0.0
	two.wear = 0.0
	two.satiety = 100.0
	bm._running = false
	bm.player_rooster.current_fatigue = 30.0
	bm._wins = {bm.player_rooster: 2, bm.enemy_rooster: 0}
	bm._finish_match(bm.player_rooster)
	_check(two.tiredness == 0.0 and two.wear == 0.0 and two.satiety == 100.0, "treino não deixa cansaço, desgaste nem fome")
	arena.queue_free()
	await _frames(3)

	# --- Galinheiro com 2 baias, descanso de 10 min, galo da luta ---
	gs.reset_new_game()
	_check(gs.coop_slots == 2, "galinheiro começa com 2 baias")
	var stolen_a := RoosterData.create_random(caipira, "Pedrês", rng, RoosterData.Origin.STOLEN)
	var stolen_b := RoosterData.create_random(caipira, "Garnizé", rng, RoosterData.Origin.STOLEN)
	_check(gs.add_rooster(stolen_a) and gs.add_rooster(stolen_b) and not gs.has_free_slot(), "2 galos enchem o galinheiro")
	_check(not gs.add_rooster(RoosterData.create_random(caipira)), "terceiro galo não cabe")
	gs.add_item(&"feed_corn", 2)
	var coop := CoopScreen.new()
	coop.rules = coop_rules
	root.add_child(coop)
	await _frames(2)
	_check(coop.slot_buttons.size() == 2 and not coop.slot_buttons[1].is_empty(), "tela mostra as 2 baias")
	coop.slot_buttons[1]["pick"].pressed.emit()
	_check(gs.active_index == 1 and gs.active_rooster() == stolen_b, "'Levar para a luta' escolhe o galo da baia 2")
	stolen_a.tiredness = 50.0
	coop.rest_rooster(stolen_a)
	_check(stolen_a.tiredness < 50.0 and stolen_a.is_resting(gs.now()), "descansar tira cansaço e prende o galo")
	_check(stolen_a.rest_seconds_left(gs.now()) > 590, "preso por 10 minutos")
	await _frames(2)
	_check(coop.slot_buttons[0]["rest"].disabled, "não descansa de novo enquanto descansa")
	var before := stolen_a.tiredness
	coop.rest_rooster(stolen_a)
	_check(stolen_a.tiredness == before, "segundo descanso é recusado")

	# --- Ovo ---
	stolen_a.satiety = 100.0
	stolen_b.satiety = 100.0
	_check(coop.can_lay_egg(), "com 2 galos dá para pôr ovo")
	_check(coop.lay_egg() and not gs.egg.is_empty(), "pôs um ovo")
	_check(stolen_a.satiety == 80.0 and stolen_b.satiety == 80.0, "cada pai gasta 20 de saciedade")
	_check(coop.hatch_egg() == null, "ovo não choca antes dos 10 minutos")
	gs.time_offset += 601.0
	_check(not stolen_a.is_resting(gs.now()), "depois de 10 min o galo sai do descanso")
	_check(coop.hatch_egg() == null and coop.message_text().contains("Sem baia"), "chocou, mas precisa de baia livre")
	coop.close()
	await _frames(2)

	# --- Mercado Negro ---
	var market := MarketScreen.new()
	root.add_child(market)
	await _frames(2)
	var price_a := stolen_a.sell_price()
	_check(price_a >= 5 and price_a <= 10, "galo roubado vale R$5 a R$10 (R$%d)" % price_a)
	gs.money = 0
	market.ask_sell(stolen_a)
	_check(market.is_confirming(), "vender pede confirmação")
	_check(market.confirm_sell() == price_a and gs.money == price_a and gs.owned_roosters.size() == 1, "vendeu e recebeu R$%d" % price_a)
	_check(gs.active_rooster() == stolen_b, "o galo da luta continua o mesmo depois da venda")
	stolen_b.rest_until = gs.now() + 100.0
	market.ask_sell(stolen_b)
	_check(not market.is_confirming() and market.message_text().contains("descansando"), "galo descansando não sai da baia")
	stolen_b.rest_until = 0.0
	market.close()
	await _frames(2)
	coop = CoopScreen.new()
	coop.rules = coop_rules
	root.add_child(coop)
	await _frames(2)
	var chick := coop.hatch_egg()
	_check(chick != null and gs.owned_roosters.size() == 2 and gs.egg.is_empty(), "com baia livre, o pintinho nasce")
	_check(chick.origin == RoosterData.Origin.BRED and not chick.abilities.is_empty(), "filhote é 'criado' e tem habilidades")
	var price_chick := chick.sell_price()
	_check(price_chick >= 25 and price_chick <= 40 and price_chick > price_a, "galo criado vale mais (R$%d)" % price_chick)
	var mid := (stolen_a.stats.strength + stolen_b.stats.strength) * 0.5
	_check(chick.stats.strength > mid * 0.9 and chick.stats.strength < mid * 1.13, "força do filhote perto da média dos pais")
	coop.close()
	await _frames(2)

	# --- No mundo: galo descansando não vai para a arena; Mercado Negro aberto ---
	gs.character_type = 2
	var hub: Hub = load("res://scenes/world/hub.tscn").instantiate()
	hub.use_save = false
	root.add_child(hub)
	current_scene = hub
	await _frames(5)
	gs.active_rooster().rest_until = gs.now() + 300.0
	for item in hub.interactables:
		if item.action == &"arena":
			item.interact(hub.player)
	await _frames(2)
	_check(current_scene == hub and hub.hud.toast_text().contains("descansando"), "galo descansando não entra na arena")
	var market_door: Interactable
	for item in hub.interactables:
		if item.action == &"black_market":
			market_door = item
	_check(market_door != null and market_door.available, "Mercado Negro aberto no Comércio")
	market_door.interact(hub.player)
	await _frames(2)
	_check(hub.market_screen != null and not hub.player.is_physics_processing(), "E abre o Mercado Negro")
	hub.market_screen.close()
	await _frames(2)

	print("CRIACAO_OK" if _failures == 0 else "CRIACAO_FALHOU (%d)" % _failures)
	quit(_failures)
