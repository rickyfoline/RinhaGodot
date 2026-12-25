extends SceneTree
## Teste das missões (dinheiro sem lutar):
##   godot --headless --path . --script res://tests/test_missions.gd
## Faz as 6 missões de ponta a ponta no mundo, confere pagamento, intervalo,
## prazo, abandono, o Quadro de Serviços e o save.

var _failures := 0
var gs: Node
var hub: Hub


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


func _frames(n := 3) -> void:
	for i in n:
		await physics_frame


func _close_overlay() -> void:
	if hub.overlay is DialogBox:
		(hub.overlay as DialogBox).buttons.back().pressed.emit()
	elif hub.overlay:
		hub.overlay.close()
	await _frames()


func _go(pos: Vector3) -> void:
	hub.player.global_position = pos + Vector3(0, 0.1, 0)
	await _frames()


func _talk(giver: String) -> void:
	await _go(hub.giver_positions[giver] + Vector3(0.8, -hub.giver_positions[giver].y, 0))
	hub.talk_to(giver)
	await _frames()


## Pega o objeto `index` e solta ao lado de quem pediu.
func _carry(index: int, giver: String) -> void:
	var item: Grabbable = hub.missions.prop(index)
	hub.player.pick_up(item)
	await _frames(1)
	_check(hub.player.carrying == item, "carrega %s" % item.display_name)
	await _go(Vector3(hub.giver_positions[giver].x + 1.2, 0, hub.giver_positions[giver].z))
	hub.player.drop_carried()
	await _frames()


func _init() -> void:
	await process_frame
	root.get_node("SaveManager").enabled = false
	Tutorial.enabled = false
	gs = root.get_node("GameState")
	gs.start_new_game(load("res://data/characters/heir.tres"))
	gs.money = 0
	gs.reputation = 0
	hub = load("res://scenes/world/hub.tscn").instantiate()
	hub.use_save = false
	root.add_child(hub)
	current_scene = hub
	await _frames(20)

	_check(MissionLog.catalog().size() == 6, "6 missões no catálogo")
	for mission in MissionLog.catalog():
		_check(hub.giver_positions.has(mission.giver), "%s: quem pede existe no mundo (%s)" % [mission.title, mission.giver])
		_check(hub.missions.sign_text(mission.giver) == "!", "%s mostra '!'" % mission.giver)

	# --- Ovos (achar e voltar) ---
	var eggs := MissionLog.get_mission(&"lost_eggs")
	await _talk("Dona Cida")
	_check(hub.overlay is DialogBox and not hub.player.is_physics_processing(), "conversa abre a oferta e trava o jogador")
	(hub.overlay as DialogBox).buttons[0].pressed.emit()
	await _frames()
	_check(MissionLog.active() == eggs and hub.missions.prop_count() == 6, "aceita: 6 ovos no mundo")
	_check(not MissionLog.accept(MissionLog.get_mission(&"feed_delivery")), "só uma missão por vez")
	for i in 6:
		await _go(eggs.points[i])
		await _frames(2)
	_check(MissionLog.objective_done() and gs.money == 0, "6/6: falta voltar para receber")
	_check(hub.missions.sign_text("Dona Cida") == "?", "'?' em cima de quem recebe")
	await _talk("Dona Cida")
	_check(gs.money == 12 and gs.reputation == 1 and MissionLog.active() == null, "recebe R$12 e reputação +1")
	await _frames()
	await _close_overlay()
	_check(MissionLog.cooldown_left(eggs) > 290, "missão volta em 5 minutos")
	_check(not MissionLog.accept(eggs), "não aceita antes da hora")
	_check(hub.missions.sign_text("Dona Cida") == "", "sem '!' durante o intervalo")
	gs.time_offset += 301.0
	_check(MissionLog.state_of(eggs) == MissionLog.State.AVAILABLE, "depois de 5 minutos volta")

	# --- Missões de carregar ---
	for entry in [["feed_delivery", 15], ["runaway_chicks", 18], ["hay_bales", 16]]:
		var mission := MissionLog.get_mission(StringName(entry[0]))
		var money: int = gs.money
		var feed: int = gs.item_count(&"feed_corn")
		await _talk(mission.giver)
		(hub.overlay as DialogBox).buttons[0].pressed.emit()
		await _frames()
		_check(MissionLog.active() == mission and hub.missions.prop_count() == mission.points.size(), "%s: aceita" % mission.title)
		for i in mission.points.size():
			await _carry(i, mission.giver)
		_check(MissionLog.active() == null and gs.money == money + entry[1], "%s: paga R$%d" % [mission.title, entry[1]])
		if mission.reward_item != &"":
			_check(gs.item_count(&"feed_corn") == feed + 1, "%s: ganha 1 Ração de Milho" % mission.title)
		await _close_overlay()

	# Pintinho foge do jogador.
	var chick := RunawayAnimal.new()
	chick.threat = hub.player
	hub.add_child(chick)
	await _go(Vector3(0, 0, 10))
	chick.global_position = Vector3(1, 0, 10)
	chick.home = chick.global_position
	await _frames(20)
	_check(chick.global_position.x > 1.3, "pintinho foge (x=%.2f)" % chick.global_position.x)
	chick.queue_free()

	# --- Marmita (prazo) ---
	var lunch := MissionLog.get_mission(&"hot_lunch")
	await _talk("Buteco do Zé")
	(hub.overlay as DialogBox).buttons[0].pressed.emit()
	await _frames()
	_check(MissionLog.is_started() and hub.missions.time_left > 44.0, "marmita: prazo de 45 s começa")
	hub.missions.time_left = 0.05
	await _frames(10)
	_check(not MissionLog.is_started() and MissionLog.active() == lunch, "esfriou: volta a pegar no Buteco")
	_check(hub.overlay is ModalCard, "aviso de prazo acabado")
	await _close_overlay()
	await _talk("Buteco do Zé")
	_check(MissionLog.is_started(), "pega outras marmitas")
	var money_before: int = gs.money
	for giver in lunch.visit_givers:
		await _talk(giver)
	_check(MissionLog.active() == null and gs.money == money_before + 20, "4 entregas pagam R$20")
	await _close_overlay()
	_check(gs.money == 12 + 15 + 18 + 16 + 20, "total das missões sem lutar: R$%d" % gs.money)

	# --- Quadro, abandono e save ---
	gs.time_offset += 301.0
	hub.open_missions()
	await _frames()
	var screen := hub.overlay as MissionScreen
	_check(screen != null, "Quadro de Serviços abre")
	screen.select(eggs)
	screen.action_button.pressed.emit()
	await _frames()
	_check(MissionLog.active() == eggs and hub.overlay == null and hub.missions.prop_count() == 6, "aceitar pelo quadro")
	await _go(eggs.points[2])
	await _frames(2)
	var data: Dictionary = JSON.parse_string(JSON.stringify(gs.to_dict()))
	gs.from_dict(data)
	_check(MissionLog.active() == eggs and MissionLog.picked() == [2] and MissionLog.times_done(eggs) == 1, "missão vai e volta do save")
	hub.open_missions()
	await _frames()
	screen = hub.overlay as MissionScreen
	screen.action_button.pressed.emit()
	await _frames()
	_check(MissionLog.active() == null, "abandonar pelo quadro")
	await _close_overlay()

	print("MISSOES_OK" if _failures == 0 else "MISSOES_FALHOU (%d)" % _failures)
	quit(_failures)
