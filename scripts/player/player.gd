class_name Player
extends CharacterBody3D
## Personagem jogável no mundo (Fase 2): anda, corre, pula e interage.
## O visual é o VoxelCharacter com o CharacterLook do personagem escolhido.
##
## Controles: WASD/setas andam (relativo à câmera), Shift corre, Espaço pula,
## E interage com a porta/objeto mais perto. Mouse gira a câmera (botão direito
## segurado), roda do mouse aproxima/afasta.

## Emitido quando o alvo de interação muda (null = nada por perto). A HUD do mundo mostra o texto.
signal interactable_changed(target: Interactable)

@export_group("Movimento")
@export var walk_speed: float = 3.2
## Multiplicador da velocidade segurando Shift.
@export var run_multiplier: float = 1.8
@export var jump_velocity: float = 4.8
@export var gravity: float = 14.0
## Quão rápido o corpo gira para a direção do movimento.
@export var turn_speed: float = 12.0
@export var acceleration: float = 18.0

@export_group("Câmera")
@export var mouse_sensitivity: float = 0.005
@export var min_pitch_deg: float = -60.0
@export var max_pitch_deg: float = -8.0
@export var min_zoom: float = 3.0
@export var max_zoom: float = 9.0

@export_group("Visual")
## Visual de cada personagem. Índice = GameState.CharacterType (NONE, HEIR, NOBODY).
@export var looks: Array[CharacterLook] = []

var _target: Interactable
var _nearby: Array[Interactable] = []
var _rotating_camera := false

@onready var body: VoxelCharacter = $Body
@onready var camera_yaw: Node3D = $CameraYaw
@onready var camera_pitch: Node3D = $CameraYaw/CameraPitch
@onready var spring_arm: SpringArm3D = $CameraYaw/CameraPitch/SpringArm3D
@onready var camera: Camera3D = $CameraYaw/CameraPitch/SpringArm3D/Camera3D
@onready var interact_area: Area3D = $InteractArea


func _ready() -> void:
	var game_state := get_node_or_null("/root/GameState")
	var type: int = game_state.character_type if game_state else 1
	if looks.size() > 0:
		body.look = looks[clampi(type, 0, looks.size() - 1)] if type > 0 else looks[mini(1, looks.size() - 1)]
	interact_area.area_entered.connect(_on_area_entered)
	interact_area.area_exited.connect(_on_area_exited)
	camera.current = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rotating_camera = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			spring_arm.spring_length = clampf(spring_arm.spring_length - 0.5, min_zoom, max_zoom)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			spring_arm.spring_length = clampf(spring_arm.spring_length + 0.5, min_zoom, max_zoom)
	elif event is InputEventMouseMotion and _rotating_camera:
		var motion := event as InputEventMouseMotion
		camera_yaw.rotate_y(-motion.relative.x * mouse_sensitivity)
		camera_pitch.rotation.x = clampf(camera_pitch.rotation.x - motion.relative.y * mouse_sensitivity,
			deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	elif event.is_action_pressed("grab") and _target:
		_target.interact(self)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Direção relativa à câmera (só o giro horizontal).
	var direction := (camera_yaw.global_transform.basis * Vector3(input.x, 0.0, input.y))
	direction.y = 0.0
	direction = direction.normalized() * minf(input.length(), 1.0)
	var speed := walk_speed * (run_multiplier if Input.is_action_pressed("run") else 1.0)
	var target_velocity := direction * speed
	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)
	move_and_slide()
	if direction.length() > 0.05:
		# O VoxelCharacter olha para +Z; gira o corpo (não a câmera) para a direção.
		var target_yaw := atan2(direction.x, direction.z)
		body.rotation.y = lerp_angle(body.rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))
	_update_walk_bob(delta, Vector2(velocity.x, velocity.z).length())


## Balanço simples dos braços e pernas ao andar (até a animação definitiva).
var _walk_time := 0.0
func _update_walk_bob(delta: float, speed: float) -> void:
	var amount := clampf(speed / (walk_speed * run_multiplier), 0.0, 1.0)
	_walk_time += delta * (6.0 + 6.0 * amount)
	var swing := sin(_walk_time) * 0.7 * amount
	for part_info in [["LegL", swing], ["LegR", -swing], ["ArmL", -swing * 0.8], ["ArmR", swing * 0.8]]:
		var part := body.get_part(part_info[0])
		if part:
			part.rotation.x = lerpf(part.rotation.x, part_info[1], 1.0 - exp(-12.0 * delta))


## Gira a câmera para olhar na direção dada (usado ao chegar numa área).
func face(yaw: float) -> void:
	body.rotation.y = yaw
	camera_yaw.rotation.y = yaw + PI


func _on_area_entered(area: Area3D) -> void:
	if area is Interactable:
		_nearby.append(area)
		_pick_target()


func _on_area_exited(area: Area3D) -> void:
	_nearby.erase(area)
	_pick_target()


func _pick_target() -> void:
	var best: Interactable = null
	var best_dist := INF
	for item in _nearby:
		var d := global_position.distance_to(item.global_position)
		if d < best_dist:
			best = item
			best_dist = d
	if best != _target:
		_target = best
		interactable_changed.emit(_target)
