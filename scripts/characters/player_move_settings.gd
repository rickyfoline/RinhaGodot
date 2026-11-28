class_name PlayerMoveSettings
extends Resource
## Números do movimento do personagem jogável (andar, correr, pular).
## Edite data/characters/player_move.tres pelo Inspector.

## Velocidade andando, em metros por segundo.
@export_range(0.5, 10.0) var walk_speed: float = 2.2
## Velocidade segurando Shift.
@export_range(0.5, 15.0) var run_speed: float = 4.6
## Quão rápido chega na velocidade (m/s²). Maior = mais "seco".
@export_range(1.0, 60.0) var acceleration: float = 14.0
## Quão rápido para quando solta as teclas (m/s²).
@export_range(1.0, 60.0) var deceleration: float = 18.0
## Controle no ar (0 = nenhum, 1 = igual ao chão).
@export_range(0.0, 1.0) var air_control: float = 0.5
## Velocidade para cima no pulo (m/s). Altura ≈ v² / (2 × gravidade).
@export_range(1.0, 15.0) var jump_velocity: float = 5.2
## Gravidade (m/s²). Mais alta que a real (9,8) deixa o pulo mais "de desenho".
@export_range(1.0, 40.0) var gravity: float = 15.0
## Quão rápido o personagem vira para onde está andando.
@export_range(1.0, 30.0) var turn_speed: float = 12.0
