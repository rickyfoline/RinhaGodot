class_name RoosterStats
extends Resource
## Números de um galo (atributos do GDD). Usado pela espécie (atributos base)
## e pelo galo do jogador (atributos evoluídos).
## Passe o mouse em cima de um campo no Inspector para ver a explicação.

## Lista dos atributos que um status pode mexer.
enum AttributeType {
	HEALTH,          ## Vida máxima.
	STAMINA,         ## Estamina.
	STRENGTH,        ## Força.
	ACCURACY,        ## Precisão.
	ATTACK_SPEED,    ## Velocidade de ataque.
	CRITICAL_CHANCE, ## Chance de crítico.
	MISS_CHANCE,     ## Chance de errar.
	MANA_REGEN,      ## Mana por segundo.
}

## Nome do campo de cada atributo (para ler e escrever pelo enum).
const FIELD_NAMES := {
	AttributeType.HEALTH: &"health",
	AttributeType.STAMINA: &"stamina",
	AttributeType.STRENGTH: &"strength",
	AttributeType.ACCURACY: &"accuracy",
	AttributeType.ATTACK_SPEED: &"attack_speed",
	AttributeType.CRITICAL_CHANCE: &"critical_chance",
	AttributeType.MISS_CHANCE: &"miss_chance",
	AttributeType.MANA_REGEN: &"mana_regen",
}

## Valor máximo de cada atributo (usado pelo modificador Maximize).
const MAX_VALUES := {
	AttributeType.ACCURACY: 100.0,
	AttributeType.CRITICAL_CHANCE: 100.0,
	AttributeType.MISS_CHANCE: 100.0,
}

@export_group("Atributos")
## Vida máxima.
@export var health: float = 130.0
## Estamina: fôlego do galo (usada no treino e em eventos, pós-MVP no combate).
@export var stamina: float = 100.0
## Força: base do dano de cada bicada.
@export var strength: float = 14.0
## Precisão (0 a 100): chance de acerto antes de descontar o Miss.
@export_range(0.0, 100.0) var accuracy: float = 75.0
## Miss (0 a 100): descontado da Precisão.
@export_range(0.0, 100.0) var miss_chance: float = 8.0
## Velocidade de Ataque: ataques por segundo.
@export var attack_speed: float = 1.1
## Acerto Crítico (0 a 100): chance de um acerto ser crítico.
@export_range(0.0, 100.0) var critical_chance: float = 8.0

@export_group("Mana")
## Mana máxima.
@export var max_mana: float = 100.0
## Mana ganha por segundo (pouca: o grosso vem dos acertos, ver MatchRules).
@export var mana_regen: float = 6.0


func get_attribute(attribute: AttributeType) -> float:
	return float(get(FIELD_NAMES[attribute]))


func set_attribute(attribute: AttributeType, value: float) -> void:
	var max_value: float = MAX_VALUES.get(attribute, INF)
	set(FIELD_NAMES[attribute], clampf(value, 0.0, max_value))


## Maior valor que o atributo pode ter (INF = sem teto).
static func max_value_of(attribute: AttributeType) -> float:
	return MAX_VALUES.get(attribute, INF)


## Dicionário simples para o save.
func to_dict() -> Dictionary:
	var data := {"max_mana": max_mana}
	for attribute in FIELD_NAMES:
		data[String(FIELD_NAMES[attribute])] = get_attribute(attribute)
	return data


static func from_dict(data: Dictionary) -> RoosterStats:
	var stats := RoosterStats.new()
	for key in data:
		if key in stats:
			stats.set(key, float(data[key]))
	return stats
