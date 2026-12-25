class_name CoopScreen
extends CanvasLayer
## Tela do Galinheiro: as baias (2 no começo) e o ninho.
## Em cada baia: saciedade, cansaço, desgaste, atributos, habilidades e os botões
## Alimentar, Descansar (prende o galo na baia por 10 min), Vitamina e "Levar para a luta".
## No ninho: com 2 galos, "Pôr ovo"; depois de chocar, o filhote ocupa uma baia livre.
## Entrar no galinheiro zera a arena (quem chama é o Hub).

signal closed

var rules: CoopRules
var hunger_max_penalty := 0.3

var _game_state: Node
var _slots_box: HBoxContainer
var _nest_label: Label
var _message: Label
var _tick := 0.0
var egg_button: Button
var close_button: Button
## Botões por baia (para testes e para atualizar): [{feed, rest, heal, pick}]
var slot_buttons: Array[Dictionary] = []


func _ready() -> void:
	layer = 10
	add_to_group("modal_screen")  # A pausa não abre por cima (o Esc aqui fecha a tela).
	_game_state = get_node_or_null("/root/GameState")
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := UiStyle.panel(Color("3b2616"), Color("c9a46a"), 20)
	UiStyle.center(panel)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title := UiStyle.label("Galinheiro", 34, Color("ffd35a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_slots_box = HBoxContainer.new()
	_slots_box.add_theme_constant_override("separation", 16)
	box.add_child(_slots_box)
	var nest := HBoxContainer.new()
	nest.alignment = BoxContainer.ALIGNMENT_CENTER
	nest.add_theme_constant_override("separation", 14)
	box.add_child(nest)
	_nest_label = UiStyle.label("", 20, Color("fff2c0"))
	nest.add_child(_nest_label)
	egg_button = UiStyle.button("Pôr ovo", 200, 20)
	egg_button.pressed.connect(egg_action)
	nest.add_child(egg_button)
	_message = UiStyle.label("", 18, Color("ffe9a0"))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(900, 0)
	box.add_child(_message)
	close_button = UiStyle.button("Fechar (Esc)", 200, 20)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(close)
	box.add_child(close_button)
	refresh()
	Tutorial.show_tip_once(&"coop", self)


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 1.0:  # Contagem do descanso e do ovo.
		_tick = 0.0
		refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _now() -> float:
	return _game_state.now() if _game_state else 0.0


func roosters() -> Array:
	return _game_state.owned_roosters if _game_state else []


## Galo da baia 0 (compatível com a tela antiga de 1 baia).
func rooster() -> RoosterData:
	var list := roosters()
	return list[0] if not list.is_empty() else null


func feed_count() -> int:
	if _game_state == null or rules == null or rules.feed_item == null:
		return 0
	return _game_state.item_count(rules.feed_item.id)


# --- Montagem das baias ---------------------------------------------------------

func refresh() -> void:
	if _game_state == null:
		return
	for child in _slots_box.get_children():
		_slots_box.remove_child(child)
		child.queue_free()
	slot_buttons.clear()
	for i in _game_state.coop_slots:
		_slots_box.add_child(_slot_panel(i))
	_refresh_nest()


func _slot_panel(index: int) -> Control:
	var list := roosters()
	var active: bool = index == _game_state.active_index and index < list.size()
	var panel := UiStyle.panel(Color("2a1a0e"), Color("ffd35a") if active else Color("6b4a2c"), 14)
	panel.custom_minimum_size = Vector2(440, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	if index >= list.size():
		box.add_child(UiStyle.label("Baia %d: vazia" % (index + 1), 22, Color(1, 1, 1, 0.6)))
		box.add_child(UiStyle.label("Roube um galo no Bairro ou\nchoque um ovo no ninho.", 18, Color(1, 1, 1, 0.5)))
		slot_buttons.append({})
		return panel
	var r: RoosterData = list[index]
	var now := _now()
	var header := "Baia %d: %s (%s, %s) %s" % [index + 1, r.nickname, r.species.display_name, r.origin_text(),
		"★".repeat(r.stars) if r.stars > 0 else ""]
	box.add_child(UiStyle.label(header, 20, Color("fff2c0")))
	var skills := ", ".join(PackedStringArray(r.abilities.map(func(a: AbilityData) -> String: return a.display_name)))
	box.add_child(UiStyle.label("Habilidades: %s" % (skills if skills != "" else "nenhuma"), 17, Color("9fd3ff")))
	for entry in [["Saciedade", r.satiety, Color("6cc24a")], ["Cansaço", r.tiredness, Color("f0a030")], ["Desgaste", r.wear, Color("b0503a")]]:
		box.add_child(_bar_row(entry[0], entry[1], entry[2]))
	var s := r.stats
	var state := "pronto" if r.can_fight() else "EXAUSTO"
	if r.is_resting(now):
		var left := r.rest_seconds_left(now)
		state = "descansando %d:%02d" % [left / 60, left % 60]
	box.add_child(UiStyle.label("Vida %d • Força %.1f • Precisão %d%% • Vel. %.2f\nCrítico %d%% • Estamina %d • Desempenho %d%% • %s" % [
		roundi(s.health), s.strength, roundi(s.accuracy), s.attack_speed, roundi(s.critical_chance), roundi(s.stamina),
		roundi(r.performance(hunger_max_penalty) * 100.0), state], 16))
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	var feed_name := rules.feed_item.display_name if rules and rules.feed_item else "Ração"
	var feed := UiStyle.button("Alimentar (%s ×%d)" % [feed_name, feed_count()], 210, 16)
	feed.disabled = feed_count() <= 0 or r.satiety >= 99.5
	feed.pressed.connect(feed_rooster.bind(r))
	var rest_b := UiStyle.button("Descansar", 210, 16)
	rest_b.disabled = r.tiredness <= 0.01 or r.is_resting(now)
	if r.is_resting(now):
		rest_b.text = "Descansando…"
	rest_b.pressed.connect(rest_rooster.bind(r))
	var heal := ItemCatalog.first_owned(_game_state, ItemData.Kind.HEAL)
	var heal_b := UiStyle.button("%s ×%d" % [heal.display_name if heal else "Vitamina", _game_state.item_count(heal.id) if heal else 0], 210, 16)
	heal_b.disabled = heal == null or r.tiredness <= 0.01 or _game_state.heal_uses_left <= 0
	heal_b.pressed.connect(heal_rooster.bind(r))
	var pick := UiStyle.button("Vai para a luta ✓" if active else "Levar para a luta", 210, 16)
	pick.disabled = active
	pick.pressed.connect(set_active.bind(index))
	for b in [feed, rest_b, heal_b, pick]:
		grid.add_child(b)
	slot_buttons.append({"feed": feed, "rest": rest_b, "heal": heal_b, "pick": pick})
	return panel


func _bar_row(title: String, value: float, color: Color) -> Control:
	var row := HBoxContainer.new()
	var name_label := UiStyle.label(title, 17)
	name_label.custom_minimum_size = Vector2(100, 0)
	row.add_child(name_label)
	var bar := ProgressBar.new()
	bar.max_value = 100
	bar.value = value
	bar.custom_minimum_size = Vector2(250, 18)
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(5)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.45)
	back.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	row.add_child(bar)
	var v := UiStyle.label(str(roundi(value)), 17)
	v.custom_minimum_size = Vector2(40, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	return row


func _refresh_nest() -> void:
	var egg: Dictionary = _game_state.egg
	var now := _now()
	if egg.is_empty():
		_nest_label.text = "Ninho vazio. Com 2 galos, dá para pôr um ovo (cada pai gasta %d de saciedade)." % roundi(rules.egg_satiety_cost if rules else 20.0)
		egg_button.text = "Pôr ovo"
		egg_button.disabled = not can_lay_egg()
	elif now < float(egg.get("ready_at", 0.0)):
		var left := ceili(float(egg["ready_at"]) - now)
		_nest_label.text = "Ovo chocando: falta %d:%02d" % [left / 60, left % 60]
		egg_button.text = "Chocando…"
		egg_button.disabled = true
	else:
		_nest_label.text = "O ovo chocou! Precisa de uma baia livre para o pintinho." if not _game_state.has_free_slot() else "O ovo chocou!"
		egg_button.text = "Pegar pintinho"
		egg_button.disabled = not _game_state.has_free_slot()


# --- Ações ------------------------------------------------------------------------

func feed_rooster(r: RoosterData) -> void:
	if r == null or rules == null or rules.feed_item == null:
		return
	if r.satiety >= 99.5:
		_message.text = "%s está de papo cheio." % r.nickname
	elif not _game_state.remove_item(rules.feed_item.id):
		_message.text = "Sem %s no Bolso. Compre na Loja Agro." % rules.feed_item.display_name
		Sounds.play(&"error")
	else:
		var gained := r.feed(rules.feed_item.satiety_gain)
		_message.text = "%s comeu: saciedade +%d." % [r.nickname, roundi(gained)]
	refresh()


## Descansa: tira cansaço agora e prende o galo na baia por 10 minutos.
func rest_rooster(r: RoosterData) -> void:
	if r == null or rules == null:
		return
	if r.is_resting(_now()):
		_message.text = "%s ainda está descansando." % r.nickname
		return
	var recovered := r.rest(rules.rest_recovery, rules.rest_satiety_cost)
	r.rest_until = _now() + rules.rest_cooldown
	_message.text = "%s descansou: cansaço −%d, saciedade −%d. Fica na baia por %d min." % [r.nickname,
		roundi(recovered), roundi(rules.rest_satiety_cost), roundi(rules.rest_cooldown / 60.0)]
	refresh()


func heal_rooster(r: RoosterData) -> void:
	_message.text = ItemCatalog.use_heal(_game_state, r)
	refresh()


func set_active(index: int) -> void:
	if index < roosters().size():
		_game_state.active_index = index
		_message.text = "%s vai para a luta." % roosters()[index].nickname
	refresh()


func can_lay_egg() -> bool:
	if _game_state == null or not _game_state.egg.is_empty() or roosters().size() < 2:
		return false
	var cost := rules.egg_satiety_cost if rules else 20.0
	return roosters()[0].satiety >= cost and roosters()[1].satiety >= cost


## Botão do ninho: pôr ovo ou pegar o pintinho.
func egg_action() -> void:
	if _game_state.egg.is_empty():
		lay_egg()
	else:
		hatch_egg()


func lay_egg() -> bool:
	if not can_lay_egg():
		_message.text = "Para pôr um ovo: 2 galos nas baias, cada um com saciedade %d ou mais, e ninho vazio." % roundi(rules.egg_satiety_cost if rules else 20.0)
		return false
	var a: RoosterData = roosters()[0]
	var b: RoosterData = roosters()[1]
	var cost := rules.egg_satiety_cost if rules else 20.0
	a.satiety -= cost
	b.satiety -= cost
	var chick := RoosterData.breed(a, b)
	_game_state.egg = {"ready_at": _now() + (rules.egg_hatch_time if rules else 600.0), "rooster": chick.to_dict()}
	_message.text = "%s e %s fizeram um ovo! Choca em %d min." % [a.nickname, b.nickname, roundi((rules.egg_hatch_time if rules else 600.0) / 60.0)]
	refresh()
	return true


func hatch_egg() -> RoosterData:
	var egg: Dictionary = _game_state.egg
	if egg.is_empty() or _now() < float(egg.get("ready_at", 0.0)):
		return null
	if not _game_state.has_free_slot():
		_message.text = "Sem baia livre. Venda um galo no Mercado Negro para abrir espaço."
		Sounds.play(&"error")
		return null
	var chick := RoosterData.from_dict(egg["rooster"])
	_game_state.add_rooster(chick)
	_game_state.egg = {}
	Sounds.play(&"victory", -6.0)
	_message.text = "Nasceu %s! Galo criado vale mais no Mercado Negro." % chick.nickname
	refresh()
	return chick


func message_text() -> String:
	return _message.text


# Compatibilidade com o código/testes da tela de 1 baia (agem no galo da baia 1).
func feed() -> void:
	feed_rooster(rooster())


func rest() -> void:
	rest_rooster(rooster())


func use_heal() -> void:
	heal_rooster(rooster())


func close() -> void:
	closed.emit()
	queue_free()
