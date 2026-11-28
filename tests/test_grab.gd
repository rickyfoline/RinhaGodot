extends SceneTree
## Teste de pegar e soltar (Fase 2):
##   godot --headless --path . --script res://tests/test_grab.gd
## Anda até o saco de ração do quintal, pega (E), anda com ele, solta no chão,
## pega de novo e guarda no galinheiro (+3 Ração de Milho, 1 vez por jogo).

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _walk_to(player: Player, target: Vector3) -> void:
	for i in 600:
		var d := Vector2(target.x - player.global_position.x, target.z - player.global_position.z)
		if d.length() < 0.25:
			break
		var dir := Vector3(d.x, 0, d.y).normalized()
		player.velocity.x = dir.x * player.walk_speed
		player.velocity.z = dir.z * player.walk_speed
		player.body.rotation.y = atan2(dir.x, dir.z)
		player.move_and_slide()
		await physics_frame


func _init() -> void:
	await process_frame
	root.get_node("SaveManager").enabled = false  # não mexe no save do jogador
	var gs: Node = root.get_node("GameState")
	gs.start_new_game(load("res://data/characters/heir.tres"))
	var corn_before: int = gs.item_count(&"feed_corn")
	var hub: Hub = load("res://scenes/world/hub.tscn").instantiate()
	hub.use_save = false
	root.add_child(hub)
	await _frames(5)
	var player := hub.player
	var sack := hub.feed_sack
	_check(sack != null and sack.is_inside_tree(), "saco de ração solto no quintal")

	# Chega perto: aparece "E: Pegar Saco de Ração".
	player.set_physics_process(false)
	await _walk_to(player, sack.global_position + Vector3(0, 0, -0.8))
	await _frames(4)
	_check(player._target == sack.pickup, "o saco vira o alvo perto dele")
	_check(hub.hud.prompt_text() == "E: Pegar Saco de Ração", "texto 'E: Pegar Saco de Ração' (%s)" % hub.hud.prompt_text())

	# E: pega.
	player.use_grab()
	await _frames(2)
	_check(player.carrying == sack and sack.get_parent() == player.body, "E pega o saco (vai para o corpo do jogador)")
	_check(sack.position.is_equal_approx(sack.carry_offset), "fica na frente do peito")
	_check(not sack.pickup.monitorable, "carregado, o saco não é alvo de novo")
	_check(hub.hud.prompt_text() == "E: Soltar Saco de Ração", "texto 'E: Soltar Saco de Ração'")
	player.set_physics_process(true)
	_check(player.carry_speed_multiplier < 1.0, "carregando anda mais devagar e não corre")
	player.set_physics_process(false)

	# Anda com ele e solta longe do galinheiro: cai no chão na frente.
	await _walk_to(player, Vector3(2.0, 0, 20.0))
	var at := player.global_position
	player.use_grab()
	await create_timer(0.5).timeout
	_check(player.carrying == null and sack.get_parent() == hub, "E solta o saco no mundo")
	var flat := Vector2(sack.global_position.x - at.x, sack.global_position.z - at.z).length()
	_check(flat > 0.4 and flat < 1.1, "cai na frente do jogador (%.2f m)" % flat)
	_check(absf(sack.global_position.y) < 0.15, "pousa no chão (y = %.2f)" % sack.global_position.y)
	_check(gs.item_count(&"feed_corn") == corn_before, "soltar longe não dá ração")
	_check(sack.pickup.monitorable, "solto, dá para pegar de novo")

	# Pega de novo e leva ao galinheiro.
	await _walk_to(player, sack.global_position + Vector3(0.6, 0, 0))
	await _frames(4)
	player.use_grab()
	await _frames(2)
	_check(player.carrying == sack, "pega de novo")
	await _walk_to(player, Hub.COOP_DROP_POINT + Vector3(1.2, 0, -0.5))
	await _frames(2)
	_check(hub.hud.prompt_text().begins_with("E: Guardar no galinheiro"), "perto do galinheiro: 'E: Guardar no galinheiro'")
	player.use_grab()
	await _frames(3)
	_check(player.carrying == null and hub.feed_sack == null, "guardou: o saco some")
	_check(gs.item_count(&"feed_corn") == corn_before + 3, "+3 Ração de Milho (%d → %d)" % [corn_before, gs.item_count(&"feed_corn")])
	_check(gs.feed_sack_stored and gs.to_dict().get("feed_sack_stored") == true, "fica salvo que já guardou")
	_check(not hub.hud.prompt_text().begins_with("E: Soltar"), "texto volta ao normal")

	# Recarregar o mundo: não aparece outro saco.
	hub.queue_free()
	await _frames(3)
	var hub2: Hub = load("res://scenes/world/hub.tscn").instantiate()
	hub2.use_save = false
	root.add_child(hub2)
	await _frames(3)
	_check(hub2.feed_sack == null, "só 1 saco por jogo")
	hub2.queue_free()
	gs.start_new_game(load("res://data/characters/heir.tres"))
	_check(not gs.feed_sack_stored, "jogo novo traz o saco de volta")
	await _frames(2)

	print("PEGAR_OK" if _failures == 0 else "PEGAR_FALHOU (%d)" % _failures)
	quit(1 if _failures > 0 else 0)
