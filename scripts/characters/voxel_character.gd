@tool
class_name VoxelCharacter
extends Node3D
## Personagem jogável em voxel, montado por código a partir de cubos.
## A base é sempre a mesma; o CharacterLook decide as cores e as peças.
##
## Cada parte é um nó separado (Head, Torso, ArmL, ArmR, LegL, LegR), com o
## pivô na articulação (ombro, quadril), para animar andar e agarrar depois.
## A frente do personagem aponta para +Z.

const VOXEL := 0.07  ## Tamanho de um cubo em metros (personagem ≈ 1,7 m).

@export var look: CharacterLook:
	set(value):
		if look and look.changed.is_connected(rebuild):
			look.changed.disconnect(rebuild)
		look = value
		if look:
			look.changed.connect(rebuild)
		rebuild()

## Semente da variação de cor. Mesma semente = mesmo resultado.
@export var jitter_seed: int = 7:
	set(value):
		jitter_seed = value
		rebuild()

var _rng := RandomNumberGenerator.new()
var _material: StandardMaterial3D


func _ready() -> void:
	rebuild()


## Monta (ou remonta) todas as partes. Chamado sozinho quando o look muda.
func rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.has_meta("voxel_part"):
			remove_child(child)
			child.queue_free()
	if look == null:
		return
	_rng.seed = jitter_seed
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.9

	_build_legs()
	_build_torso()
	_build_arms()
	_build_head()


# --- Partes -----------------------------------------------------------------

func _build_legs() -> void:
	for side in [-1, 1]:
		var vox := {}
		var x0 := 1 if side == 1 else -4
		# Perna: y 2..6 (pivô do quadril em y = 6).
		for x in range(x0, x0 + 3):
			for z in range(-1, 2):
				for y in range(2, 6):
					var c := look.pants_color
					if look.shorts and y < 4:
						c = look.skin_color
					if look.footwear == CharacterLook.Footwear.BOOTS and y < 3:
						c = look.footwear_color
					vox[Vector3i(x, y, z)] = c
		# Pé: y 0..2, avança para a frente.
		for x in range(x0, x0 + 3):
			for z in range(-1, 3):
				for y in range(0, 2):
					var c := look.footwear_color
					if look.footwear == CharacterLook.Footwear.SANDALS:
						# Sola embaixo, tira na frente, resto é pele (dedos).
						c = look.skin_color
						if y == 0:
							c = look.footwear_color.darkened(0.2)
						elif z == 0:
							c = look.footwear_color
					vox[Vector3i(x, y, z)] = c
		_spawn_part("LegL" if side == -1 else "LegR", vox, Vector3i(0, 6, 0))


func _build_torso() -> void:
	var vox := {}
	# Tronco: x -5..5, y 6..14, z -2..2 (barriga 1 cubo à frente no meio).
	for x in range(-5, 5):
		for y in range(6, 14):
			var z_front := 3 if (y >= 7 and y <= 11 and x >= -4 and x <= 3) else 2
			for z in range(-2, z_front):
				vox[Vector3i(x, y, z)] = _torso_color(x, y, z, z == z_front - 1)
	# Pescoço curto.
	for x in range(-2, 2):
		for z in range(-1, 1):
			vox[Vector3i(x, 14, z)] = look.skin_color
	_add_belt(vox)
	if look.chest_mark:
		vox[Vector3i(-2, 12, 2)] = look.chest_mark_color
		vox[Vector3i(1, 12, 2)] = look.chest_mark_color
		vox[Vector3i(-1, 11, 2)] = look.chest_mark_color
		vox[Vector3i(0, 11, 2)] = look.chest_mark_color
		vox[Vector3i(-2, 10, 2)] = look.chest_mark_color
		vox[Vector3i(1, 10, 2)] = look.chest_mark_color
	_spawn_part("Torso", vox, Vector3i.ZERO)


func _torso_color(x: int, y: int, z: int, is_front: bool) -> Color:
	if y == 6:
		return look.pants_color
	if y == 7:
		# Barra da camisa. Rasgada: alterna buracos que mostram a calça.
		if look.shirt_torn:
			return look.pants_color if (x + z) % 3 == 0 else look.shirt_color.darkened(0.15)
		return look.shirt_hem_color
	if look.shirt_torn and is_front and _is_hole(x, y):
		return look.skin_color.darkened(0.1)
	return look.shirt_color


func _is_hole(x: int, y: int) -> bool:
	# Furos fixos na frente da camisa (desenho pensado à mão).
	return Vector2i(x, y) in [Vector2i(-4, 12), Vector2i(-3, 12), Vector2i(2, 10),
		Vector2i(3, 9), Vector2i(2, 9), Vector2i(-3, 8)]


func _add_belt(vox: Dictionary) -> void:
	var y := 8
	if look.belt_style == CharacterLook.BeltStyle.LEATHER:
		for key in vox.keys():
			if key.y == y:
				vox[key] = look.belt_color
		# Fivela saltada à frente.
		for x in range(-1, 1):
			vox[Vector3i(x, y, 3)] = look.buckle_color
		vox[Vector3i(-1, y + 1, 3)] = look.buckle_color
	else:
		for key in vox.keys():
			if key.y == y:
				vox[key] = look.belt_color if (key.x + key.z) % 2 == 0 else look.belt_color.darkened(0.15)
		# Nó da corda pendurado na frente.
		vox[Vector3i(0, y, 3)] = look.belt_color.darkened(0.1)
		vox[Vector3i(0, y - 1, 3)] = look.belt_color
		vox[Vector3i(1, y - 2, 3)] = look.belt_color.darkened(0.1)


func _build_arms() -> void:
	for side in [-1, 1]:
		var vox := {}
		var x0 := 5 if side == 1 else -8
		# Braço: y 9..14 (pivô do ombro em y = 13). Manga em cima.
		for x in range(x0, x0 + 3):
			for z in range(-1, 2):
				for y in range(9, 14):
					var c := look.skin_color
					if y >= 12:
						c = look.shirt_color
						if look.shirt_torn and y == 12 and (x + z) % 2 == 0:
							c = look.skin_color
					vox[Vector3i(x, y, z)] = c
		# Mão: bloco mais largo, y 6..9. Luva ou pele.
		var hand := look.glove_color if look.has_gloves else look.skin_color
		var hx0 := x0 if side == 1 else x0 - 1
		for x in range(hx0, hx0 + 4):
			for z in range(-1, 3):
				for y in range(6, 9):
					vox[Vector3i(x, y, z)] = hand
		_spawn_part("ArmL" if side == -1 else "ArmR", vox, Vector3i(x0 + 1, 13, 0))


func _build_head() -> void:
	var vox := {}
	# Cabeça grande arredondada: x -5..5, y 15..25, z -4..5.
	for x in range(-5, 5):
		for y in range(15, 25):
			for z in range(-4, 5):
				if _is_rounded_corner(x, y, z):
					continue
				vox[Vector3i(x, y, z)] = look.skin_color
	# Olhos: um cubo preto de cada lado, na face da frente.
	vox[Vector3i(-3, 20, 4)] = look.eye_color
	vox[Vector3i(-3, 21, 4)] = look.eye_color
	vox[Vector3i(2, 20, 4)] = look.eye_color
	vox[Vector3i(2, 21, 4)] = look.eye_color
	# Nariz grande e redondo saltando da cara (6 x 5 cubos, 3 de fundura).
	for x in range(-3, 3):
		for y in range(15, 20):
			for z in range(5, 8):
				var edge_x := x == -3 or x == 2
				var edge_y := y == 15 or y == 19
				if edge_x and edge_y:
					continue  # Quinas cortadas: nariz arredondado.
				if z == 7 and (edge_x or edge_y):
					continue  # Ponta menor que a base.
				vox[Vector3i(x, y, z)] = look.nose_color
	_spawn_part("Head", vox, Vector3i(0, 15, 0))


func _is_rounded_corner(x: int, y: int, z: int) -> bool:
	var ex := x == -5 or x == 4
	var ey := y == 15 or y == 24
	var ez := z == -4 or z == 4
	# Corta as quinas e arestas para arredondar a caixa.
	return (ex and ey) or (ex and ez) or (ey and ez)


# --- Geração da malha --------------------------------------------------------

const _FACES := [
	[Vector3i(1, 0, 0), [Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(1, 0, 1)]],
	[Vector3i(-1, 0, 0), [Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(0, 1, 0), Vector3(0, 0, 0)]],
	[Vector3i(0, 1, 0), [Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 0)]],
	[Vector3i(0, -1, 0), [Vector3(0, 0, 1), Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1)]],
	[Vector3i(0, 0, 1), [Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(0, 1, 1), Vector3(0, 0, 1)]],
	[Vector3i(0, 0, -1), [Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0)]],
]


## Cria um MeshInstance3D com os cubos dados. `pivot` (em cubos) vira a origem
## do nó, para a parte girar na articulação certa.
func _spawn_part(part_name: String, vox: Dictionary, pivot: Vector3i) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for key: Vector3i in vox:
		var color := _jitter(vox[key])
		for face in _FACES:
			if vox.has(key + face[0]):
				continue  # Face escondida por um vizinho: não desenha.
			var normal := Vector3(face[0])
			var corners: Array = face[1]
			var pts: Array[Vector3] = []
			for corner: Vector3 in corners:
				pts.append((Vector3(key - pivot) + corner) * VOXEL)
			for i in [0, 2, 1, 0, 3, 2]:
				st.set_color(color)
				st.set_normal(normal)
				st.add_vertex(pts[i])
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = st.commit()
	mi.material_override = _material
	mi.position = Vector3(pivot) * VOXEL
	mi.set_meta("voxel_part", true)
	add_child(mi)


func _jitter(c: Color) -> Color:
	if look.color_jitter <= 0.0:
		return c
	var f := 1.0 + _rng.randf_range(-look.color_jitter, look.color_jitter)
	return Color(c.r * f, c.g * f, c.b * f, c.a)


## Parte pelo nome (Head, Torso, ArmL, ArmR, LegL, LegR), para animar.
func get_part(part_name: String) -> MeshInstance3D:
	return get_node_or_null(part_name) as MeshInstance3D
