class_name RoosterData
extends Resource
## Um galo do jogador: espécie, apelido, atributos evoluídos, estrelas e saciedade.
## Mora em GameState.owned_roosters e vai para o save como dicionário.

## Mana extra no começo da luta por estrela (decisão G4).
const MANA_PER_STAR := 10.0
const MAX_STARS := 4

@export var species: RoosterSpecies
@export var nickname: String = ""
## Atributos atuais (começam iguais aos da espécie e evoluem).
@export var stats: RoosterStats
@export_range(0, 4) var stars: int = 0
## Fome: 100 = satisfeito, 0 = faminto.
@export_range(0.0, 100.0) var satiety: float = 100.0
## Cansaço: fadiga que baixa com descanso e comida no quintal (Fase 8).
@export_range(0.0, 100.0) var tiredness: float = 0.0
## Desgaste: fadiga permanente da carreira. Sobe a cada luta e nunca volta.
@export_range(0.0, 100.0) var wear: float = 0.0
## Status que ficam no galo entre lutas (ex.: lesão).
@export var permanent_effects: Array[StatusEffect] = []


## Cria um galo novo a partir de uma espécie.
static func create(from_species: RoosterSpecies, new_nickname := "") -> RoosterData:
	var rooster := RoosterData.new()
	rooster.species = from_species
	rooster.nickname = new_nickname if new_nickname != "" else from_species.display_name
	rooster.stats = from_species.base_stats.duplicate()
	return rooster


## Fadiga total (cansaço + desgaste), de 0 a 100.
func fatigue() -> float:
	return clampf(tiredness + wear, 0.0, 100.0)


## Pode lutar? Fadiga no máximo impede.
func can_fight(max_fatigue := 100.0) -> bool:
	return fatigue() < max_fatigue - 0.001


## Fecha a fadiga depois de uma luta: o que subiu vira cansaço e soma o desgaste fixo.
func apply_match_fatigue(fatigue_at_end: float, wear_gain: float) -> void:
	var gained := maxf(fatigue_at_end - fatigue(), 0.0)
	tiredness = clampf(tiredness + gained, 0.0, 100.0)
	wear = clampf(wear + wear_gain, 0.0, 100.0)
	tiredness = minf(tiredness, 100.0 - wear)


## Desempenho pela fome: 1.0 com o papo cheio, caindo até (1 - max_penalty) com o papo vazio.
func performance(max_penalty: float) -> float:
	return 1.0 - clampf(max_penalty, 0.0, 1.0) * (1.0 - satiety / 100.0)


## Atributos para a luta: a fome reduz Força e Velocidade de Ataque.
func fight_stats(max_penalty: float) -> RoosterStats:
	var result := stats.duplicate() as RoosterStats
	var factor := performance(max_penalty)
	result.strength *= factor
	result.attack_speed *= factor
	return result


## Come: soma saciedade (até 100). Retorna quanto subiu de verdade.
func feed(amount: float) -> float:
	var before := satiety
	satiety = clampf(satiety + amount, 0.0, 100.0)
	return satiety - before


## Descansa no galinheiro: tira cansaço (mais se estiver bem alimentado) e gasta saciedade.
## O desgaste não muda. Retorna quanto cansaço saiu.
func rest(base_recovery: float, satiety_cost: float) -> float:
	var before := tiredness
	var recovery := base_recovery * (0.5 + 0.5 * satiety / 100.0)
	tiredness = maxf(tiredness - recovery, 0.0)
	satiety = maxf(satiety - satiety_cost, 0.0)
	return before - tiredness


## Mana com que o galo começa a luta (estrelas × 10).
func starting_mana() -> float:
	return minf(stars * MANA_PER_STAR, stats.max_mana)


## Dicionário para o save. A espécie e os status vão pelo caminho do .tres.
func to_dict() -> Dictionary:
	var effects: Array[String] = []
	for effect in permanent_effects:
		effects.append(effect.resource_path)
	return {
		"species": species.resource_path,
		"nickname": nickname,
		"stats": stats.to_dict(),
		"stars": stars,
		"satiety": satiety,
		"tiredness": tiredness,
		"wear": wear,
		"permanent_effects": effects,
	}


static func from_dict(data: Dictionary) -> RoosterData:
	var species_res := load(String(data.get("species", ""))) as RoosterSpecies
	if species_res == null:
		push_error("Espécie do save não encontrada: %s" % data.get("species", ""))
		return null
	var rooster := RoosterData.create(species_res, String(data.get("nickname", "")))
	if data.has("stats"):
		rooster.stats = RoosterStats.from_dict(data["stats"])
	rooster.stars = clampi(int(data.get("stars", 0)), 0, MAX_STARS)
	rooster.satiety = clampf(float(data.get("satiety", 100.0)), 0.0, 100.0)
	rooster.tiredness = clampf(float(data.get("tiredness", 0.0)), 0.0, 100.0)
	rooster.wear = clampf(float(data.get("wear", 0.0)), 0.0, 100.0)
	for path in data.get("permanent_effects", []):
		var effect := load(String(path)) as StatusEffect
		if effect:
			rooster.permanent_effects.append(effect)
	return rooster
