@tool
class_name VoxelArena
extends Node3D
## Cenário voxel da rinha, gerado por código (nada de modelo externo).
## Arena de terra batida cercada por uma parede baixa de tábuas, no meio de um sítio:
## gramado com morrinhos ao fundo, árvores (algumas são ipês amarelos e roxos),
## casinha branca com barra azul e telhado de barro, cerca, fardos de feno, pedras,
## flores e nuvens.
##
## Tudo vira cubos dentro de um MultiMesh (rápido de desenhar, mesmo com milhares de cubos).
## Funciona também no editor: mude os campos no Inspector e clique em "Gerar de novo".
## O chão da arena fica em Y = 0 (é onde os galos pisam).

@export_tool_button("Gerar de novo", "Reload") var rebuild_action: Callable = rebuild

## Muda a semente para sortear outro cenário (árvores, morros, flores).
@export var world_seed: int = 7
## Raio da arena de terra (até a parede), em metros.
@export var arena_radius: float = 5.0
## Tamanho do cubo do chão, em metros.
@export var ground_voxel: float = 0.5
## Tamanho do cubo dos detalhes (parede, troncos, casa), em metros.
@export var detail_voxel: float = 0.25
## Altura da parede da arena, em cubos de detalhe.
@export var wall_rows: int = 3
## Metade do tamanho do mundo (o chão vai de -isto a +isto), em metros.
@export var world_half_size: float = 20.0
## Altura máxima dos morros, em cubos de chão.
@export var max_hill_blocks: int = 5
## Quantas árvores tentar colocar.
@export var tree_count: int = 16

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _patch_noise := FastNoiseLite.new()
var _heights := {}  # Vector2i (coluna do chão) -> número de cubos empilhados
var _flat_zones: Array[Rect2] = []
var _solid_xforms: Array[Transform3D] = []
var _solid_colors := PackedColorArray()
var _cloud_xforms: Array[Transform3D] = []
var _cloud_colors := PackedColorArray()


func _ready() -> void:
	rebuild()


## Raio onde os galos podem andar (um pouco para dentro da parede).
func fight_radius() -> float:
	return arena_radius - 0.2


## Apaga o cenário gerado e gera de novo.
func rebuild() -> void:
	for child in get_children():
		if String(child.name).begins_with("Voxel"):
			remove_child(child)
			child.queue_free()
	_solid_xforms.clear()
	_solid_colors = PackedColorArray()
	_cloud_xforms.clear()
	_cloud_colors = PackedColorArray()
	_heights.clear()

	_rng.seed = world_seed
	_noise.seed = world_seed
	_noise.frequency = 0.06
	_patch_noise.seed = world_seed + 101
	_patch_noise.frequency = 0.15

	# Lugar da casa: o chão ali fica plano.
	var house_origin := Vector2(-11.0, -13.0)
	_flat_zones = [Rect2(house_origin - Vector2(1.0, 1.0), Vector2(7.0, 6.0))]

	_build_ground()
	_build_wall()
	_build_house(Vector3(house_origin.x, 0.0, house_origin.y))
	_build_fence(-10.0, -4.0, 9.0, 1.6)
	_build_trees()
	_build_hay()
	_build_rocks()
	_build_clouds()

	_spawn_multimesh("VoxelSolid", _solid_xforms, _solid_colors, true)
	_spawn_multimesh("VoxelClouds", _cloud_xforms, _cloud_colors, false)


# --- Chão ---------------------------------------------------------------------

func _build_ground() -> void:
	var vs := ground_voxel
	var n := int(world_half_size / vs)
	for ix in range(-n, n):
		for iz in range(-n, n):
			_heights[Vector2i(ix, iz)] = _column_height((ix + 0.5) * vs, (iz + 0.5) * vs)

	for ix in range(-n, n):
		for iz in range(-n, n):
			var x := (ix + 0.5) * vs
			var z := (iz + 0.5) * vs
			var h: int = _heights[Vector2i(ix, iz)]
			# Só desenha os cubos que aparecem (os de cima e os das laterais dos morros).
			var lowest := h
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				lowest = mini(lowest, _heights.get(Vector2i(ix, iz) + d, h))
			for k in range(maxi(lowest - 1, 0), h):
				var center := Vector3(x, (k - 0.5) * vs, z)
				var color: Color
				if k == h - 1:
					color = _ground_top_color(x, z, h)
				else:
					color = _jitter(Color(0.5, 0.34, 0.2), 0.03)
				_add(center, Vector3.ONE * vs, color)
			_maybe_add_plant(x, z, (h - 1) * vs)


func _column_height(x: float, z: float) -> int:
	var r := Vector2(x, z).length()
	if r < arena_radius + 2.0:
		return 1
	for zone in _flat_zones:
		if zone.has_point(Vector2(x, z)):
			return 1
	# Morros crescem devagar para longe da arena; na frente (perto da câmera) ficam baixinhos.
	var t := clampf((r - (arena_radius + 2.0)) / 7.0, 0.0, 1.0)
	if z > 0.0:
		t *= clampf(1.0 - z / 5.0, 0.12, 1.0)
	var n := _noise.get_noise_2d(x, z) * 0.5 + 0.5
	return 1 + int(round(n * n * t * max_hill_blocks * 1.6))


func _ground_top_color(x: float, z: float, h: int) -> Color:
	var r := Vector2(x, z).length()
	if r < arena_radius:
		# Terra batida da arena, com manchas mais escuras.
		var base := Color(0.66, 0.48, 0.3)
		if _patch_noise.get_noise_2d(x * 2.0, z * 2.0) > 0.35:
			base = Color(0.56, 0.39, 0.23)
		return _jitter(base, 0.03)
	if r < arena_radius + 1.2 and _rng.randf() < 0.55:
		return _jitter(Color(0.6, 0.44, 0.27), 0.03)  # terra pisada em volta da parede
	var patch := _patch_noise.get_noise_2d(x, z) * 0.5 + 0.5
	var grass := Color(0.36, 0.6, 0.2).lerp(Color(0.52, 0.7, 0.26), patch)
	if h >= 4:
		grass = grass.lightened(0.08)
	return _jitter(grass, 0.025)


func _top_at(x: float, z: float) -> float:
	var key := Vector2i(floori(x / ground_voxel), floori(z / ground_voxel))
	var h: int = _heights.get(key, 1)
	return (h - 1) * ground_voxel


func _maybe_add_plant(x: float, z: float, top: float) -> void:
	if Vector2(x, z).length() < arena_radius + 1.2:
		return
	var roll := _rng.randf()
	var p := Vector3(x + _rng.randf_range(-0.15, 0.15), top, z + _rng.randf_range(-0.15, 0.15))
	if roll < 0.07:
		# Tufo de capim.
		_add(p + Vector3(0, 0.1, 0), Vector3(0.1, 0.2, 0.1), _jitter(Color(0.28, 0.5, 0.16), 0.03))
		_add(p + Vector3(0.08, 0.07, 0.04), Vector3(0.08, 0.14, 0.08), _jitter(Color(0.32, 0.55, 0.18), 0.03))
	elif roll < 0.095:
		# Florzinha.
		var colors := [Color(0.95, 0.25, 0.25), Color(1.0, 0.85, 0.2), Color(0.97, 0.97, 0.95), Color(0.7, 0.4, 0.9)]
		_add(p + Vector3(0, 0.08, 0), Vector3(0.05, 0.16, 0.05), Color(0.25, 0.5, 0.15))
		_add(p + Vector3(0, 0.19, 0), Vector3.ONE * 0.12, colors[_rng.randi() % colors.size()])


# --- Parede da arena ----------------------------------------------------------

func _build_wall() -> void:
	var sv := detail_voxel
	var outer := arena_radius + sv * 2.0
	var n := int(ceil(outer / sv)) + 1
	var post_count := 20
	for ix in range(-n, n):
		for iz in range(-n, n):
			var x := (ix + 0.5) * sv
			var z := (iz + 0.5) * sv
			var r := Vector2(x, z).length()
			if r < arena_radius or r >= outer:
				continue
			var angle := atan2(z, x)
			var step := TAU / post_count
			var to_post := absf(wrapf(angle, -step * 0.5, step * 0.5)) * r
			var is_post := to_post < sv * 0.9
			var rows := wall_rows + (1 if is_post else 0)
			for row in rows:
				var color: Color
				if is_post:
					color = Color(0.36, 0.23, 0.13)
				elif row == wall_rows - 1:
					color = Color(0.42, 0.27, 0.15)  # tábua de cima, mais escura
				elif row % 2 == 0:
					color = Color(0.6, 0.41, 0.23)
				else:
					color = Color(0.52, 0.34, 0.19)
				_add(Vector3(x, (row + 0.5) * sv, z), Vector3.ONE * sv, _jitter(color, 0.025))


# --- Casa ---------------------------------------------------------------------

## Casinha de sítio: parede branca, barra azul embaixo, porta, janelas e telhado de barro.
func _build_house(origin: Vector3) -> void:
	var sv := detail_voxel
	var w := 20  # largura (X), em cubos
	var d := 14  # profundidade (Z)
	var h := 11  # altura da parede
	var white := Color(0.94, 0.92, 0.86)
	var blue := Color(0.22, 0.42, 0.72)
	var door := Color(0.45, 0.28, 0.16)
	var glass := Color(0.18, 0.26, 0.42)
	var shutter := Color(0.2, 0.5, 0.35)
	for ix in w:
		for iz in d:
			for iy in h:
				var on_x := ix == 0 or ix == w - 1
				var on_z := iz == 0 or iz == d - 1
				if not (on_x or on_z):
					continue
				var color := white
				if iy < 2:
					color = blue
				var front := iz == d - 1
				if front and ix >= 9 and ix <= 10 and iy < 8:
					color = door
				if front and iy >= 4 and iy <= 7:
					if (ix >= 3 and ix <= 5) or (ix >= 14 and ix <= 16):
						color = glass
					elif ix == 2 or ix == 6 or ix == 13 or ix == 17:
						color = shutter
				if on_x and not on_z and iy >= 4 and iy <= 7 and iz >= 5 and iz <= 8:
					color = glass
				_add(origin + Vector3((ix + 0.5) * sv, (iy + 0.5) * sv, (iz + 0.5) * sv), Vector3.ONE * sv, _jitter(color, 0.015))
	# Telhado de duas águas (cumeeira ao longo de X), passando um pouco das paredes.
	var half := int(d / 2.0)
	for j in half + 1:
		for ix in range(-1, w + 1):
			for iz in [j - 1, d - j]:
				var tile := Color(0.78, 0.38, 0.2) if (ix + j) % 2 == 0 else Color(0.7, 0.32, 0.17)
				_add(origin + Vector3((ix + 0.5) * sv, (h + j + 0.5) * sv, (iz + 0.5) * sv), Vector3.ONE * sv, _jitter(tile, 0.02))
		# Oitão (triângulo de parede embaixo do telhado), nos dois lados.
		if j < half:
			for ix in [0, w - 1]:
				for iz in range(j, d - j):
					_add(origin + Vector3((ix + 0.5) * sv, (h + j + 0.5) * sv, (iz + 0.5) * sv), Vector3.ONE * sv, _jitter(white, 0.015))
	# Chaminé.
	for iy in range(h + 3, h + half + 3):
		for c in [Vector2i(15, 4), Vector2i(16, 4), Vector2i(15, 5), Vector2i(16, 5)]:
			_add(origin + Vector3((c.x + 0.5) * sv, (iy + 0.5) * sv, (c.y + 0.5) * sv), Vector3.ONE * sv, _jitter(Color(0.6, 0.55, 0.5), 0.03))


# --- Cerca, árvores, feno, pedras, nuvens -------------------------------------

func _build_fence(z: float, x_from: float, x_to: float, post_spacing: float) -> void:
	var sv := detail_voxel
	var wood := Color(0.5, 0.35, 0.22)
	var x := x_from
	while x <= x_to:
		var top := _top_at(x, z)
		var is_post := fmod(x - x_from + 0.001, post_spacing) < sv
		if is_post:
			for row in 4:
				_add(Vector3(x, top + (row + 0.5) * sv, z), Vector3.ONE * sv, _jitter(wood.darkened(0.15), 0.02))
		else:
			for row in [1, 3]:
				_add(Vector3(x, top + (row + 0.5) * sv, z), Vector3(sv, sv * 0.6, sv * 0.6), _jitter(wood, 0.03))
		x += sv


func _build_trees() -> void:
	var placed: Array[Vector2] = []
	var attempts := 0
	while placed.size() < tree_count and attempts < tree_count * 30:
		attempts += 1
		var angle := _rng.randf() * TAU
		var r := _rng.randf_range(arena_radius + 4.0, world_half_size - 1.5)
		var p := Vector2(cos(angle), sin(angle)) * r
		# Nada alto na frente da câmera (ela fica do lado +Z).
		if p.y > 0.5 and absf(p.x) < 12.0:
			continue
		var blocked := false
		for zone in _flat_zones:
			if zone.grow(1.5).has_point(p):
				blocked = true
		for other in placed:
			if other.distance_to(p) < 3.0:
				blocked = true
		if blocked:
			continue
		placed.append(p)
		var roll := _rng.randf()
		var kind := "green"
		if roll < 0.15:
			kind = "ipe_amarelo"
		elif roll < 0.28:
			kind = "ipe_roxo"
		_build_tree(p.x, p.y, kind)


func _build_tree(x: float, z: float, kind: String) -> void:
	var sv := detail_voxel
	var base := _top_at(x, z)
	var trunk_rows := _rng.randi_range(7, 11)
	var bark := Color(0.42, 0.29, 0.18)
	for row in trunk_rows:
		for c in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
			_add(Vector3(x + c.x * sv, base + (row + 0.5) * sv, z + c.y * sv), Vector3.ONE * sv, _jitter(bark, 0.03))
	var leaf_a := Color(0.2, 0.45, 0.15)
	var leaf_b := Color(0.33, 0.6, 0.2)
	var flat := 1.3
	if kind == "ipe_amarelo":
		leaf_a = Color(0.98, 0.78, 0.12)
		leaf_b = Color(1.0, 0.88, 0.3)
		flat = 1.7
	elif kind == "ipe_roxo":
		leaf_a = Color(0.78, 0.36, 0.66)
		leaf_b = Color(0.9, 0.52, 0.78)
		flat = 1.7
	var lv := ground_voxel
	var radius := _rng.randf_range(1.0, 1.5)
	var center := Vector3(x, base + trunk_rows * sv + 0.35, z)
	for i in range(-3, 4):
		for j in range(-2, 3):
			for k in range(-3, 4):
				var local := Vector3(i, j * flat, k) * lv
				if local.length() < radius + _rng.randf_range(-0.25, 0.2):
					_add(center + Vector3(i, j, k) * lv, Vector3.ONE * lv, _jitter(leaf_a.lerp(leaf_b, _rng.randf()), 0.02))


func _build_hay() -> void:
	var sv := detail_voxel
	var spots := [deg_to_rad(-60.0), deg_to_rad(-100.0), deg_to_rad(-150.0), deg_to_rad(200.0)]
	for a in spots:
		var p := Vector2(cos(a), sin(a)) * (arena_radius + 1.8)
		var stack := _rng.randi_range(1, 2)
		for level in stack:
			_hay_bale(Vector3(p.x, level * sv * 2.0, p.y), a)
		if _rng.randf() < 0.6:
			var side := Vector2(-sin(a), cos(a)) * 1.2
			_hay_bale(Vector3(p.x + side.x, 0.0, p.y + side.y), a)


## Fardo de feno: 4 × 2 × 2 cubos de detalhe, alinhado com a parede.
func _hay_bale(pos: Vector3, angle: float) -> void:
	var sv := detail_voxel
	var along := Vector3(-sin(angle), 0.0, cos(angle))
	for i in 4:
		for j in 2:
			for k in 2:
				var offset := along * ((i - 1.5) * sv) + Vector3(cos(angle), 0.0, sin(angle)) * ((k - 0.5) * sv)
				var color := Color(0.88, 0.75, 0.38) if (i + j) % 2 == 0 else Color(0.8, 0.66, 0.3)
				_add(pos + offset + Vector3(0.0, (j + 0.5) * sv, 0.0), Vector3.ONE * sv, _jitter(color, 0.03))


func _build_rocks() -> void:
	var sv := detail_voxel
	for i in 9:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(arena_radius + 1.5, world_half_size - 2.0)
		var p := Vector2(cos(a), sin(a)) * r
		if p.y > 3.0 and absf(p.x) < 8.0:
			continue
		var top := _top_at(p.x, p.y)
		var count := _rng.randi_range(3, 8)
		for c in count:
			var off := Vector3(_rng.randi_range(-1, 1), 0, _rng.randi_range(-1, 1)) * sv
			var level := 1 if c > 4 else 0
			_add(Vector3(p.x, top + (level + 0.5) * sv, p.y) + off, Vector3.ONE * sv, _jitter(Color(0.56, 0.56, 0.54), 0.05))


func _build_clouds() -> void:
	for i in 7:
		var center := Vector3(_rng.randf_range(-35.0, 35.0), _rng.randf_range(13.0, 18.0), _rng.randf_range(-45.0, -15.0))
		var cv := 1.0
		var len_x := _rng.randi_range(4, 8)
		var len_z := _rng.randi_range(2, 4)
		for ix in range(-len_x, len_x + 1):
			for iz in range(-len_z, len_z + 1):
				var e := Vector2(float(ix) / len_x, float(iz) / len_z).length()
				if e > 1.0 + _rng.randf_range(-0.15, 0.1):
					continue
				var layers := 2 if e < 0.5 else 1
				for iy in layers:
					var pos := center + Vector3(ix, iy, iz) * cv
					_cloud_xforms.append(Transform3D(Basis.from_scale(Vector3.ONE * cv), pos))
					_cloud_colors.append(_jitter(Color(0.98, 0.98, 1.0), 0.01))


# --- Utilidades ---------------------------------------------------------------

func _add(center: Vector3, size: Vector3, color: Color) -> void:
	_solid_xforms.append(Transform3D(Basis.from_scale(size), center))
	_solid_colors.append(color)


func _jitter(c: Color, amount: float) -> Color:
	var v := _rng.randf_range(-amount, amount)
	return Color(clampf(c.r + v, 0.0, 1.0), clampf(c.g + v, 0.0, 1.0), clampf(c.b + v, 0.0, 1.0), 1.0)


func _spawn_multimesh(node_name: String, xforms: Array[Transform3D], colors: PackedColorArray, shadows: bool) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.95
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	box.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
