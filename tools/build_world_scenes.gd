extends SceneTree
## Gera scenes/player/player.tscn, scenes/world/hub.tscn e os .tres de data/world/.
## Rodar: godot --headless --path . --script res://tools/build_world_scenes.gd


func _init() -> void:
	_build_items()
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


func _build_items() -> void:
	var feed := ItemData.new()
	feed.id = &"feed_corn"
	feed.display_name = "Ração de Milho"
	feed.description = "Ração simples. Enche o papo do galo (+35 de saciedade)."
	feed.price = 5
	feed.kind = ItemData.Kind.FEED
	var shops: Array[StringName] = [&"farm_store"]
	feed.shops = shops
	feed.satiety_gain = 35.0
	ResourceSaver.save(feed, "res://data/items/feed_corn.tres")
	var coop := CoopRules.new()
	coop.feed_item = load("res://data/items/feed_corn.tres")
	ResourceSaver.save(coop, "res://data/coop/coop_rules.tres")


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
	hub.starter_species = load("res://data/species/caipira.tres")
	hub.neighbor_look = load("res://data/characters/looks/nobody_look.tres")
	hub.coop_rules = load("res://data/coop/coop_rules.tres")
	hub.match_rules = load("res://data/combat/match_rules.tres")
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
