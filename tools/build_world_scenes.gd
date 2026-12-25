extends SceneTree
## Gera scenes/player/player.tscn, scenes/world/hub.tscn e os .tres de data/world/.
## Rodar: godot --headless --path . --script res://tools/build_world_scenes.gd


func _init() -> void:
	_build_audio_buses()
	_build_items()
	_build_characters()
	_build_world_data()
	# O jogador só é gerado se ainda não existir (ele já foi editado à mão depois).
	if not FileAccess.file_exists("res://scenes/player/player.tscn"):
		_build_player()
	_build_hub()
	print("WORLD_SCENES_OK")
	quit()


func _own(node: Node, root: Node) -> void:
	if node != root:
		node.owner = root
	for child in node.get_children():
		_own(child, root)


func _item(id: String, display: String, desc: String, price: int, kind: ItemData.Kind, shops: Array[StringName]) -> ItemData:
	var item := ItemData.new()
	item.id = StringName(id)
	item.display_name = display
	item.description = desc
	item.price = price
	item.kind = kind
	item.shops = shops
	return item


func _build_items() -> void:
	var agro: Array[StringName] = [&"farm_store"]
	var feed := _item("feed_corn", "Ração de Milho", "Ração simples de milho quebrado. Enche o papo do galo.", 5, ItemData.Kind.FEED, agro)
	feed.satiety_gain = 35.0
	ResourceSaver.save(feed, "res://data/items/feed_corn.tres")
	var feed_plus := _item("feed_plus", "Ração Reforçada", "Milho, farelo e cálcio. Enche quase o papo inteiro.", 12, ItemData.Kind.FEED, agro)
	feed_plus.satiety_gain = 70.0
	ResourceSaver.save(feed_plus, "res://data/items/feed_plus.tres")
	var vitamin := _item("vitamin", "Vitamina do Galo", "Tônico de vitaminas. Tira o cansaço sem precisar voltar ao galinheiro (a arena não zera).", 15, ItemData.Kind.HEAL, agro)
	vitamin.tiredness_relief = 30.0
	ResourceSaver.save(vitamin, "res://data/items/vitamin.tres")

	var pepper_status := StatusEffect.new()
	pepper_status.id = &"pepper"
	pepper_status.display_name = "Pimenta"
	pepper_status.description = "Bate mais forte por um tempo."
	pepper_status.color = Color("e0412b")
	pepper_status.attribute = RoosterStats.AttributeType.STRENGTH
	pepper_status.modifier = StatusEffect.ModifierType.INCREASE
	pepper_status.value = 30.0
	pepper_status.duration = 8.0
	ResourceSaver.save(pepper_status, "res://data/status/pepper.tres")
	var fight_shops: Array[StringName] = [&"farm_store", &"bar"]
	var pepper := _item("pepper", "Pimenta Malagueta", "Uma pimentinha no bico antes do round. O galo bate 30% mais forte por 8 segundos.", 10, ItemData.Kind.FIGHT, fight_shops)
	pepper.effect = load("res://data/status/pepper.tres")
	ResourceSaver.save(pepper, "res://data/items/pepper.tres")

	var store := ShopData.new()
	store.id = &"farm_store"
	store.display_name = "Loja Agro"
	store.greeting = "\"Bom dia, freguês! Ração, vitamina e um tempero pro seu galo.\""
	var stock: Array[ItemData] = []
	for id in ["feed_corn", "feed_plus", "vitamin", "pepper"]:
		stock.append(load("res://data/items/%s.tres" % id))
	store.items = stock
	ResourceSaver.save(store, "res://data/shops/farm_store.tres")

	var coop := CoopRules.new()
	coop.feed_item = load("res://data/items/feed_corn.tres")
	ResourceSaver.save(coop, "res://data/coop/coop_rules.tres")


## Buses de áudio: Master, Music e SFX (as Opções mexem no volume de Music e SFX).
func _build_audio_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")
	ResourceSaver.save(AudioServer.generate_bus_layout(), "res://default_bus_layout.tres")


func _build_characters() -> void:
	var heir := CharacterOption.new()
	heir.id = &"heir"
	heir.display_name = "Herdeiro"
	heir.tagline = "Filho de criador. Herdou um galo e um troco."
	heir.intro_text = "Seu avô criava galos de briga no interior. Quando ele se foi, sobrou para você o quintal, o Carijó e R$50 no bolso.\n\nNa Fazenda tem rinha toda semana. Cuide do galo, ajude a vizinhança quando faltar dinheiro e faça o nome da família de novo."
	heir.character_type = 1
	heir.look = load("res://data/characters/looks/heir_look.tres")
	heir.starting_money = 50
	heir.starting_reputation = 5
	heir.starter_species = load("res://data/species/caipira.tres")
	heir.starter_nickname = "Carijó"
	heir.starting_feed = 3
	heir.order = 0
	ResourceSaver.save(heir, "res://data/characters/heir.tres")
	var nobody := CharacterOption.new()
	nobody.id = &"nobody"
	nobody.display_name = "Zé Ninguém"
	nobody.tagline = "Sem dinheiro, sem nome, sem galo."
	nobody.intro_text = "Você não tem nada além de um quintal vazio e muita lábia.\n\nNo Bairro, os vizinhos deixam os galos soltos no terreiro. Roube um para começar, mas todo mundo vai ficar sabendo: sua reputação cai."
	nobody.character_type = 2
	nobody.look = load("res://data/characters/looks/nobody_look.tres")
	nobody.starting_money = 0
	nobody.starting_reputation = 0
	nobody.starting_feed = 1
	nobody.order = 1
	ResourceSaver.save(nobody, "res://data/characters/nobody.tres")


func _build_world_data() -> void:
	var arena := ArenaData.new()
	arena.id = &"farm_arena"
	arena.display_name = "Arena da Fazenda"
	var opponents: Array[OpponentProfile] = []
	for id in ["ze_do_brejo", "tiao_espora", "coronel_bento"]:
		opponents.append(load("res://data/opponents/%s.tres" % id))
	arena.opponents = opponents
	ResourceSaver.save(arena, "res://data/world/farm_arena.tres")
	arena = load("res://data/world/farm_arena.tres")
	var region := RegionData.new()
	region.id = &"interior"
	region.display_name = "Interior"
	var arenas: Array[ArenaData] = [arena]
	region.arenas = arenas
	ResourceSaver.save(region, "res://data/world/interior.tres")


func _build_player() -> void:
	var player := Player.new()
	player.name = "Player"
	var looks: Array[CharacterLook] = [
		load("res://data/characters/looks/heir_look.tres"),
		load("res://data/characters/looks/heir_look.tres"),
		load("res://data/characters/looks/nobody_look.tres"),
	]
	player.looks = looks
	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	player.add_child(shape)
	var body := VoxelCharacter.new()
	body.name = "Body"
	player.add_child(body)
	var yaw := Node3D.new()
	yaw.name = "CameraYaw"
	yaw.position.y = 1.2
	player.add_child(yaw)
	var pitch := Node3D.new()
	pitch.name = "CameraPitch"
	pitch.rotation.x = deg_to_rad(-28)
	yaw.add_child(pitch)
	var arm := SpringArm3D.new()
	arm.name = "SpringArm3D"
	arm.spring_length = 6.0
	arm.margin = 0.2
	var arm_shape := SphereShape3D.new()
	arm_shape.radius = 0.25
	arm.shape = arm_shape
	pitch.add_child(arm)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 60
	arm.add_child(cam)
	var area := Area3D.new()
	area.name = "InteractArea"
	area.monitorable = false
	var area_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.6
	area_shape.shape = sphere
	area_shape.position.y = 0.8
	area.add_child(area_shape)
	player.add_child(area)
	_own(player, player)
	var packed := PackedScene.new()
	packed.pack(player)
	ResourceSaver.save(packed, "res://scenes/player/player.tscn")


func _build_hub() -> void:
	var hub := Hub.new()
	hub.name = "Hub"
	hub.farm_arena = load("res://data/world/farm_arena.tres")
	hub.default_character = load("res://data/characters/heir.tres")
	hub.neighbor_look = load("res://data/characters/looks/nobody_look.tres")
	hub.coop_rules = load("res://data/coop/coop_rules.tres")
	hub.match_rules = load("res://data/combat/match_rules.tres")
	hub.farm_store = load("res://data/shops/farm_store.tres")
	var env_node := WorldEnvironment.new()
	env_node.name = "WorldEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("4f8fd6")
	sky_mat.sky_horizon_color = Color("bcd9ef")
	sky_mat.ground_horizon_color = Color("bcd9ef")
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_node.environment = env
	hub.add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	hub.add_child(sun)
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	hub.add_child(player)
	var hud := HubHud.new()
	hud.name = "HubHud"
	hub.add_child(hud)
	for child in hub.get_children():
		child.owner = hub
	var packed := PackedScene.new()
	packed.pack(hub)
	ResourceSaver.save(packed, "res://scenes/world/hub.tscn")
