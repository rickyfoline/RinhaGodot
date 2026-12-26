class_name Player
extends CharacterBody3D
## Personagem jogável no mundo (Fase 2): anda, corre, pula e interage.
## O visual é o VoxelCharacter com o CharacterLook do personagem escolhido, animado
## pelo nó Animator (CharacterAnimator: pulinhos, achatar/esticar e balanços, sem rig).
##
## Controles: WASD/setas andam (relativo à câmera), Shift corre, Espaço pula,
## E interage com a porta/objeto mais perto, ou pega/solta um objeto (Grabbable). Mouse gira a câmera (Alt solta o
## cursor), roda do mouse aproxima/afasta.

## Emitido quando o alvo de interação muda (null = nada por perto). A HUD do mundo mostra o texto.
signal interactable_changed(target: Interactable)
## Emitido ao pegar (item) ou soltar (null) um objeto.
signal carried_changed(item: Grabbable)

@export_group("Movimento")
@export var walk_speed: float = 3.2
## Multiplicador da velocidade segurando Shift.
@export var run_multiplier: float = 1.8
@export var jump_velocity: float = 4.8
@export var gravity: float = 14.0
## Quão rápido o corpo gira para a direção do movimento.
@export var turn_speed: float = 12.0
@export var acceleration: float = 18.0
## Velocidade carregando algo (multiplica a de andar; não dá para correr).
@export var carry_speed_multiplier: float = 0.85

@export_group("Câmera")
@export var mouse_sensitivity: float = 0.0035

## Falso quando há uma tela aberta: o cursor volta a aparecer e a câmera não gira.
var mouse_look := true
@export var min_pitch_deg: float = -60.0
@export var max_pitch_deg: float = -8.0
@export var min_zoom: float = 3.0
@export var max_zoom: float = 9.0

@export_group("Visual")
## Visual de cada personagem. Índice = GameState.CharacterType (NONE, HEIR, NOBODY).
@export var looks: Array[CharacterLook] = []

var _target: Interactable
## Objeto que o jogador está carregando (null = mãos livres).
var carrying: Grabbable
## Quem decide o que acontece ao soltar (ex.: o mundo guarda a ração no galinheiro).
## Recebe o Grabbable e retorna true se cuidou dele; senão, ele cai na frente do jogador.
var drop_handler: Callable
## Quem decide se dá para pegar (ex.: galinheiro cheio impede roubar). Recebe o Grabbable.
var grab_filter: Callable
var _nearby: Array[Interactable] = []

@onready var body: VoxelCharacter = $Body
@onready var animator: CharacterAnimator = $Animator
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
	# A animação (pulinhos, balanços) precisa saber o que é andar e o que é correr.
	animator.walk_speed = walk_speed
	animator.run_speed = walk_speed * run_multiplier
	interact_area.area_entered.connect(_on_area_entered)
	interact_area.area_exited.connect(_on_area_exited)
	camera.current = true


## O mouse fica preso ao jogo para girar a câmera; segurar Alt solta o cursor.
func _process(_delta: float) -> void:
	var wanted := Input.MOUSE_MODE_CAPTURED if mouse_look and not Input.is_key_pressed(KEY_ALT) \
		else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != wanted:
		Input.mouse_mode = wanted


## Pausa (o _process para) e troca de cena devolvem o cursor.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			spring_arm.spring_length = clampf(spring_arm.spring_length - 0.5, min_zoom, max_zoom)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			spring_arm.spring_length = clampf(spring_arm.spring_length + 0.5, min_zoom, max_zoom)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		camera_yaw.rotate_y(-motion.screen_relative.x * mouse_sensitivity)
		camera_pitch.rotation.x = clampf(camera_pitch.rotation.x - motion.screen_relative.y * mouse_sensitivity,
			deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	elif event.is_action_pressed("grab"):
		use_grab()


## Tecla E: solta o que carrega, pega um objeto ou interage com o alvo.
func use_grab() -> void:
	if carrying:
		drop_carried()
	elif _target and _target.get_parent() is Grabbable:
		pick_up(_target.get_parent() as Grabbable)
	elif _target:
		_target.interact(self)


func pick_up(item: Grabbable) -> void:
	if carrying or item.is_carried():
		return
	if grab_filter.is_valid() and not grab_filter.call(item):
		return
	_nearby.erase(item.pickup)
	item.grab(self, body)
	Sounds.play(&"pickup", -2.0, 0.1)
	carrying = item
	animator.carry_pose = true
	_pick_target()
	carried_changed.emit(item)


## Tira o objeto dos braços sem soltar no chão (quem chama decide o que fazer com ele).
func take_carried() -> Grabbable:
	var item := carrying
	carrying = null
	animator.carry_pose = false
	if item:
		carried_changed.emit(null)
	return item


## Solta o objeto. Se o drop_handler cuidar dele (ex.: guardou), ele não cai no chão.
func drop_carried() -> void:
	if carrying == null:
		return
	var item := carrying
	carrying = null
	animator.carry_pose = false
	if drop_handler.is_valid() and drop_handler.call(item):
		carried_changed.emit(null)
		return
	item.drop(get_parent(), body.global_transform.basis.z)
	carried_changed.emit(null)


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
	if carrying:
		speed = walk_speed * carry_speed_multiplier
	var target_velocity := direction * speed
	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)
	move_and_slide()
	# Os galos andam: o alvo mais próximo muda sem ninguém entrar ou sair da área.
	if _nearby.size() > 1:
		_pick_target()
	if direction.length() > 0.05:
		# O VoxelCharacter olha para +Z; gira o corpo (não a câmera) para a direção.
		var target_yaw := atan2(direction.x, direction.z)
		body.rotation.y = lerp_angle(body.rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))


## Gira a câmera para olhar na direção dada (usado ao chegar numa área).
func face(yaw: float) -> void:
	body.rotation.y = yaw
	camera_yaw.rotation.y = yaw + PI


func _on_area_entered(area: Area3D) -> void:
	if area is Interactable and not (carrying and area == carrying.pickup):
		_nearby.append(area)
		_pick_target()


func _on_area_exited(area: Area3D) -> void:
	_nearby.erase(area)
	_pick_target()


func _pick_target() -> void:
	var best: Interactable = null
	var best_dist := INF
	for item in _nearby:
		if not is_instance_valid(item) or not item.monitorable:
			continue
		var d := global_position.distance_to(item.global_position)
		if d < best_dist:
			best = item
			best_dist = d
	if best != _target:
		_target = best
		interactable_changed.emit(_target)
