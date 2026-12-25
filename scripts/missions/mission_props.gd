class_name MissionProps
extends RefCounted
## Objetos voxel das missões, montados com cubinhos: [centro, tamanho, cor].

const SHAPES := {
	&"egg": [
		[Vector3(0, 0.16, 0), Vector3(0.24, 0.2, 0.24), Color("fff4dc")],
		[Vector3(0, 0.3, 0), Vector3(0.16, 0.1, 0.16), Color("fffaf0")],
		[Vector3(0, 0.04, 0), Vector3(0.44, 0.08, 0.44), Color("c9a14a")],
	],
	&"herb": [
		[Vector3(0, 0.2, 0), Vector3(0.08, 0.4, 0.08), Color("3f7a34")],
		[Vector3(0.12, 0.3, 0), Vector3(0.2, 0.1, 0.12), Color("63b04a")],
		[Vector3(-0.12, 0.38, 0.04), Vector3(0.2, 0.1, 0.12), Color("78c45a")],
		[Vector3(0, 0.5, 0), Vector3(0.18, 0.16, 0.18), Color("b98be8")],
	],
	&"sack": [
		[Vector3(0, 0.22, 0), Vector3(0.46, 0.44, 0.3), Color("d9c79a")],
		[Vector3(0, 0.47, 0), Vector3(0.36, 0.08, 0.22), Color("b8a272")],
		[Vector3(0, 0.24, 0.155), Vector3(0.26, 0.16, 0.02), Color("d8603a")],
	],
	&"hay": [
		[Vector3(0, 0.22, 0), Vector3(0.66, 0.44, 0.44), Color("e2c35a")],
		[Vector3(0.16, 0.22, 0), Vector3(0.05, 0.46, 0.46), Color("a9793a")],
		[Vector3(-0.16, 0.22, 0), Vector3(0.05, 0.46, 0.46), Color("a9793a")],
	],
	&"chick": [
		[Vector3(0, 0.2, 0), Vector3(0.28, 0.24, 0.32), Color("ffd84a")],
		[Vector3(0, 0.4, 0.08), Vector3(0.22, 0.2, 0.22), Color("ffe36e")],
		[Vector3(0, 0.38, 0.22), Vector3(0.08, 0.06, 0.08), Color("f08a2a")],
		[Vector3(0.115, 0.43, 0.13), Vector3(0.02, 0.06, 0.05), Color("1a1008")],
		[Vector3(-0.115, 0.43, 0.13), Vector3(0.02, 0.06, 0.05), Color("1a1008")],
		[Vector3(0.07, 0.04, 0), Vector3(0.05, 0.08, 0.08), Color("f08a2a")],
		[Vector3(-0.07, 0.04, 0), Vector3(0.05, 0.08, 0.08), Color("f08a2a")],
	],
	&"arrow": [
		[Vector3(0, 0.5, 0), Vector3(0.22, 0.4, 0.22), Color("ffd35a")],
		[Vector3(0, 0.24, 0), Vector3(0.5, 0.14, 0.5), Color("ffd35a")],
		[Vector3(0, 0.1, 0), Vector3(0.3, 0.14, 0.3), Color("ffc23a")],
	],
}


static func build(kind: StringName) -> Node3D:
	return build_boxes(SHAPES.get(kind, SHAPES[&"egg"]), kind == &"arrow")


static func build_boxes(boxes: Array, glowing := false) -> Node3D:
	var root := Node3D.new()
	root.name = "Visual"
	for box in boxes:
		var mesh := BoxMesh.new()
		mesh.size = box[1]
		var material := StandardMaterial3D.new()
		material.albedo_color = box[2]
		material.roughness = 0.95
		if glowing:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.material = material
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.position = box[0]
		root.add_child(instance)
	return root
