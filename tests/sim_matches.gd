extends SceneTree
## Simulador de equilíbrio: roda lutas de verdade (mesma cena, mesmas regras) sem tela.
##   godot --headless --fixed-fps 60 --path . --script res://tests/sim_matches.gd
## Variáveis de ambiente (todas opcionais):
##   N         lutas por combinação (padrão 100)
##   OPP       oponentes (ze_do_brejo,tiao_espora,coronel_bento, ou "espelho" = galo igual, sem habilidade)
##   SPECIES   galo do jogador (caipira,fighter)
##   ABILITY   none,precise_peck,spur_slash,rage
##   PLAYER    naive (usa assim que pode) ou smart (escolhe o momento)
##   SCALE     multiplica os atributos do galo do jogador (0.85 = galo fraco)
##   SEED      semente do sorteio
## Imprime a taxa de vitória do jogador em cada combinação.

const PARALLEL := 32


func _env(key: String, fallback: String) -> String:
	var value := OS.get_environment(key)
	return value if value != "" else fallback


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(int(_env("SEED", "1")))
	Tutorial.enabled = false
	root.get_node("SaveManager").set("enabled", false)
	var n := int(_env("N", "100"))
	var scale := float(_env("SCALE", "1.0"))
	for species in _env("SPECIES", "caipira,fighter").split(","):
		for opp_name in _env("OPP", "ze_do_brejo,tiao_espora,coronel_bento").split(","):
			for policy in _env("PLAYER", "naive,smart").split(","):
				var line := PackedStringArray()
				for ability_name in _env("ABILITY", "none,precise_peck,spur_slash,rage").split(","):
					var wins := await _batch(n, species, opp_name, ability_name, policy, scale)
					line.append("%s %.1f" % [ability_name, 100.0 * wins / n])
				print("SIM %-8s vs %-13s %-6s | %s" % [species, opp_name, policy, "  ".join(line)])
	print("SIM_DONE")
	quit()


func _opponent(opp_name: String, species: String) -> OpponentProfile:
	if opp_name != "espelho":
		return load("res://data/opponents/%s.tres" % opp_name)
	var mirror := OpponentProfile.new()
	mirror.display_name = "Espelho"
	mirror.species = load("res://data/species/%s.tres" % species)
	return mirror


func _batch(n: int, species: String, opp_name: String, ability_name: String, policy: String, scale: float) -> int:
	var opponent := _opponent(opp_name, species)
	var running: Array[Dictionary] = []
	var started := 0
	var wins := 0
	while started < n or not running.is_empty():
		while started < n and running.size() < PARALLEL:
			running.append(_start(species, opponent, ability_name, policy, scale))
			started += 1
		await process_frame
		for i in range(running.size() - 1, -1, -1):
			var fight: Dictionary = running[i]
			var bm: BattleManager = fight["bm"]
			if bm._match_over:
				wins += 1 if bm._last_player_won else 0
				fight["arena"].queue_free()
				running.remove_at(i)
				continue
			if not fight["confirmed"]:
				bm._on_fight_confirmed()
				fight["confirmed"] = true
			elif bm._running and bm.player_ability and bm.can_afford_ability(bm.player_rooster):
				var ai: EnemyAi = fight["ai"]
				if ai == null or ai.update(1.0 / 60.0, bm.player_rooster, bm.enemy_rooster, bm.player_ability,
						true, bm.round_time_left):
					bm.try_activate_ability(bm.player_rooster)
	return wins


func _start(species: String, opponent: OpponentProfile, ability_name: String, policy: String, scale: float) -> Dictionary:
	var data := RoosterData.create(load("res://data/species/%s.tres" % species), "Teste")
	for field in RoosterData.RANDOM_FIELDS:
		data.stats.set(field, data.stats.get(field) * scale)
	data.abilities.clear()
	if ability_name != "none":
		data.abilities.append(load("res://data/abilities/%s.tres" % ability_name))
	BattleManager.next_player_data = data
	BattleManager.next_opponent = opponent
	var arena: Node = load("res://scenes/combat/match_arena.tscn").instantiate()
	var bm: BattleManager = arena.get_node("BattleManager")
	bm.player_abilities.clear()
	root.add_child(arena)
	var ai: EnemyAi = EnemyAi.new(OpponentProfile.AiLevel.MASTER, randi()) if policy == "smart" else null
	return {"arena": arena, "bm": bm, "ai": ai, "confirmed": false}
