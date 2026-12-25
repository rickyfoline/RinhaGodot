extends SceneTree
## Simulação de lutas da Fase 4 (balanceamento):
##   godot --headless --path . --script res://tests/sim_matches.gd
## Variáveis de ambiente: N (lutas por combinação, padrão 20), OPP (arquivo em
## data/opponents, padrão todos), PLAYER (naive = usa assim que pode | none = nunca usa).
## Imprime a taxa de vitória do jogador por habilidade e oponente.

const OPPONENTS := ["ze_do_brejo", "tiao_espora", "coronel_bento"]
const ABILITY_NAMES := ["Bicada", "Esporada", "Fúria"]


func _init() -> void:
	Engine.time_scale = 6.0
	Engine.physics_ticks_per_second = 60
	var n := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 20
	var opps: Array = [OS.get_environment("OPP")] if OS.get_environment("OPP") != "" else OPPONENTS
	var mode := OS.get_environment("PLAYER") if OS.get_environment("PLAYER") != "" else "naive"
	var errors := 0
	for opp_name in opps:
		var line: PackedStringArray = []
		for choice in 3:
			var wins := 0
			var results := {}
			for i in n:
				var r: Array = await _run(choice, load("res://data/opponents/%s.tres" % opp_name), mode)
				if r[0] < 0:
					errors += 1
					continue
				wins += r[0]
				results[r[1]] = results.get(r[1], 0) + 1
			line.append("%s %d%% %s" % [ABILITY_NAMES[choice], roundi(100.0 * wins / n), _fmt(results)])
		print("SIM %s (%s): %s" % [opp_name, mode, "  |  ".join(line)])
	print("SIM_DONE erros=%d" % errors)
	quit()


func _fmt(results: Dictionary) -> String:
	var names := ["KO", "pts", "parc", "total"]
	var parts: PackedStringArray = []
	for k in results:
		parts.append("%s:%d" % [names[k], results[k]])
	return "(" + ",".join(parts) + ")"


func _run(choice: int, opponent: OpponentProfile, mode: String) -> Array:
	BattleManager.next_opponent = opponent
	var arena: Node = load("res://scenes/combat/match_arena.tscn").instantiate()
	var bm: BattleManager = arena.get_node("BattleManager")
	root.add_child(arena)
	await process_frame
	bm._on_ability_chosen(choice)
	bm._on_fight_confirmed()
	var outcome := [null, -1]
	bm.match_finished.connect(func(w: Rooster, r: int) -> void: outcome[0] = w; outcome[1] = r)
	var frames := 0
	while outcome[0] == null and frames < 60 * 120:
		await process_frame
		frames += 1
		if mode == "naive" and bm._running and bm.can_afford_ability(bm.player_rooster):
			bm.try_activate_ability(bm.player_rooster)
	var won := -1 if outcome[0] == null else (1 if outcome[0] == bm.player_rooster else 0)
	arena.queue_free()
	await process_frame
	return [won, outcome[1]]
