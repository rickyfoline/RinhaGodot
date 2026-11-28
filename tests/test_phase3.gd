extends SceneTree
## Teste da Fase 3 (Galo):
##   godot --headless --path . --script res://tests/test_phase3.gd
## Confere espécies, status (Fúria muda atributo e expira, Sangramento dá dano),
## RoosterData no save e o galo montado na cena.

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


func _init() -> void:
	await process_frame
	var caipira := load("res://data/species/caipira.tres") as RoosterSpecies
	var fighter := load("res://data/species/fighter.tres") as RoosterSpecies
	var rage := load("res://data/status/rage.tres") as StatusEffect
	var bleed := load("res://data/status/bleed.tres") as StatusEffect
	_check(caipira != null and caipira.tier == 1 and caipira.base_stats.health == 130.0, "Caipira carrega (Tier 1)")
	_check(fighter != null and fighter.tier == 2 and fighter.base_stats.strength > caipira.base_stats.strength, "Combatente carrega (Tier 2, mais forte)")
	for id in ["rage", "bleed", "stun", "depression", "tachycardia", "drunk"]:
		_check(load("res://data/status/%s.tres" % id) is StatusEffect, "status %s existe" % id)

	# Galo na cena, com atributos da espécie.
	var rooster: Rooster = load("res://scenes/roosters/rooster.tscn").instantiate()
	rooster.species = caipira
	root.add_child(rooster)
	await process_frame
	_check(rooster.stats.attack_speed == 1.1, "galo lê atributos do .tres")
	_check(rooster.current_health == 130.0, "galo começa com vida cheia")

	# Fúria: +70% de velocidade de ataque, sem mexer na vida, e expira em 6 s.
	rooster.current_health = 100.0
	rooster.status.apply_status(rage)
	_check(is_equal_approx(rooster.stats.attack_speed, 1.1 * 1.7), "Fúria aumenta a velocidade de ataque")
	_check(rooster.current_health == 100.0, "aplicar status não mexe na vida atual")
	_check(is_equal_approx(caipira.base_stats.attack_speed, 1.1), "atributos base da espécie ficam intactos")
	rooster.status.advance(5.0)
	_check(rooster.status.has_status(&"rage"), "Fúria ainda ativa aos 5 s")
	rooster.status.advance(1.1)
	_check(not rooster.status.has_status(&"rage"), "Fúria expira sozinha aos 6 s")
	_check(is_equal_approx(rooster.stats.attack_speed, 1.1), "atributo volta ao normal")

	# Sangramento: 3,5 por segundo durante 6 s = 21 de dano.
	rooster.current_health = 100.0
	rooster.status.apply_status(bleed)
	for i in 60:
		rooster.status.advance(0.1)
	_check(is_equal_approx(rooster.current_health, 100.0 - 21.0), "Sangramento tira 21 de vida em 6 s (vida %.1f)" % rooster.current_health)
	_check(not rooster.status.has_status(&"bleed"), "Sangramento expira")

	# Status só de dados não aplica.
	rooster.status.apply_status(load("res://data/status/stun.tres"))
	_check(not rooster.status.has_status(&"stun"), "Stun ainda não tem efeito (só dado)")

	# Modificadores.
	var nullify := StatusEffect.new()
	nullify.modifier = StatusEffect.ModifierType.NULLIFY
	_check(nullify.modify(14.0) == 0.0, "NULLIFY zera")
	var maximize := StatusEffect.new()
	maximize.attribute = RoosterStats.AttributeType.ACCURACY
	maximize.modifier = StatusEffect.ModifierType.MAXIMIZE
	_check(maximize.modify(75.0) == 100.0, "MAXIMIZE põe a Precisão em 100")

	# Galo do jogador no save.
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	gs.reset_new_game()
	var mine := RoosterData.create(caipira, "Carijó")
	mine.stars = 2
	mine.satiety = 60.0
	mine.stats.strength = 18.0
	gs.owned_roosters.append(mine)
	_check(mine.starting_mana() == 20.0, "2 estrelas = 20 de mana inicial")
	_check(caipira.base_stats.strength == 14.0, "evoluir o galo não muda a espécie")
	_check(sm.save_game(), "salvar com galo")
	gs.reset_new_game()
	_check(sm.load_game(), "carregar com galo")
	var back: RoosterData = gs.owned_roosters[0] if gs.owned_roosters.size() > 0 else null
	_check(back != null and back.nickname == "Carijó" and back.species.id == &"caipira", "galo voltou com apelido e espécie")
	_check(back != null and back.stars == 2 and back.satiety == 60.0 and back.stats.strength == 18.0, "estrelas, saciedade e força voltaram")
	sm.delete_save()

	# Vitrine abre.
	var showcase: Node = load("res://scenes/roosters/rooster_showcase.tscn").instantiate()
	root.add_child(showcase)
	await process_frame
	_check(showcase.roosters.size() == 2, "vitrine mostra os 2 galos")

	print("FASE3_OK" if _failures == 0 else "FASE3_FALHOU (%d)" % _failures)
	quit(_failures)
