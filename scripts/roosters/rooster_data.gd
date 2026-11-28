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
## Habilidades do galo (1 ou 2), usadas na luta com as teclas 1 e 2.
@export var abilities: Array[AbilityData] = []

## De onde o galo veio. Muda o preço de venda.
enum Origin { STARTER, STOLEN, BRED, OPPONENT }
@export var origin: Origin = Origin.STARTER
## Pelagem (cor do corpo), id de um .tres de res://data/coats/. Vazio = cores da espécie.
@export var coat_id: StringName = &""
## Hora (Unix, segundos) em que o descanso termina. Até lá o galo não descansa de novo nem sai da baia.
@export var rest_until: float = 0.0

## Habilidades que podem ser sorteadas.
const ABILITY_POOL := [
	"res://data/abilities/precise_peck.tres",
	"res://data/abilities/spur_slash.tres",
	"res://data/abilities/rage.tres",
]
## Atributos que variam de galo para galo (o resto vem igual da espécie).
const RANDOM_FIELDS := ["health", "stamina", "strength", "accuracy", "attack_speed", "critical_chance", "miss_chance"]
## Variação sorteada em volta da espécie (0,15 = de −15% a +15%).
const STAT_SPREAD := 0.15
## Chance de nascer com 2 habilidades.
const TWO_ABILITIES_CHANCE := 0.35
const NAMES := ["Pintado", "Brasa", "Tição", "Faísca", "Zarolho", "Canela", "Trovão", "Bicudo",
	"Malhado", "Esporão", "Pimenta", "Garoto", "Cacique", "Tufão", "Ligeiro", "Caboclo"]


## Cria um galo novo a partir de uma espécie.
static func create(from_species: RoosterSpecies, new_nickname := "") -> RoosterData:
	var rooster := RoosterData.new()
	rooster.species = from_species
	rooster.nickname = new_nickname if new_nickname != "" else from_species.display_name
	rooster.stats = from_species.base_stats.duplicate()
	return rooster


## Galo com atributos sorteados em volta da espécie e 1 ou 2 habilidades sorteadas.
static func create_random(from_species: RoosterSpecies, new_nickname := "", rng: RandomNumberGenerator = null,
		new_origin := Origin.STARTER) -> RoosterData:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var rooster := create(from_species, new_nickname if new_nickname != "" else random_name(rng))
	rooster.origin = new_origin
	for field in RANDOM_FIELDS:
		var base: float = from_species.base_stats.get(field)
		rooster.stats.set(field, _clamp_field(field, base * rng.randf_range(1.0 - STAT_SPREAD, 1.0 + STAT_SPREAD)))
	rooster.abilities = random_abilities(rng, [])
	rooster.coat_id = random_coat(rng)
	return rooster


## Sorteia uma pelagem (pesos em data/coats/coat_rules.tres).
static func random_coat(rng: RandomNumberGenerator) -> StringName:
	var coat_rules := CoatRules.load_default()
	return coat_rules.random_coat_id(rng) if coat_rules else &""


static func random_name(rng: RandomNumberGenerator) -> String:
	return NAMES[rng.randi() % NAMES.size()]


## Sorteia 1 ou 2 habilidades. preferred = habilidades dos pais (mais chance de vir delas).
static func random_abilities(rng: RandomNumberGenerator, preferred: Array) -> Array[AbilityData]:
	var count := 2 if rng.randf() < TWO_ABILITIES_CHANCE else 1
	var result: Array[AbilityData] = []
	var guard := 0
	while result.size() < count and guard < 30:
		guard += 1
		var pick: AbilityData
		if not preferred.is_empty() and rng.randf() < 0.85:
			pick = preferred[rng.randi() % preferred.size()]
		else:
			pick = load(ABILITY_POOL[rng.randi() % ABILITY_POOL.size()])
		if not result.has(pick):
			result.append(pick)
	return result


## Filhote de dois galos (o ovo do galinheiro): atributos na média dos pais com variação,
## espécie de um dos pais e habilidades puxadas dos pais (às vezes uma nova).
static func breed(a: RoosterData, b: RoosterData, rng: RandomNumberGenerator = null) -> RoosterData:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var parent_species := a.species if rng.randf() < 0.5 else b.species
	var child := create(parent_species, random_name(rng))
	child.origin = Origin.BRED
	for field in RANDOM_FIELDS:
		var mid: float = (float(a.stats.get(field)) + float(b.stats.get(field))) * 0.5
		child.stats.set(field, _clamp_field(field, mid * rng.randf_range(0.92, 1.12)))
	var pool: Array = []
	for ability in a.abilities + b.abilities:
		if not pool.has(ability):
			pool.append(ability)
	child.abilities = random_abilities(rng, pool)
	# Pelagem: puxa de um dos pais (45% cada) ou vem uma nova (10%).
	var coat_roll := rng.randf()
	child.coat_id = a.coat_id if coat_roll < 0.45 else (b.coat_id if coat_roll < 0.9 else random_coat(rng))
	return child


static func _clamp_field(field: String, value: float) -> float:
	if field in ["accuracy", "critical_chance", "miss_chance"]:
		return clampf(value, 0.0, 100.0)
	return maxf(value, 0.01)


## Qualidade de 0 a 1: como os atributos estão em relação à espécie (−15% = 0, +15% = 1),
## com um bônus por ter 2 habilidades.
func quality() -> float:
	var total := 0.0
	var count := 0
	for field in ["health", "stamina", "strength", "accuracy", "attack_speed", "critical_chance"]:
		var base: float = species.base_stats.get(field)
		if base <= 0.0:
			continue
		total += float(stats.get(field)) / base
		count += 1
	var ratio := total / maxf(count, 1)
	var q := clampf((ratio - (1.0 - STAT_SPREAD)) / (2.0 * STAT_SPREAD), 0.0, 1.0)
	if abilities.size() >= 2:
		q = minf(q + 0.15, 1.0)
	return q


## Preço no Mercado Negro: roubado vale pouco, criado (do ovo) vale mais.
func sell_price() -> int:
	var q := quality()
	match origin:
		Origin.STOLEN:
			return 5 + roundi(5.0 * q)
		Origin.BRED:
			return 25 + roundi(15.0 * q)
	return 10 + roundi(5.0 * q)


func origin_text() -> String:
	return ["inicial", "roubado", "criado", "rival"][origin]


## Ainda descansando? (bloqueado na baia)
func is_resting(now: float) -> bool:
	return now < rest_until


func rest_seconds_left(now: float) -> int:
	return maxi(ceili(rest_until - now), 0)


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
		"abilities": abilities.map(func(a: AbilityData) -> String: return a.resource_path),
		"origin": int(origin),
		"coat_id": String(coat_id),
		"rest_until": rest_until,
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
	for path in data.get("abilities", []):
		var ability := load(String(path)) as AbilityData
		if ability:
			rooster.abilities.append(ability)
	rooster.origin = clampi(int(data.get("origin", Origin.STARTER)), 0, Origin.size() - 1) as Origin
	rooster.rest_until = float(data.get("rest_until", 0.0))
	if data.has("coat_id"):
		rooster.coat_id = StringName(String(data["coat_id"]))
	else:
		# Save antigo, de antes das pelagens: sorteia uma agora.
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		rooster.coat_id = random_coat(rng)
	return rooster
