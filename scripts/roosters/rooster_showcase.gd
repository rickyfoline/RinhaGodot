extends Node3D
## Vitrine da Fase 3: mostra as espécies lado a lado com os atributos lidos dos
## .tres e deixa aplicar status para ver o efeito e a expiração.
## Abra scenes/roosters/rooster_showcase.tscn e aperte F6.
##   1 = Fúria no Caipira   2 = Sangramento no Combatente   Espaço = limpar

@export var species_list: Array[RoosterSpecies] = []
@export var rage: StatusEffect
@export var bleed: StatusEffect
@export var spacing: float = 2.4

var roosters: Array[Rooster] = []
var _info: Label

const ROOSTER_SCENE := preload("res://scenes/roosters/rooster.tscn")


func _ready() -> void:
	var start_x := -spacing * (species_list.size() - 1) / 2.0
	for i in species_list.size():
		var rooster: Rooster = ROOSTER_SCENE.instantiate()
		rooster.species = species_list[i]
		rooster.position = Vector3(start_x + i * spacing, 0.0, 0.0)
		add_child(rooster)
		rooster.status.stats_changed.connect(func(_s: RoosterStats) -> void: _refresh())
		rooster.health_changed.connect(func(_c: float, _m: float) -> void: _refresh())
		roosters.append(rooster)
	_info = Label.new()
	_info.position = Vector2(24, 20)
	_info.add_theme_font_size_override("font_size", 20)
	_info.add_theme_color_override("font_color", Color("3b2a1a"))
	var layer := CanvasLayer.new()
	layer.add_child(_info)
	add_child(layer)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1:
			if roosters.size() > 0: roosters[0].status.apply_status(rage)
		KEY_2:
			if roosters.size() > 1: roosters[1].status.apply_status(bleed)
		KEY_SPACE:
			for rooster in roosters:
				rooster.status.clear_all()
				rooster.reset_for_match()


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	if _info == null:
		return
	var lines: PackedStringArray = ["1 = Fúria no 1º galo   2 = Sangramento no 2º   Espaço = limpar", ""]
	for rooster in roosters:
		var s := rooster.stats
		lines.append("%s (Tier %d)   Vida %d/%d   Força %d   Precisão %d   Vel. Ataque %.2f   Crítico %d   Miss %d   Estamina %d" % [
			rooster.display_name(), rooster.species.tier, int(rooster.current_health), int(s.health),
			int(s.strength), int(s.accuracy), s.attack_speed, int(s.critical_chance),
			int(s.miss_chance), int(s.stamina)])
	_info.text = "\n".join(lines)
