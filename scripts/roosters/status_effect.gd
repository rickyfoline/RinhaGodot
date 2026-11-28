class_name StatusEffect
extends Resource
## Um status que muda um atributo do galo por um tempo (ou para sempre).
## Cada status é um .tres em res://data/status/.
##
## Modificadores:
## - INCREASE: soma uma porcentagem (value = 70 → +70%).
## - DECREASE: tira uma porcentagem (value = 30 → -30%).
## - MAXIMIZE: põe o atributo no máximo (ex.: Precisão 100).
## - NULLIFY: zera o atributo (ex.: Atordoado não ataca).

enum ModifierType { INCREASE, DECREASE, MAXIMIZE, NULLIFY }

## Identificador usado no código e no save (&"rage", &"bleed"...).
@export var id: StringName = &""
@export var display_name: String = "Status"
@export_multiline var description: String = ""
@export var icon: Texture2D
## Cor do ícone/texto acima do galo.
@export var color: Color = Color.WHITE

@export_group("Efeito")
## Atributo afetado.
@export var attribute: RoosterStats.AttributeType = RoosterStats.AttributeType.ATTACK_SPEED
@export var modifier: ModifierType = ModifierType.INCREASE
## Porcentagem usada por INCREASE e DECREASE.
@export var value: float = 0.0
## Dano por segundo (Sangramento). 0 = não causa dano.
@export var damage_per_second: float = 0.0

@export_group("Duração")
## Segundos até o status acabar sozinho.
@export var duration: float = 6.0
## Permanente: não expira (ex.: lesão, treino).
@export var is_permanent: bool = false
## false = só existe como dado no MVP e não tem efeito ainda.
@export var is_implemented: bool = true


## Aplica o modificador sobre um valor do atributo.
func modify(base_value: float) -> float:
	match modifier:
		ModifierType.INCREASE:
			return base_value * (1.0 + value / 100.0)
		ModifierType.DECREASE:
			return base_value * maxf(1.0 - value / 100.0, 0.0)
		ModifierType.MAXIMIZE:
			var top := RoosterStats.max_value_of(attribute)
			return top if is_finite(top) else base_value
		ModifierType.NULLIFY:
			return 0.0
	return base_value
