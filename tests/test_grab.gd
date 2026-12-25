extends SceneTree
## Teste de pegar e carregar (Fase 2):
##   godot --headless --path . --script res://tests/test_grab.gd
## Itens vão direto para o Bolso (saco de ração do quintal: +3 Ração de Milho).
## Galos são carregados no colo: os seus, e o do vizinho (roubar = levar ao galinheiro).

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _walk_to(player: Player, target: Vector3) -> void:
	for i in 900:
		var d := Vector2(target.x - player.global_position.x, target.z - player.global_position.z)
		if d.length() < 0.25:
			break
		var dir := Vector3(d.x, 0, d.y).normalized()
		player.velocity.x = dir.x * player.walk_speed * 2.0
		player.velocity.z = dir.z * player.walk_speed * 2.0
		player.body.rotation.y = atan2(dir.x, dir.z)
		player.move_and_slide()
		await physics_frame


func _make_hub() -> Hub:
	var hub: Hub = load("res://scenes/world/hub.tscn").instantiate()
	hub.use_save = false
	root.add_child(hub)
	await _frames(5)
	hub.player.set_physics_process(false)
	return hub


func _init() -> void:
	await process_frame
	root.get_node("SaveManager").enabled = false  # não mexe no save do jogador
	Tutorial.enabled = false  # sem cartões de dica no meio do teste
	var gs: Node = root.get_node("GameState")

	# --- Herdeiro: saco de ração vai para o Bolso; o Carijó vai no colo ---
	gs.start_new_game(load("res://data/characters/heir.tres"))
	var carijo: RoosterData = gs.owned_roosters[0]  # o Herdeiro começa com o Carijó
	var corn_before: int = gs.item_count(&"feed_corn")
	var hub := await _make_hub()
	var player := hub.player
	_check(hub.feed_sack != null, "saco de ração no quintal")
	await _walk_to(player, hub.feed_sack.global_position + Vector3(0, 0, -0.9))
	await _frames(4)
	_check(hub.hud.prompt_text().begins_with("E: Pegar Saco de Ração"), "texto 'E: Pegar Saco de Ração (+3 ...)'")
	player.use_grab()
	await _frames(2)
	_check(player.carrying == null, "o saco não vai para as mãos")
	_check(gs.item_count(&"feed_corn") == corn_before + 3, "+3 Ração de Milho direto no Bolso (%d → %d)" % [corn_before, gs.item_count(&"feed_corn")])
	_check(hub.feed_sack == null and gs.feed_sack_stored, "o saco some e fica salvo que já foi pego")

	var mine: Grabbable = null
	for item in hub.carriable_roosters:
		if item.get_meta("data") == carijo:
			mine = item
	_check(mine != null, "o Carijó está solto no cercadinho")
	await _walk_to(player, mine.global_position + Vector3(0.7, 0, 0.3))
	await _frames(4)
	_check(hub.hud.prompt_text() == "E: Pegar Carijó", "texto 'E: Pegar Carijó' (%s)" % hub.hud.prompt_text())
	player.use_grab()
	await _frames(2)
	_check(player.carrying == mine and mine.get_parent() == player.body, "E pega o Carijó no colo")
	_check(player.animator.carry_pose, "braços esticados segurando o galo")
	_check(hub.hud.prompt_text() == "E: Soltar Carijó", "texto 'E: Soltar Carijó'")
	await _walk_to(player, Vector3(2.0, 0, 20.0))
	var at := player.global_position
	player.use_grab()
	await create_timer(0.5).timeout
	var flat := Vector2(mine.global_position.x - at.x, mine.global_position.z - at.z).length()
	_check(player.carrying == null and mine.get_parent() == hub, "E solta o Carijó")
	_check(flat > 0.4 and flat < 1.1 and absf(mine.global_position.y) < 0.15, "cai no chão na frente do jogador (%.2f m)" % flat)
	_check(not player.animator.carry_pose, "braços voltam ao normal")
	_check(gs.owned_roosters.size() == 1 and gs.owned_roosters[0] == carijo, "soltar o próprio galo não muda nada")
	hub.queue_free()
	await _frames(3)
	hub = await _make_hub()
	_check(hub.feed_sack == null, "só 1 saco por jogo")
	hub.queue_free()
	await _frames(3)

	# --- Zé Ninguém: roubar = carregar o galo do vizinho até o galinheiro ---
	gs.start_new_game(load("res://data/characters/nobody.tres"))
	hub = await _make_hub()
	player = hub.player
	var juvenal: Grabbable = null
	for item in hub.carriable_roosters:
		if item.has_meta("steal_owner") and item.get_meta("steal_owner") == "Juvenal":
			juvenal = item
	_check(juvenal != null and juvenal.pickup.prompt.begins_with("Roubar o galo de Juvenal"), "galo do Juvenal: 'Roubar o galo de Juvenal'")
	player.global_position = juvenal.global_position + Vector3(0.7, 0.1, 0)
	await _frames(4)
	player.use_grab()
	await _frames(2)
	_check(player.carrying == juvenal, "pega o galo do vizinho no colo")
	_check(gs.owned_roosters.is_empty() and gs.reputation == 0, "ainda não é seu (nem perdeu reputação)")
	_check(hub.hud.toast_text().contains("Leve ele ao galinheiro"), "aviso: leve ao galinheiro")
	# Solta no caminho: fica no chão, ainda não é seu.
	player.use_grab()
	await create_timer(0.4).timeout
	_check(gs.owned_roosters.is_empty() and juvenal.has_meta("steal_owner"), "soltar no caminho não conclui o roubo")
	player.global_position = juvenal.global_position + Vector3(0.6, 0.1, 0)
	await _frames(4)
	player.use_grab()
	await _frames(2)
	_check(player.carrying == juvenal, "pega de novo")
	player.global_position = Hub.COOP_DROP_POINT + Vector3(1.2, 0.1, -0.4)
	await _frames(3)
	_check(hub.hud.prompt_text() == "E: Guardar Índio no galinheiro", "perto do galinheiro: 'E: Guardar Índio no galinheiro'")
	player.use_grab()
	await _frames(3)
	_check(gs.owned_roosters.size() == 1 and gs.owned_roosters[0].nickname == "Índio", "guardou: o Índio é seu")
	_check(gs.reputation == -6 and gs.stolen_from.has("Juvenal"), "reputação −6 e o Juvenal fica sem galo")
	_check(juvenal.get_parent() == hub and juvenal.global_position.distance_to(hub._yard_rooster_spot(0)) < 0.2, "vai para o cercadinho do galinheiro")
	_check(juvenal.pickup.prompt == "Pegar Índio" and not hub.interactables.has(juvenal.pickup), "agora o texto é 'Pegar Índio'")
	_check(not hub.hud.prompt_text().begins_with("E: Guardar"), "texto volta ao normal")

	# Galinheiro cheio: não dá nem para pegar o galo do vizinho.
	gs.add_rooster(RoosterData.create_random(load("res://data/species/caipira.tres"), "Extra"))
	var other: Grabbable = null
	for item in hub.carriable_roosters:
		if item.has_meta("steal_owner"):
			other = item
	player.global_position = other.global_position + Vector3(0.6, 0.1, 0)
	await _frames(4)
	player.pick_up(other)
	await _frames(2)
	_check(player.carrying == null and hub.hud.toast_text().contains("cheio"), "galinheiro cheio: não pega o galo do vizinho")
	hub.queue_free()
	await _frames(3)

	print("PEGAR_OK" if _failures == 0 else "PEGAR_FALHOU (%d)" % _failures)
	quit(1 if _failures > 0 else 0)
