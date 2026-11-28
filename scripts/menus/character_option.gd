class_name CharacterOption
extends Resource
## Um personagem que dá para escolher no começo do jogo (Fase 1).
## A tela de escolha mostra um card por arquivo em res://data/characters/*.tres.

@export var id: StringName = &""
@export var display_name: String = "Personagem"
## Frase curta do card.
@export var tagline: String = ""
## Texto da intro, mostrado depois de escolher.
@export_multiline var intro_text: String = ""
## Valor de GameState.CharacterType (1 = Herdeiro, 2 = Zé Ninguém).
@export var character_type: int = 1
@export var look: CharacterLook
@export var starting_money: int = 0
@export var starting_reputation: int = 0
## Galo inicial (vazio = começa sem galo e precisa roubar um).
@export var starter_species: RoosterSpecies
@export var starter_nickname: String = ""
## Rações no Bolso no começo.
@export var starting_feed: int = 3
## Ordem do card na tela (menor primeiro).
@export var order: int = 0


## Lista de opções em res://data/characters/ (cada .tres que for CharacterOption).
static func all_options() -> Array[CharacterOption]:
	var result: Array[CharacterOption] = []
	var dir := DirAccess.open("res://data/characters/")
	if dir == null:
		return result
	for file in dir.get_files():
		var name := file.trim_suffix(".remap")
		if not name.ends_with(".tres"):
			continue
		var res := load("res://data/characters/" + name)
		if res is CharacterOption:
			result.append(res)
	result.sort_custom(func(a: CharacterOption, b: CharacterOption) -> bool: return a.order < b.order)
	return result
