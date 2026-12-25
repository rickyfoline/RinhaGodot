class_name OpponentProfile
extends Resource
## Um oponente da arena: qual galo, qual habilidade e quão esperto ele é.
## Cada oponente é um .tres em res://data/opponents/.

## Nível de esperteza da IA na hora de usar a habilidade.
enum AiLevel {
	HASTY,  ## Afobado: usa assim que tem mana (como no protótipo).
	SMART,  ## Esperto: guarda a mana quando está ganhando e usa na hora boa, mas demora a reagir e às vezes erra o momento.
	MASTER, ## Mestre: mesma lógica do Esperto, reage rápido e quase nunca erra.
}

@export var display_name: String = "Oponente"
## Prêmio cheio (vitória por nocaute). EconomyRules define a parte paga nos outros resultados.
@export var prize_money: int = 15
@export var species: RoosterSpecies
@export var ability: AbilityData
@export var ai_level: AiLevel = AiLevel.SMART
## Estrelas do galo oponente (+10 de mana inicial cada, igual ao jogador).
@export_range(0, 4) var stars: int = 0
## Multiplica os atributos da espécie (1.0 = igual; 1.1 = 10% mais forte).
@export_range(0.5, 2.0, 0.05) var stat_multiplier: float = 1.0


## Cria o RoosterData do oponente (atributos da espécie × multiplicador).
func build_rooster_data() -> RoosterData:
	var data := RoosterData.create(species, display_name)
	data.stars = stars
	if not is_equal_approx(stat_multiplier, 1.0):
		for attribute in [RoosterStats.AttributeType.HEALTH, RoosterStats.AttributeType.STRENGTH,
				RoosterStats.AttributeType.STAMINA]:
			data.stats.set_attribute(attribute, data.stats.get_attribute(attribute) * stat_multiplier)
	return data
