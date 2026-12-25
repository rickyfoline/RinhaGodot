class_name ItemCatalog
extends RefCounted
## Acha o ItemData pelo id guardado no Bolso. Cada item mora em res://data/items/<id>.tres.

const FOLDER := "res://data/items/"


static func get_item(id: StringName) -> ItemData:
	var path := FOLDER + String(id) + ".tres"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as ItemData


## Primeiro item do Bolso do tipo pedido (ou null). Usado para achar a cura e o item de luta.
static func first_owned(game_state: Node, kind: ItemData.Kind) -> ItemData:
	if game_state == null:
		return null
	var ids: Array = game_state.inventory.keys()
	ids.sort()
	for id in ids:
		var item := get_item(StringName(id))
		if item and item.kind == kind and game_state.item_count(item.id) > 0:
			return item
	return null


## Usa uma cura no galo: tira do Bolso, gasta 1 dos usos do intervalo e alivia o cansaço.
## Retorna o texto do que aconteceu ("" se não deu para usar).
static func use_heal(game_state: Node, rooster: RoosterData) -> String:
	if game_state == null or rooster == null:
		return ""
	if game_state.heal_uses_left <= 0:
		return "Já usou as 2 curas deste intervalo. Lute antes de usar outra."
	var item := first_owned(game_state, ItemData.Kind.HEAL)
	if item == null:
		return "Sem item de cura no Bolso. Compre na Loja Agro."
	if rooster.tiredness <= 0.01:
		return "%s não está cansado." % rooster.nickname
	game_state.remove_item(item.id)
	game_state.heal_uses_left -= 1
	var before := rooster.tiredness
	rooster.tiredness = maxf(rooster.tiredness - item.tiredness_relief, 0.0)
	return "%s: cansaço −%d (restam %d usos neste intervalo)." % [item.display_name, roundi(before - rooster.tiredness), game_state.heal_uses_left]


## Nome do ícone do item em res://art/ui/icons/.
static func icon_name(item: ItemData) -> String:
	return "corn" if item.id == &"feed_corn" else String(item.id)
