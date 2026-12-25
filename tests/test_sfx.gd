extends SceneTree
## Teste dos efeitos sonoros temporários (Fase 9):
##   godot --headless --path . --script res://tests/test_sfx.gd

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


func _init() -> void:
	await process_frame
	root.get_node("SaveManager").enabled = false
	Tutorial.enabled = false  # sem cartões de dica no meio do teste
	var sfx: Node = root.get_node("Sfx")
	for id in sfx.SOUNDS:
		var stream: AudioStream = load(sfx.SOUNDS[id])
		_check(stream != null and stream.get_length() > 0.02, "som '%s' carrega (%.2f s)" % [id, stream.get_length() if stream else 0.0])
	_check(AudioServer.get_bus_index(&"SFX") >= 0 and sfx._players[0].bus == &"SFX", "toca no bus SFX (volume de Efeitos)")
	sfx.play(&"crit")
	_check(sfx.last_played == &"crit", "Sfx.play toca o som pedido")
	var button := Button.new()
	root.add_child(button)
	sfx.last_played = &""
	button.pressed.emit()
	_check(sfx.last_played == &"click", "todo botão faz clique")
	button.queue_free()

	# Luta: bicada, crítico e resultado.
	var arena: Node = load("res://scenes/combat/match_arena.tscn").instantiate()
	root.add_child(arena)
	for i in 5:
		await process_frame
	var bm := arena.get_node("BattleManager") as BattleManager
	assert(bm != null)
	bm._is_test_run = true
	bm._on_fight_confirmed()
	await create_timer(1.3).timeout
	bm.enemy_rooster.take_damage(5.0, false)
	_check(sfx.last_played == &"hit", "bicada faz som")
	bm.enemy_rooster.take_damage(5.0, true)
	_check(sfx.last_played == &"crit", "crítico tem som próprio")
	bm.enemy_rooster.show_miss()
	_check(sfx.last_played == &"miss", "errou faz som")
	bm._finish_match(bm.player_rooster)
	_check(sfx.last_played == &"victory", "vitória toca fanfarra")
	arena.queue_free()
	await process_frame

	# Loja: comprar e saldo insuficiente.
	var gs: Node = root.get_node("GameState")
	gs.start_new_game(load("res://data/characters/heir.tres"))
	var shop := ShopScreen.new()
	shop.shop = load("res://data/shops/farm_store.tres")
	root.add_child(shop)
	await process_frame
	shop.select(shop.shop.items[0])
	gs.money = 999
	shop.confirm_buy()
	_check(sfx.last_played == &"buy", "comprar faz som de moeda")
	gs.money = 0
	shop.confirm_buy()
	_check(sfx.last_played == &"error", "saldo insuficiente faz som de erro")
	shop.queue_free()
	await process_frame

	print("SFX_OK" if _failures == 0 else "SFX_FALHOU (%d)" % _failures)
	quit(1 if _failures > 0 else 0)
