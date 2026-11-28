class_name CharacterAnimator
extends Node
## Anima um VoxelCharacter sem esqueleto (sem rig): o corpo inteiro pula, achata,
## estica e balança. Com `animate_limbs` ligado nas settings, as partes (Head,
## ArmL, ArmR, LegL, LegR) também giram nas articulações; desligado (padrão),
## ele só saltita. Mesmo estilo saltitante dos galos (scripts/roosters/rooster.gd).
##
## Como usar: coloque este nó como filho de um CharacterBody3D e aponte
## `character` para o VoxelCharacter e `body` para o corpo. Ele lê a velocidade e
## se está no chão sozinho, a cada frame. Sem `body`, fica só na pose parada
## (útil em vitrines). Os números ficam em `settings` (um CharacterAnimSettings).

## O modelo voxel a animar.
@export var character: VoxelCharacter
## O corpo que anda (de onde vem a velocidade). Pode ficar vazio.
@export var body: CharacterBody3D
## Os números da animação (data/characters/anim/*.tres).
@export var settings: CharacterAnimSettings

## Velocidades de referência (m/s). O Player preenche com as dele, para a
## animação saber o que é "andando" e o que é "correndo".
var walk_speed := 2.2
var run_speed := 4.6

## Carregando algo na frente do peito: braços ficam esticados para a frente, parados.
var carry_pose := false
## Ângulo dos braços na pose de carregar (graus; negativo = para a frente).
var carry_arm_angle := -55.0
var _phase := 0.0        # avança a cada frame; abs(sin) = pulinho, sin = balanço das pernas
var _time := 0.0
var _gait := 0.0         # 0 = parado, 1 = andando, 2 = correndo (suavizado)
var _air := 0.0          # 0 = no chão, 1 = no ar (suavizado)
var _lean := 0.0
var _bank := 0.0
var _vertical := 0.0     # velocidade vertical (m/s), para esticar subindo e achatar caindo
var _was_on_floor := true
var _prev_vertical := 0.0
var _last_yaw := 0.0
var _land := 0.0         # 1 logo depois de pousar, volta para 0 (tween)
var _takeoff := 0.0      # 1 logo depois de sair do chão, volta para 0 (tween)
var _land_tween: Tween
var _takeoff_tween: Tween


func _ready() -> void:
	if settings == null:
		settings = CharacterAnimSettings.new()
	_phase = randf() * TAU  # dois personagens lado a lado não pulam juntos
	if body:
		_last_yaw = _facing_yaw()


func _process(delta: float) -> void:
	if character == null or not character.is_inside_tree():
		return
	var s := settings
	var target_gait := 0.0
	var on_floor := true
	_time += delta

	if body:
		var horizontal := Vector2(body.velocity.x, body.velocity.z).length()
		target_gait = _speed_to_gait(horizontal)
		on_floor = body.is_on_floor()
		_vertical = body.velocity.y
		_update_jump_events(on_floor)
		_update_bank(delta)

	var k := 1.0 - exp(-s.blend_speed * delta)
	_gait = lerpf(_gait, target_gait if on_floor else _gait, k)
	_air = lerpf(_air, 0.0 if on_floor else 1.0, 1.0 - exp(-s.blend_speed * 1.5 * delta))

	# Ritmo: uma volta de abs(sin) = um passo = um pulinho.
	var steps := _blend(s.idle_hops_per_second, s.walk_steps_per_second, s.run_steps_per_second)
	_phase = fmod(_phase + delta * PI * steps, TAU * 100.0)
	var ground := 1.0 - _air
	var hop := absf(sin(_phase))          # 0 = pé no chão, 1 = no alto do pulinho
	var swing := sin(_phase)              # -1..1, perna esquerda vs. direita
	var moving := clampf(_gait, 0.0, 1.0)

	_apply_body(hop, swing, ground, moving, k)
	_apply_limbs(hop, swing, ground, moving)
	_was_on_floor = on_floor
	_prev_vertical = _vertical


# --- Corpo inteiro (o nó do VoxelCharacter) ---------------------------------

func _apply_body(hop: float, swing: float, ground: float, moving: float, k: float) -> void:
	var s := settings
	var height := _blend(s.idle_hop_height, s.walk_hop_height, s.run_hop_height)
	character.position = Vector3(0.0, hop * height * ground, 0.0)

	# Achata no chão a cada passo, estica um pouco no alto.
	var squash_y := lerpf(1.0 - s.step_squash, 1.0 + s.step_squash * 0.4, hop)
	squash_y = lerpf(1.0, squash_y, ground)
	# No ar: estica subindo, volta ao normal caindo.
	squash_y *= 1.0 + _air * clampf(_vertical * 0.04, -0.05, s.jump_stretch)
	squash_y *= 1.0 + _takeoff * s.jump_stretch
	squash_y *= 1.0 - _land * s.land_squash
	var wide := 1.0 / sqrt(maxf(squash_y, 0.05))  # mantém o "volume": achatou, alarga
	character.scale = Vector3(wide, squash_y, wide)

	# Inclina para a frente andando/correndo e ginga de um lado para o outro.
	_lean = lerpf(_lean, _blend(0.0, s.walk_lean, s.run_lean), k)
	var sway := swing * _blend(0.0, s.walk_sway, s.run_sway) * ground
	sway += sin(_time * 1.3) * 1.5 * (1.0 - moving)  # balancinho parado
	# rotation.y fica com quem controla o personagem (ele gira o modelo para onde anda).
	character.rotation = Vector3(deg_to_rad(_lean), character.rotation.y, deg_to_rad(sway) + _bank)


# --- Partes (giram na articulação) -------------------------------------------

func _apply_limbs(hop: float, swing: float, ground: float, moving: float) -> void:
	var s := settings
	if not s.animate_limbs:
		# Só saltitando: braços, pernas e cabeça ficam parados na pose de descanso.
		for part_name in ["LegL", "LegR", "ArmL", "ArmR", "Head"]:
			_rotate_part(part_name, Vector3.ZERO)
		_apply_carry_pose()
		return
	var leg_amp := _blend(0.0, s.walk_leg_swing, s.run_leg_swing)
	var leg := deg_to_rad(swing * leg_amp) * ground
	var tuck := deg_to_rad(s.air_leg_tuck) * _air
	_rotate_part("LegL", Vector3(leg - tuck, 0.0, 0.0))
	_rotate_part("LegR", Vector3(-leg + tuck * 0.6, 0.0, 0.0))

	# Braços ao contrário das pernas; no ar, abrem para os lados.
	var arm := -leg * s.arm_swing_ratio
	var spread := deg_to_rad(s.idle_arm_spread * (1.0 - moving) + s.air_arm_spread * _air)
	spread += deg_to_rad(4.0) * hop * moving  # braço "quica" junto com o passo
	_rotate_part("ArmL", Vector3(arm, 0.0, -spread))
	_rotate_part("ArmR", Vector3(-arm, 0.0, spread))
	_apply_carry_pose()

	# Cabeça: acena a cada passo, compensa a inclinação e entorta um pouco parada.
	var nod := deg_to_rad(s.head_nod) * (1.0 - hop) * moving
	var tilt := deg_to_rad(s.idle_head_tilt) * sin(_time * 0.9) * (1.0 - moving)
	_rotate_part("Head", Vector3(nod - deg_to_rad(_lean) * 0.4, 0.0, tilt))


func _apply_carry_pose() -> void:
	if not carry_pose:
		return
	var a := deg_to_rad(carry_arm_angle)
	_rotate_part("ArmL", Vector3(a, 0.0, deg_to_rad(-6.0)))
	_rotate_part("ArmR", Vector3(a, 0.0, deg_to_rad(6.0)))


func _rotate_part(part_name: String, euler: Vector3) -> void:
	# Busca a parte a cada frame: se o look mudar, o VoxelCharacter recria as partes.
	var part := character.get_part(part_name)
	if part:
		part.rotation = euler


# --- Pulo e pouso -------------------------------------------------------------

func _update_jump_events(on_floor: bool) -> void:
	if _was_on_floor and not on_floor and _vertical > 0.5:
		_play_takeoff()
	elif not _was_on_floor and on_floor:
		# Quanto mais rápido caía, mais achata (0,35 a 1).
		play_land(clampf(-_prev_vertical / 7.0, 0.35, 1.0))


func _play_takeoff() -> void:
	if _takeoff_tween:
		_takeoff_tween.kill()
	_takeoff = 1.0
	_takeoff_tween = create_tween()
	_takeoff_tween.tween_property(self, "_takeoff", 0.0, 0.3) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Achata e volta com um quique (TRANS_BACK passa um pouco do ponto).
## `strength` de 0 a 1. Pode chamar de fora, ex.: ao pegar um objeto pesado.
func play_land(strength: float = 1.0) -> void:
	if _land_tween:
		_land_tween.kill()
	_land = strength
	_land_tween = create_tween()
	_land_tween.tween_property(self, "_land", 0.0, settings.land_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_bank(delta: float) -> void:
	# Inclina para dentro da curva, proporcional à velocidade de giro.
	var yaw := _facing_yaw()
	var yaw_rate := angle_difference(_last_yaw, yaw) / maxf(delta, 0.0001)
	_last_yaw = yaw
	var limit := deg_to_rad(settings.max_bank)
	var target := clampf(-yaw_rate * settings.turn_bank * clampf(_gait, 0.0, 2.0), -limit, limit)
	_bank = lerpf(_bank, target, 1.0 - exp(-8.0 * delta))


# --- Ajudantes ----------------------------------------------------------------

## Para onde o personagem olha: giro do corpo + giro do modelo (o Player gira só o modelo).
func _facing_yaw() -> float:
	return body.global_rotation.y + character.rotation.y


## Converte a velocidade em "marcha": 0 parado, 1 andando, 2 correndo.
func _speed_to_gait(speed: float) -> float:
	if speed <= walk_speed:
		return speed / maxf(walk_speed, 0.01)
	return clampf(1.0 + (speed - walk_speed) / maxf(run_speed - walk_speed, 0.01), 1.0, 2.0)


## Mistura três valores (parado, andando, correndo) pela marcha atual.
func _blend(idle: float, walk: float, run: float) -> float:
	if _gait <= 1.0:
		return lerpf(idle, walk, _gait)
	return lerpf(walk, run, _gait - 1.0)
