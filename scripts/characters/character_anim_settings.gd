class_name CharacterAnimSettings
extends Resource
## Números da animação procedural do personagem (sem esqueleto).
## Mesmo estilo dos galos: pulinhos, achatar/esticar e balanços, tudo por código.
## Edite o .tres em data/characters/anim/ pelo Inspector e rode de novo (F6).
## Ângulos em graus, alturas em metros.

## Mexe braços e pernas (balanço ao andar, braços abertos no pulo).
## Desligado = o personagem se move só saltitando, com o corpo inteiro rígido.
@export var animate_limbs: bool = false

@export_group("Parado")
## Pulinhos por segundo parado (respiração saltitante).
@export_range(0.0, 6.0) var idle_hops_per_second: float = 1.6
## Altura do pulinho parado.
@export_range(0.0, 0.2) var idle_hop_height: float = 0.03
## Inclinação da cabeça de um lado para o outro, parado.
@export_range(0.0, 15.0) var idle_head_tilt: float = 4.0
## Braços levemente abertos parado.
@export_range(0.0, 30.0) var idle_arm_spread: float = 4.0

@export_group("Andando")
## Passos por segundo andando (cada passo é um pulinho).
@export_range(0.5, 8.0) var walk_steps_per_second: float = 3.4
## Altura do pulinho a cada passo, andando.
@export_range(0.0, 0.4) var walk_hop_height: float = 0.12
## Quanto as pernas balançam para frente e para trás, andando.
@export_range(0.0, 80.0) var walk_leg_swing: float = 32.0
## Inclinação do corpo para a frente, andando.
@export_range(0.0, 30.0) var walk_lean: float = 5.0
## Balanço do corpo de um lado para o outro (gingado), andando.
@export_range(0.0, 20.0) var walk_sway: float = 5.0

@export_group("Correndo")
@export_range(0.5, 10.0) var run_steps_per_second: float = 5.0
@export_range(0.0, 0.5) var run_hop_height: float = 0.2
@export_range(0.0, 90.0) var run_leg_swing: float = 48.0
@export_range(0.0, 40.0) var run_lean: float = 14.0
@export_range(0.0, 20.0) var run_sway: float = 7.0

@export_group("Corpo")
## Braço balança esta fração do balanço da perna (sempre ao contrário da perna).
@export_range(0.0, 2.0) var arm_swing_ratio: float = 0.9
## Quanto achata quando o pé encosta no chão em cada passo (0,08 = 8%).
@export_range(0.0, 0.3) var step_squash: float = 0.1
## Cabeça balança para a frente a cada passo.
@export_range(0.0, 20.0) var head_nod: float = 5.0
## Inclinação para dentro da curva quando o personagem vira.
@export_range(0.0, 0.3) var turn_bank: float = 0.05
## Limite dessa inclinação.
@export_range(0.0, 30.0) var max_bank: float = 12.0
## Quão rápido uma pose se mistura com a outra (maior = troca mais seca).
@export_range(1.0, 30.0) var blend_speed: float = 10.0

@export_group("Pulo")
## Quanto estica para cima ao sair do chão (0,18 = 18% mais alto).
@export_range(0.0, 0.5) var jump_stretch: float = 0.18
## Braços abrindo no ar.
@export_range(0.0, 150.0) var air_arm_spread: float = 55.0
## Pernas dobrando no ar (uma vai para a frente, a outra para trás).
@export_range(0.0, 60.0) var air_leg_tuck: float = 22.0
## Quanto achata ao pousar de um pulo alto (0,3 = 30% mais baixo).
@export_range(0.0, 0.6) var land_squash: float = 0.28
## Tempo do achatar-e-voltar ao pousar, em segundos.
@export_range(0.05, 1.0) var land_time: float = 0.28
