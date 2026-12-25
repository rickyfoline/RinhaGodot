extends SceneTree
## Teste da Fase 6 (Loja Agro):
##   godot --headless --path . --script res://tests/test_shop.gd
## Confere os itens, a tela de loja (detalhe, confirmar, saldo insuficiente, Bolso cheio),
## a Loja Agro no mundo, a Pimenta na luta (1x entre rounds) e a Vitamina (até 2 entre lutas).
## Critério do MVP: comprar ração e usá-la no galinheiro.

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
	var store := load("res://data/shops/farm_store.tres") as ShopData
	_check(store.display_name == "Loja Agro" and store.items.size() == 4, "Loja Agro vende 4 itens")
	var kinds := {}
	for item in store.items:
		kinds[item.kind] = true
		_check(ItemCatalog.get_item(item.id) == item, "catálogo acha '%s' pelo id" % item.id)
	_check(kinds.has(ItemData.Kind.FEED) and kinds.has(ItemData.Kind.HEAL) and kinds.has(ItemData.Kind.FIGHT), "tem ração, cura e item de luta")

	# --- Tela da loja ---
	gs.money = 20
	var shop := ShopScreen.new()
	shop.shop = store
	root.add_child(shop)
	await _frames(2)
	_check(shop.selected_item() == store.items[0], "abre com o primeiro item selecionado")
	shop.ask_confirm()
	_check(shop.is_confirming(), "Comprar pede confirmação")
	shop.cancel_confirm()
	_check(gs.money == 20 and gs.item_count(&"feed_corn") == 0, "Não cancela sem gastar")
	shop.ask_confirm()
	_check(shop.confirm_buy() and gs.money == 15 and gs.item_count(&"feed_corn") == 1, "comprou Ração de Milho por R$5")
	shop.select(ItemCatalog.get_item(&"vitamin"))
	shop.ask_confirm()
	_check(shop.confirm_buy() and gs.money == 0 and gs.item_count(&"vitamin") == 1, "comprou Vitamina por R$15")
	shop.select(ItemCatalog.get_item(&"pepper"))
	shop.ask_confirm()
	_check(not shop.is_confirming() and shop.message_text().contains("Saldo insuficiente"), "sem dinheiro: 'Saldo insuficiente'")
	gs.money = 100
	gs.inventory_capacity = 2
	shop.ask_confirm()
	_check(not shop.is_confirming() and shop.message_text().contains("Bolso cheio"), "Bolso cheio avisa")
	gs.inventory_capacity = 6
	shop.ask_confirm()
	_check(shop.confirm_buy() and gs.item_count(&"pepper") == 1 and gs.money == 90, "comprou Pimenta por R$10")
	shop.close()
	await _frames(2)

	# --- Critério: comprar ração e usar no galinheiro ---
	var caipira := load("res://data/species/caipira.tres") as RoosterSpecies
	var rooster := RoosterData.create(caipira, "Carijó")
	rooster.satiety = 30.0
	rooster.tiredness = 50.0
	gs.owned_roosters.append(rooster)
	var coop := CoopScreen.new()
	coop.rules = load("res://data/coop/coop_rules.tres")
	root.add_child(coop)
	await _frames(2)
	coop.feed()
	_check(is_equal_approx(rooster.satiety, 65.0) and gs.item_count(&"feed_corn") == 0, "ração comprada alimenta no galinheiro")
	_check(not coop.slot_buttons[0]["heal"].disabled, "galinheiro oferece a Vitamina")
	coop.use_heal()
	_check(is_equal_approx(rooster.tiredness, 20.0) and gs.item_count(&"vitamin") == 0 and gs.heal_uses_left == 1, "Vitamina tira 30 de cansaço e gasta 1 uso")
	gs.add_item(&"vitamin", 3)
	rooster.tiredness = 80.0
	coop.use_heal()
	coop.use_heal()
	_check(gs.heal_uses_left == 0 and gs.item_count(&"vitamin") == 2 and coop.message_text().contains("Já usou"), "no máximo 2 curas por intervalo")
	coop.close()
	await _frames(2)

	# --- Pimenta na luta: só entre rounds, 1 vez por intervalo ---
	gs.add_item(&"pepper", 1)  # agora 2
	rooster.tiredness = 0.0
	rooster.satiety = 100.0
	BattleManager.next_player_data = rooster
	BattleManager.next_opponent = load("res://data/opponents/ze_do_brejo.tres")
	var arena: Node = load("res://scenes/combat/match_arena.tscn").instantiate()
	root.add_child(arena)
	await _frames(5)
	var bm := arena.get_node("BattleManager") as BattleManager
	bm._is_test_run = true
	_check(not bm.can_use_fight_item(), "antes da luta começar não usa item")
	bm.start_match()
	await _frames(2)
	_check(gs.heal_uses_left == 0, "começar a luta não devolve as curas (só terminar uma luta valendo prêmio)")
	_check(bm.hud.item_hint.visible and bm.hud.item_hint.text.contains("Pimenta"), "HUD mostra 'F: Pimenta'")
	_check(bm.use_fight_item() and gs.item_count(&"pepper") == 1, "usa Pimenta no 'ROUND 1'")
	_check(not bm.use_fight_item(), "não usa 2 vezes no mesmo intervalo")
	var strength_before := bm.player_rooster.stats.strength
	await create_timer(2.3).timeout
	_check(bm.player_rooster.status.has_status(&"pepper"), "Pimenta entra quando o round começa")
	_check(bm.player_rooster.stats.strength > strength_before * 1.25, "Força +30%% (%.1f → %.1f)" % [strength_before, bm.player_rooster.stats.strength])
	_check(not bm.can_use_fight_item(), "durante o round não usa item")

	# --- Vitamina na tela de resultado ---
	gs.add_item(&"vitamin", 1)
	gs.heal_uses_left = 2
	rooster.tiredness = 0.0
	rooster.wear = 0.0
	bm._running = false
	bm._wins = {bm.player_rooster: 2, bm.enemy_rooster: 0}
	bm.player_rooster.current_fatigue = 100.0  # termina esgotado
	bm._finish_match(bm.player_rooster)
	await _frames(2)
	var panel := bm.hud.get_node("ResultPanel")
	_check(panel.find_child("Pr*xima*", true, false) == null, "esgotado: sem Próxima luta")
	_check(panel.find_child("HealButton", true, false) != null, "resultado oferece Usar Vitamina")
	var text := bm.use_heal_item()
	await _frames(2)
	panel = bm.hud.get_node_or_null("ResultPanel")
	_check(text.contains("cansaço") and rooster.can_fight(), "Vitamina tira o cansaço: '%s'" % text)
	_check(panel != null and panel.find_child("Pr*xima*", true, false) != null, "depois da Vitamina, Próxima luta volta")
	arena.queue_free()
	await _frames(3)

	# --- Estrela ao completar a arena ---
	var farm := load("res://data/world/farm_arena.tres") as ArenaData
	ArenaRun.set_fight(farm, 2)
	rooster.tiredness = 0.0
	rooster.stars = 0
	BattleManager.next_player_data = rooster
	BattleManager.next_arena = farm
	BattleManager.next_fight_index = 2
	arena = load("res://scenes/combat/match_arena.tscn").instantiate()
	root.add_child(arena)
	await _frames(5)
	bm = arena.get_node("BattleManager") as BattleManager
	bm._is_test_run = true
	bm._wins = {bm.player_rooster: 2, bm.enemy_rooster: 0}
	bm._finish_match(bm.player_rooster)
	await _frames(2)
	_check(bm.arena_completed and rooster.stars == 1, "completar a arena dá +1 estrela")
	_check(rooster.starting_mana() == 10.0, "1 estrela = +10 de mana no começo da luta")
	arena.queue_free()
	await _frames(3)

	# --- Loja Agro no mundo ---
	gs.reset_new_game()
	var hub: Hub = load("res://scenes/world/hub.tscn").instantiate()
	hub.use_save = false
	root.add_child(hub)
	current_scene = hub
	await _frames(5)
	var store_door: Interactable
	for item in hub.interactables:
		if item.action == &"farm_store":
			store_door = item
	_check(store_door != null and store_door.available, "Loja Agro está aberta no Comércio")
	ArenaRun.set_fight(load("res://data/world/farm_arena.tres"), 1)
	store_door.interact(hub.player)
	await _frames(2)
	_check(hub.shop_screen != null and not hub.player.is_physics_processing(), "E na porta abre a Loja Agro e trava o jogador")
	_check(ArenaRun.next_fight(load("res://data/world/farm_arena.tres")) == 1, "ir à loja não zera a arena")
	hub.shop_screen.close()
	await _frames(2)
	_check(hub.shop_screen == null and hub.player.is_physics_processing(), "sair da loja solta o jogador")
	for item in hub.interactables:
		if item.action == &"newsstand":
			item.interact(hub.player)
	_check(hub.hud.toast_text().contains("em breve"), "Banca segue 'em breve'")

	print("LOJA_OK" if _failures == 0 else "LOJA_FALHOU (%d)" % _failures)
	quit(_failures)
