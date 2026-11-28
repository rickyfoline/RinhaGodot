class_name PlayerCharacter
extends CharacterBody3D
## Personagem jogável (Fase 2, primeira parte): anda, corre e pula.
## O visual é um VoxelCharacter (nó Model) e a animação é o CharacterAnimator
## (nó Animator), tudo por código, sem esqueleto.
## WASD/setas andam (em relação à câmera), Shift corre, Espaço pula.

## Visual do personagem (data/characters/looks/*.tres).
@export var look: CharacterLook:
	set(value):
		look = value
		if is_node_ready():
			model.look = look
## Números do movimento (data/characters/player_move.tres).
@export var move_settings: PlayerMoveSettings
## Câmera usada para saber o que é "frente". Vazio = usa a câmera ativa.
@export var camera: Camera3D
## Desligue para o personagem ignorar o teclado (ex.: durante um diálogo).
@export var input_enabled: bool = true

@onready var model: VoxelCharacter = $Model
@onready var animator: CharacterAnimator = $Animator


func _ready() -> void:
	if move_settings == null:
		move_settings = PlayerMoveSettings.new()
	if look:
		model.look = look
	animator.walk_speed = move_settings.walk_speed
	animator.run_speed = move_settings.run_speed


func _physics_process(delta: float) -> void:
	var s := move_settings
	var input := Vector2.ZERO
	var running := false
	if input_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		running = Input.is_action_pressed("run")
	var dir := _camera_relative(input)

	# Acelera até a velocidade alvo (andar ou correr); no ar, controla menos.
	var target := dir * (s.run_speed if running else s.walk_speed)
	var rate := s.acceleration if dir != Vector3.ZERO else s.deceleration
	if not is_on_floor():
		rate *= s.air_control
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if is_on_floor():
		if input_enabled and Input.is_action_just_pressed("jump"):
			velocity.y = s.jump_velocity
	else:
		velocity.y -= s.gravity * delta

	move_and_slide()

	# Vira para onde está andando (o modelo olha para +Z).
	if dir.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-s.turn_speed * delta))


## Transforma o input (W = para cima na tela) numa direção no chão, a partir da câmera.
func _camera_relative(input: Vector2) -> Vector3:
	if input == Vector2.ZERO:
		return Vector3.ZERO
	var cam := camera if camera else get_viewport().get_camera_3d()
	var forward := Vector3.FORWARD
	var right := Vector3.RIGHT
	if cam:
		forward = -cam.global_basis.z
		forward.y = 0.0
		right = cam.global_basis.x
		right.y = 0.0
		if forward.length() < 0.01:
			forward = -cam.global_basis.y  # câmera olhando reto para baixo
			forward.y = 0.0
		forward = forward.normalized()
		right = right.normalized()
	var dir := right * input.x - forward * input.y
	return dir.normalized() if dir.length() > 1.0 else dir
