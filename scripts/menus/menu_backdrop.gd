class_name MenuBackdrop
extends SubViewportContainer
## Fundo 3D dos menus: um pedaço de quintal voxel com personagens e um galo,
## girando devagar. Ocupa a tela inteira atrás dos botões.

@export var looks: Array[CharacterLook] = []
@export var spin_speed: float = 0.12

var _pivot: Node3D


func _ready() -> void:
	stretch = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	add_child(vp)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("4f8fd6")
	sky_mat.sky_horizon_color = Color("f2d7a8")
	sky_mat.ground_horizon_color = Color("f2d7a8")
	sky_mat.ground_bottom_color = Color("8fbf5a")
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_node.environment = env
	vp.add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	sun.shadow_enabled = true
	vp.add_child(sun)
	_pivot = Node3D.new()
	vp.add_child(_pivot)
	# Chão: blocos de grama e terra.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	var mesh := BoxMesh.new()
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	var cells: Array[Vector2i] = []
	for x in range(-6, 7):
		for z in range(-6, 7):
			if Vector2(x, z).length() < 6.5:
				cells.append(Vector2i(x, z))
	mm.instance_count = cells.size()
	for i in cells.size():
		var c := cells[i]
		var h := 0.6 + rng.randf() * 0.12
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, h, 1)), Vector3(c.x, -h * 0.5, c.y)))
		var dirt := absf(c.x) <= 1 and c.y > -2
		var col := Color("b98a57") if dirt else Color("6fa84a").lerp(Color("88b858"), rng.randf() * 0.6)
		mm.set_instance_color(i, col)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	_pivot.add_child(mmi)
	var xs := [-0.9, 0.9]
	for i in mini(looks.size(), 2):
		var c := VoxelCharacter.new()
		c.position = Vector3(xs[i], 0, 0.8)
		c.rotation.y = 0.35 * (1 if i == 0 else -1)
		_pivot.add_child(c)
		c.look = looks[i]
	var rooster: Node3D = load("res://scenes/roosters/rooster.tscn").instantiate()
	rooster.position = Vector3(0, 0, 1.9)
	_pivot.add_child(rooster)
	rooster.setup(RoosterData.create(load("res://data/species/caipira.tres")))
	var cam := Camera3D.new()
	cam.fov = 45
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0.2, 2.3, 8.8), Vector3(-1.8, 0.8, 0.8))


func _process(delta: float) -> void:
	if _pivot:
		_pivot.rotation.y = sin(Time.get_ticks_msec() / 1000.0 * spin_speed) * 0.35
