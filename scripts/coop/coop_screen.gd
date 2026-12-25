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
	add_child(UiStyle.shade())
	var root_box := UiStyle.column(12)
	UiStyle.center(root_box)
	add_child(root_box)
	var top := UiStyle.panel(UiStyle.WOOD_800, UiStyle.BORDER_CREAM, 12)
	root_box.add_child(top)
	close_button = UiStyle.button("Fechar (Esc)", 0, 16)
	close_button.pressed.connect(close)
	top.add_child(UiStyle.header("Galinheiro", "Entrar aqui reinicia o progresso da arena", close_button, true))
	_slots_box = UiStyle.row(20, BoxContainer.ALIGNMENT_CENTER)
	root_box.add_child(_slots_box)
	var nest_card := UiStyle.card(UiStyle.WOOD_600, 10)
	root_box.add_child(nest_card)
	var nest := UiStyle.row(14)
	nest_card.add_child(nest)
	nest.add_child(UiStyle.icon("nest", 46))
	_nest_label = UiStyle.paragraph("", 15)
	_nest_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nest_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nest.add_child(_nest_label)
	egg_button = UiStyle.button("Pôr ovo", 200, 20)
	egg_button.pressed.connect(egg_action)
	nest.add_child(egg_button)
	_message = UiStyle.paragraph("", 16, UiStyle.GOLD, 900)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_box.add_child(_message)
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
	var panel := UiStyle.panel(UiStyle.WOOD_800, UiStyle.GOLD if active else UiStyle.WOOD_600, 16)
	panel.custom_minimum_size = Vector2(500, 0)
	var box := UiStyle.column(8)
	panel.add_child(box)
	if index >= list.size():
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		for label: Label in [UiStyle.eyebrow("Baia %d" % (index + 1), UiStyle.SOFT), UiStyle.label("Vazia", 26, UiStyle.SOFT),
				UiStyle.paragraph("Roube um galo no Bairro ou\nchoque um ovo no ninho.", 16, UiStyle.SOFT)]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(label)
		slot_buttons.append({})
		return panel
	var r: RoosterData = list[index]
	var now := _now()
	var head := UiStyle.row(14)
	box.add_child(head)
	head.add_child(UiStyle.framed(UiStyle.rooster_texture(r), 86, UiStyle.BORDER_CREAM))
	var names := UiStyle.column(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	names.add_child(UiStyle.eyebrow("Baia %d%s" % [index + 1, " • vai para a luta" if active else ""],
		UiStyle.GOLD if active else UiStyle.SOFT))
	names.add_child(UiStyle.label("%s %s" % [r.nickname, "★".repeat(r.stars)], 26))
	names.add_child(UiStyle.paragraph("%s • %s" % [r.species.display_name, r.origin_text()], 14, UiStyle.SOFT))
	var skills := ", ".join(PackedStringArray(r.abilities.map(func(a: AbilityData) -> String: return a.display_name)))
	names.add_child(UiStyle.paragraph(skills if skills != "" else "Sem habilidade", 14, UiStyle.BLUE, 300))
	for entry in [["Saciedade", r.satiety, UiStyle.GREEN], ["Cansaço", r.tiredness, UiStyle.ORANGE], ["Desgaste", r.wear, UiStyle.RED]]:
		box.add_child(_bar_row(entry[0], entry[1], entry[2]))
	var s := r.stats
	var stats := UiStyle.row(6)
	box.add_child(stats)
	for entry in [["%d" % roundi(s.health), "Vida"], ["%.0f" % s.strength, "Força"], ["%d%%" % roundi(s.accuracy), "Precisão"],
			["%.2f" % s.attack_speed, "Veloc."], ["%d%%" % roundi(r.performance(hunger_max_penalty) * 100.0), "Desemp."]]:
		var cell := UiStyle.card(UiStyle.WOOD_900, 4)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lines := UiStyle.column(0)
		cell.add_child(lines)
		for label: Label in [UiStyle.label(entry[0], 20), UiStyle.paragraph(entry[1], 12, UiStyle.SOFT)]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.autowrap_mode = TextServer.AUTOWRAP_OFF
			lines.add_child(label)
		stats.add_child(cell)
	var state := "Pronto" if r.can_fight() else "EXAUSTO"
	if r.is_resting(now):
		var left := r.rest_seconds_left(now)
		state = "Descansando %d:%02d" % [left / 60, left % 60]
	box.add_child(UiStyle.paragraph("%s  •  Crítico %d%%  •  Estamina %d" % [state, roundi(s.critical_chance), roundi(s.stamina)],
		13, UiStyle.GREEN if r.can_fight() else UiStyle.RED))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	var feed_name := rules.feed_item.display_name if rules and rules.feed_item else "Ração"
	var feed := UiStyle.button("Alimentar ×%d" % feed_count(), 228, 17)
	feed.tooltip_text = feed_name
	feed.disabled = feed_count() <= 0 or r.satiety >= 99.5
	feed.pressed.connect(feed_rooster.bind(r))
	var rest_b := UiStyle.button("Descansar", 228, 17)
	rest_b.disabled = r.tiredness <= 0.01 or r.is_resting(now)
	if r.is_resting(now):
		rest_b.text = "Descansando…"
	rest_b.pressed.connect(rest_rooster.bind(r))
	var heal := ItemCatalog.first_owned(_game_state, ItemData.Kind.HEAL)
	var heal_b := UiStyle.button("Vitamina ×%d" % (_game_state.item_count(heal.id) if heal else 0), 228, 17)
	heal_b.disabled = heal == null or r.tiredness <= 0.01 or _game_state.heal_uses_left <= 0
	heal_b.pressed.connect(heal_rooster.bind(r))
	var pick := UiStyle.button("Escolhido ✓" if active else "Levar para a luta", 228, 17)
	pick.disabled = active
	pick.pressed.connect(set_active.bind(index))
	for b in [feed, rest_b, heal_b, pick]:
		b.custom_minimum_size.y = 46
		grid.add_child(b)
	slot_buttons.append({"feed": feed, "rest": rest_b, "heal": heal_b, "pick": pick})
	return panel


func _bar_row(title: String, value: float, color: Color) -> Control:
	var row := UiStyle.row(10)
	var name_label := UiStyle.paragraph(title, 14)
	name_label.custom_minimum_size = Vector2(90, 0)
	row.add_child(name_label)
	var bar := ProgressBar.new()
	bar.max_value = 100
	bar.value = value
	bar.custom_minimum_size = Vector2(0, 12)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.add_theme_stylebox_override("fill", UiStyle.box(color, color, 0, 6, 0, 0))
	row.add_child(bar)
	var v := UiStyle.paragraph(str(roundi(value)), 14)
	v.custom_minimum_size = Vector2(34, 0)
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
	_show_hatched(chick)
	return chick


## Aviso "O ovo chocou!" com o retrato do filhote.
func _show_hatched(chick: RoosterData) -> void:
	var card := ModalCard.new()
	card.speaker = "O ovo chocou!"
	card.text = _message.text
	card.image = UiStyle.rooster_texture(chick)
	card.choices = [["Continuar", Callable()]]
	add_child(card)
	card.layer = 15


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
