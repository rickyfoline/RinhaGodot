extends SceneTree
## Teste headless do jogador (scenes/player/player.tscn) e da animação procedural (sem rig).
## Rodar: godot --headless --path . --script res://tests/test_character_motion.gd
## Deve imprimir CHARACTER_MOTION_OK.

var _player: Player
var _frames := 0
var _ok := true
var _max_lean := 0.0
var _max_leg := 0.0
var _min_squash := 1.0
var _max_stretch := 1.0
var _left_floor := false
var _landed := false
var _start_pos := Vector3.ZERO
var _arm_changed := false
var _max_hop := 0.0


func _initialize() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	ground.add_child(shape)
	ground.position.y = -0.5
	root.add_child(ground)
	_player = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(_player)
	_player.position = Vector3(0, 0.05, 0)


func _physics_process(_delta: float) -> bool:
	_frames += 1
	var model := _player.body
	match _frames:
		30:
			_start_pos = _player.global_position
			Input.action_press("move_forward")
			Input.action_press("run")
		90:
			# Correu 1 s para a frente (para longe da câmera = -Z).
			if _player.global_position.z > _start_pos.z - 2.0:
				_fail("não correu para a frente: %s" % _player.global_position)
			if _max_lean < deg_to_rad(6.0):
				_fail("corpo não inclinou correndo (%.2f rad)" % _max_lean)
			if _max_leg > 0.001:
				_fail("pernas mexeram com animate_limbs desligado (%.2f rad)" % _max_leg)
			if _max_hop < 0.08:
				_fail("não saltitou correndo (%.3f m)" % _max_hop)
			if _min_squash > 0.97:
				_fail("não achatou nos passos (%.3f)" % _min_squash)
			Input.action_press("jump")
		92:
			Input.action_release("jump")
		150:
			if not _left_floor:
				_fail("não pulou")
			if not _landed:
				_fail("não pousou")
			if _max_stretch < 1.08:
				_fail("não esticou no pulo (%.3f)" % _max_stretch)
			if _arm_changed:
				_fail("braços mexeram com animate_limbs desligado")
			Input.action_release("move_forward")
			Input.action_release("run")
		200:
			# Trocar o look recria as partes; a animação tem de continuar.
			_player.body.look = load("res://data/characters/looks/nobody_look.tres")
		215:
			var leg := model.get_part("LegL")
			if leg == null:
				_fail("perdeu a perna ao trocar o look")
			if absf(model.rotation.x) > deg_to_rad(3.0):
				_fail("ficou inclinado parado (%.2f)" % model.rotation.x)
			var velocity := Vector2(_player.velocity.x, _player.velocity.z).length()
			if velocity > 0.05:
				_fail("não parou ao soltar as teclas (%.2f)" % velocity)
			print("CHARACTER_MOTION_OK" if _ok else "CHARACTER_MOTION_FAIL")
			quit(0 if _ok else 1)
			return true
	_max_lean = maxf(_max_lean, model.rotation.x)
	if _player.is_on_floor():
		_max_hop = maxf(_max_hop, model.position.y)
	var leg_part := model.get_part("LegL")
	if leg_part:
		_max_leg = maxf(_max_leg, absf(leg_part.rotation.x))
	if _player.is_on_floor():
		if _left_floor:
			_landed = true
		_min_squash = minf(_min_squash, model.scale.y)
	else:
		_left_floor = true
		_max_stretch = maxf(_max_stretch, model.scale.y)
		var arm := model.get_part("ArmR")
		if arm and absf(arm.rotation.z) > 0.001:
			_arm_changed = true
	return false


func _fail(message: String) -> void:
	push_error(message)
	_ok = false
