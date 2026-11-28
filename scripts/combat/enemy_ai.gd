class_name EnemyAi
extends RefCounted
## Decide QUANDO o oponente usa a habilidade (recomendação do playtest: o oponente
## do protótipo usava assim que enchia a mana e o jogador nunca perdia).
##
## Regras do Esperto e do Mestre:
## - Guarda a mana quando está ganhando com folga (vida bem maior que a do jogador).
## - Usa para terminar: vida do jogador baixa.
## - Usa no desespero: a própria vida está baixa.
## - Usa no fim do round se ainda não usou e está perdendo.
## - Bicada Certeira: espera o golpe poder derrubar o jogador.
## - Esporada: prefere usar cedo (o sangramento rende mais com tempo de luta pela frente).

## Folga de vida (em %) para considerar que está ganhando e guardar a mana.
const WINNING_MARGIN := 0.2
## Vida do jogador (em %) abaixo da qual o oponente tenta terminar a luta.
const FINISH_THRESHOLD := 0.35
## Vida própria (em %) abaixo da qual usa por desespero.
const DESPERATE_THRESHOLD := 0.4
## Segundos finais do round em que usa se estiver perdendo.
const LATE_ROUND_TIME := 7.0

var level: OpponentProfile.AiLevel
var _wait := -1.0
var _rng := RandomNumberGenerator.new()


func _init(ai_level: OpponentProfile.AiLevel, seed_value := -1) -> void:
	level = ai_level
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()


## Zera a espera (começo de round).
func reset() -> void:
	_wait = -1.0


## Chamado todo frame pelo BattleManager. Retorna true quando quer usar agora.
func update(delta: float, me: Rooster, player: Rooster, ability: AbilityData, can_afford: bool, round_time_left: float) -> bool:
	if not can_afford:
		_wait = -1.0
		return false
	if _wait < 0.0:
		if not wants_to_use(me, player, ability, round_time_left):
			return false
		_wait = _reaction_time()
	_wait -= delta
	if _wait > 0.0:
		return false
	_wait = -1.0
	# Esperto às vezes "perde o momento": desiste desta vez e reavalia depois.
	if level == OpponentProfile.AiLevel.SMART and _rng.randf() < 0.2:
		return false
	return true


## A situação de agora pede a habilidade?
func wants_to_use(me: Rooster, player: Rooster, ability: AbilityData, round_time_left: float) -> bool:
	if level == OpponentProfile.AiLevel.HASTY:
		return true
	var my_pct := me.current_health / me.stats.health
	var player_pct := player.current_health / player.stats.health
	var winning := my_pct - player_pct >= WINNING_MARGIN
	var desperate := my_pct <= DESPERATE_THRESHOLD
	var losing_late := round_time_left <= LATE_ROUND_TIME and my_pct < player_pct
	match ability.kind:
		AbilityData.Kind.PRECISE_PECK:
			# Só vale se o golpe pode derrubar, ou no aperto.
			var expected := me.stats.strength * ability.damage_multiplier
			return player.current_health <= expected * 1.1 or desperate or losing_late
		AbilityData.Kind.BLEED:
			if player.status and player.status.has_status(&"bleed"):
				return false
			var total := ability.bleed_damage_per_second * ability.duration
			var early := player.current_health > total * 1.5 and round_time_left > ability.duration
			return (early and not winning) or desperate or losing_late \
				or player.current_health <= total
		AbilityData.Kind.RAGE:
			if me.status and me.status.has_status(&"rage"):
				return false
			return (not winning and player_pct <= 0.7) or player_pct <= FINISH_THRESHOLD \
				or desperate or losing_late
	return not winning


func _reaction_time() -> float:
	match level:
		OpponentProfile.AiLevel.HASTY:
			return _rng.randf_range(0.5, 2.0)
		OpponentProfile.AiLevel.SMART:
			return _rng.randf_range(0.8, 2.2)
	return _rng.randf_range(0.2, 0.6)
