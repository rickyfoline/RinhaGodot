extends SceneTree
## Nenhum ponto de missão pode ficar dentro de uma parede ou objeto sólido.
## godot --headless --path . --script res://tests/test_mission_points.gd

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var hub: Node3D = load("res://scenes/world/hub.tscn").instantiate()
	hub.set("use_save", false)
	root.add_child(hub)
	for i in 3:
		await physics_frame
	var space := hub.get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	for body in hub.find_children("*", "CharacterBody3D", true, false):
		exclude.append(body.get_rid())
	for file in DirAccess.get_files_at("res://data/missions"):
		if not file.trim_suffix(".remap").ends_with(".tres"):
			continue
		var mission: Resource = load("res://data/missions/" + file.trim_suffix(".remap"))
		for point: Vector3 in mission.get("points"):
			var query := PhysicsPointQueryParameters3D.new()
			query.position = point + Vector3(0, 0.4, 0)
			query.exclude = exclude
			if not space.intersect_point(query).is_empty():
				failures += 1
				print("FALHA: %s tem um ponto dentro de um sólido: %s" % [file, point])
	print("Pontos de missão: %d falha(s)" % failures)
	quit(1 if failures > 0 else 0)
