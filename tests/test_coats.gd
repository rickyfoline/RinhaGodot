extends SceneTree
## Teste das pelagens e cores de tier:
##   godot --headless --path . --script res://tests/test_coats.gd
## Confere as regras de cor, o sorteio, a herança no ovo, o save e a pintura do modelo.

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


func _slot_color(material: StandardMaterial3D, slot: int) -> Color:
	var image := material.albedo_texture.get_image()
	return image.get_pixel(slot * RoosterPainter.SLOT_SIZE + 8, 8)


func _same(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01


func _init() -> void:
	await process_frame
	var rules := CoatRules.load_default()
	_check(rules != null and rules.coats.size() >= 5, "coat_rules.tres carrega com as pelagens")
	_check(rules.tier_accents.size() == 5 and rules.tier_glow.size() == 5, "5 cores de tier e 5 brilhos")
	for coat in rules.coats:
		_check(rules.find_coat(coat.id) == coat, "pelagem %s encontrada pelo id" % coat.id)

	# Sorteio: com muitos sorteios, várias pelagens diferentes aparecem.
	var caipira := load("res://data/species/caipira.tres") as RoosterSpecies
	var fighter := load("res://data/species/fighter.tres") as RoosterSpecies
	var seen := {}
	for i in 200:
		seen[rules.random_coat_id()] = true
	_check(seen.size() >= 4, "200 sorteios dão pelo menos 4 pelagens (%d)" % seen.size())

	# RoosterData: sorteio ao nascer, save e herança no ovo.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var born := {}
	for i in 100:
		born[RoosterData.create_random(caipira, "", rng).coat_id] = true
	_check(born.size() >= 4 and not born.has(&""), "create_random sorteia pelagens (%d diferentes)" % born.size())
	var mom := RoosterData.create_random(caipira, "", rng)
	mom.coat_id = &"preto"
	_check(RoosterData.from_dict(mom.to_dict()).coat_id == &"preto", "pelagem volta do save")
	var old_save := mom.to_dict()
	old_save.erase("coat_id")
	_check(RoosterData.from_dict(old_save).coat_id != &"", "save antigo ganha uma pelagem")
	var dad := RoosterData.create_random(fighter, "", rng)
	dad.coat_id = &"branco"
	var from_parents := 0
	for i in 100:
		var chick := RoosterData.breed(mom, dad, rng)
		if chick.coat_id == &"preto" or chick.coat_id == &"branco":
			from_parents += 1
	_check(from_parents >= 80, "filhote herda a pelagem de um dos pais (%d/100)" % from_parents)

	# Pintura: corpo com a cor da pelagem e crista com a cor do tier.
	var carijo := rules.find_coat(&"carijo")
	for species in [caipira, fighter]:
		var rooster: Node3D = species.model.instantiate()
		root.add_child(rooster)
		RoosterPainter.paint(rooster, species, carijo, rules)
		var mesh := rooster.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var mat := mesh.material_override as StandardMaterial3D
		_check(mat != null, "%s: material pintado" % species.id)
		if mat:
			_check(_same(_slot_color(mat, species.coat_primary_slots[0]), carijo.primary), "%s: corpo carijó" % species.id)
			_check(_same(_slot_color(mat, species.accent_slots[0]), rules.accent_for_tier(species.tier)), "%s: crista com a cor do Tier %d" % [species.id, species.tier])
		rooster.queue_free()

	# Galo da cena (rooster.tscn): sem pelagem no RoosterData usa as cores da espécie + cor do tier.
	var scene_rooster: Rooster = load("res://scenes/roosters/rooster.tscn").instantiate()
	root.add_child(scene_rooster)
	scene_rooster.setup(RoosterData.create(fighter))
	var smesh := scene_rooster.model_root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var smat := smesh.material_override as StandardMaterial3D
	_check(smat != null and _same(_slot_color(smat, fighter.accent_slots[0]), rules.accent_for_tier(2)), "galo da arena pintado com a cor do Tier 2")
	scene_rooster.queue_free()

	# Brilho só no tier que tem glow (Lendário).
	var legend := fighter.duplicate() as RoosterSpecies
	legend.tier = 5
	var model := fighter.model.instantiate()
	root.add_child(model)
	RoosterPainter.paint(model, legend, carijo, rules)
	var lmat := (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).material_override as StandardMaterial3D
	_check(lmat.emission_enabled, "Tier 5 brilha")
	model.queue_free()

	await process_frame
	print("COATS_OK" if _failures == 0 else "COATS_FALHOU (%d)" % _failures)
	quit(_failures)
