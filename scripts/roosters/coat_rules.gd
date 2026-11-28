class_name CoatRules
extends Resource
## Regras de cor dos galos (res://data/coats/coat_rules.tres):
## - a lista de pelagens que podem ser sorteadas quando um galo nasce;
## - a cor de destaque de cada tier (crista e pontas da cauda), que mostra a raridade.

const PATH := "res://data/coats/coat_rules.tres"

## Pelagens possíveis. O sorteio usa o `weight` de cada uma.
@export var coats: Array[RoosterCoat] = []
## Cor de destaque por tier: posição 0 = Tier 1, ..., posição 4 = Tier 5.
@export var tier_accents: Array[Color] = []
## Brilho (emissão) do destaque por tier. 0 = sem brilho. Mesma ordem de `tier_accents`.
@export var tier_glow: Array[float] = []


static func load_default() -> CoatRules:
	return load(PATH) as CoatRules


## Sorteia uma pelagem pelo peso. Retorna o id (ou &"" se a lista estiver vazia).
func random_coat_id(rng: RandomNumberGenerator = null) -> StringName:
	var total := 0.0
	for coat in coats:
		total += maxf(coat.weight, 0.0)
	if total <= 0.0:
		return &""
	var roll := (rng.randf() if rng else randf()) * total
	for coat in coats:
		roll -= maxf(coat.weight, 0.0)
		if roll < 0.0:
			return coat.id
	return coats.back().id


func find_coat(coat_id: StringName) -> RoosterCoat:
	for coat in coats:
		if coat.id == coat_id:
			return coat
	return null


func accent_for_tier(tier: int) -> Color:
	if tier_accents.is_empty():
		return Color.RED
	return tier_accents[clampi(tier - 1, 0, tier_accents.size() - 1)]


func glow_for_tier(tier: int) -> float:
	if tier_glow.is_empty():
		return 0.0
	return tier_glow[clampi(tier - 1, 0, tier_glow.size() - 1)]
