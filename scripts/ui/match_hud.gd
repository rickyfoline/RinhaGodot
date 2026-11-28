class_name MatchHud
extends CanvasLayer
## HUD da luta: nomes, vida, mana, placar de rounds, tempo, botão da habilidade,
## tela de escolha da habilidade e mensagens grandes (ROUND 1, LUTEM!, resultado).
## Os nós básicos ficam em ui/match_hud.tscn; os das Etapas 4 e 5 são criados aqui no código
## (procure por "_build_" abaixo para ver cada um).

## O jogador clicou no botão da habilidade (a tecla Espaço é tratada no BattleManager).
## Botão de habilidade clicado (slot 0 = tecla 1, slot 1 = tecla 2).
signal ability_pressed(slot: int)
## O jogador escolheu uma habilidade na tela inicial (índice na lista).
signal ability_chosen(index: int)
## Botões da tela de resultado.
signal next_match_pressed
signal back_to_coop_pressed
signal go_to_world_pressed
## Botão "Usar Vitamina" na tela de resultado.
signal heal_item_pressed
## Clique no texto do item de luta (o mesmo que a tecla F).
signal item_pressed
## Janela de aposta (Fase 5).
signal bet_confirmed(amount: int)
signal bet_cancelled

const RESULT_TEXT := {
	BattleManager.MatchResult.WIN_KNOCKOUT: ["VITÓRIA POR NOCAUTE!", "Você leva o montante inteiro da aposta."],
	BattleManager.MatchResult.WIN_POINTS: ["VITÓRIA POR PONTOS", "Venceu no saldo de vida: leva 75% do montante."],
	BattleManager.MatchResult.LOSS_PARTIAL: ["DERROTA PARCIAL", "Seu galo terminou de pé: você ainda recebe 10%."],
	BattleManager.MatchResult.LOSS_TOTAL: ["DERROTA TOTAL", "Seu galo foi nocauteado: perdeu a aposta."],
}

const PLAYER_COLOR := Color(0.36, 0.78, 0.36)
const ENEMY_COLOR := Color(0.93, 0.36, 0.3)
const MANA_COLOR := Color(0.3, 0.6, 1.0)
const MANA_FULL_COLOR := Color(0.55, 0.85, 1.0)
const FATIGUE_COLOR := Color(0.85, 0.55, 0.2)
const FATIGUE_HIGH_COLOR := Color(0.95, 0.25, 0.2)

@onready var player_name: Label = %PlayerName
@onready var player_bar: ProgressBar = %PlayerHealthBar
@onready var player_text: Label = %PlayerHealthText
@onready var enemy_name: Label = %EnemyName
@onready var enemy_bar: ProgressBar = %EnemyHealthBar
@onready var enemy_text: Label = %EnemyHealthText
@onready var result_label: Label = %ResultLabel
@onready var hint_label: Label = %HintLabel

var player_mana_bar: ProgressBar
var enemy_mana_bar: ProgressBar
var player_fatigue_bar: ProgressBar
var enemy_fatigue_bar: ProgressBar
var player_wins_label: Label
var enemy_wins_label: Label
var round_label: Label
var timer_label: Label
var ability_button: Button
## Segunda habilidade do galo (tecla 2). Escondido se o galo só tem uma.
var ability_button_2: Button
var _ability_count := 1
var _ability_pulse_2: Tween
var picker: PanelContainer
var _ability_pulse: Tween
var _message_tween: Tween


func _ready() -> void:
	_style_bar(player_bar, PLAYER_COLOR)
	_style_bar(enemy_bar, ENEMY_COLOR)
	for label in [player_name, enemy_name]:
		_style_label(label, 30)
	for label in [player_text, enemy_text, hint_label]:
		_style_label(label, 20)
	_style_label(result_label, 84)
	hint_label.text = "1 / 2: habilidades   •   F: item   •   Esc: pausa"
	player_mana_bar = _build_mana_bar(player_bar)
	enemy_mana_bar = _build_mana_bar(enemy_bar)
	enemy_mana_bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	player_fatigue_bar = _build_fatigue_bar(player_mana_bar)
	enemy_fatigue_bar = _build_fatigue_bar(enemy_mana_bar)
	enemy_fatigue_bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	player_wins_label = _build_wins_label(player_name, HORIZONTAL_ALIGNMENT_LEFT)
	enemy_wins_label = _build_wins_label(enemy_name, HORIZONTAL_ALIGNMENT_RIGHT)
	_build_round_info()
	_build_ability_button()


## Chamado pelo BattleManager no começo da luta.
func setup(player: Rooster, enemy: Rooster) -> void:
	_bind(player, player_name, player_bar, player_text, player_mana_bar)
	_bind(enemy, enemy_name, enemy_bar, enemy_text, enemy_mana_bar)
	_bind_fatigue(player, player_fatigue_bar)
	_bind_fatigue(enemy, enemy_fatigue_bar)
	result_label.hide()
	set_wins(0, 0, 2)


# --- Placar, tempo, mensagens ---------------------------------------------------

func set_wins(player_wins: int, enemy_wins: int, to_win: int) -> void:
	player_wins_label.text = _pips(player_wins, to_win)
	enemy_wins_label.text = _pips(enemy_wins, to_win)


func set_round(number: int) -> void:
	round_label.text = "ROUND %d" % number


func set_time(seconds: float) -> void:
	timer_label.text = str(ceili(maxf(seconds, 0.0)))
	timer_label.add_theme_color_override("font_color", Color(1, 0.4, 0.35) if seconds <= 5.0 else Color.WHITE)


## Mensagem grande que aparece e some sozinha (ROUND 1, LUTEM!, resultado do round...).
func flash_message(text: String, color: Color, duration := 1.0) -> void:
	show_result(text, color)
	_message_tween = create_tween()
	_message_tween.tween_interval(duration)
	_message_tween.tween_callback(result_label.hide)


## Mensagem grande que fica na tela (resultado final).
func show_result(text: String, color: Color) -> void:
	if _message_tween and _message_tween.is_valid():
		_message_tween.kill()
	result_label.text = text
	result_label.add_theme_color_override("font_color", color)
	result_label.show()
	result_label.pivot_offset = result_label.size / 2.0
	result_label.scale = Vector2.ONE * 0.3
	var t := create_tween()
	t.tween_property(result_label, "scale", Vector2.ONE * 1.15, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(result_label, "scale", Vector2.ONE, 0.1)


# --- Habilidade -----------------------------------------------------------------

func set_ability(ability: AbilityData) -> void:
	set_abilities([ability])


## Mostra 1 ou 2 botões com as habilidades do galo (teclas 1 e 2).
func set_abilities(abilities: Array) -> void:
	_ability_count = clampi(abilities.size(), 1, 2)
	for slot in 2:
		var button := ability_button if slot == 0 else ability_button_2
		if slot >= abilities.size():
			button.hide()
			continue
		var ability: AbilityData = abilities[slot]
		button.text = "%d  •  %s  (%d)" % [slot + 1, ability.display_name, roundi(ability.mana_cost)]
		button.add_theme_color_override("font_color", ability.color)
		button.add_theme_color_override("font_hover_color", ability.color)
		button.add_theme_color_override("font_disabled_color", ability.color.darkened(0.55))
		if _ability_count == 2:
			button.offset_left = -330.0 if slot == 0 else 10.0
			button.offset_right = -10.0 if slot == 0 else 330.0
		else:
			button.offset_left = -200.0
			button.offset_right = 200.0
		button.show()


## Liga/desliga o botão da habilidade. Ligado = mana para o custo, o botão pulsa.
func set_ability_ready(is_ready: bool, slot := 0) -> void:
	var button := ability_button if slot == 0 else ability_button_2
	if button.disabled == (not is_ready):
		return
	button.disabled = not is_ready
	var pulse := _ability_pulse if slot == 0 else _ability_pulse_2
	if pulse and pulse.is_valid():
		pulse.kill()
	button.pivot_offset = button.size / 2.0
	button.scale = Vector2.ONE
	if is_ready:
		pulse = create_tween().set_loops()
		pulse.tween_property(button, "scale", Vector2.ONE * 1.06, 0.35)
		pulse.tween_property(button, "scale", Vector2.ONE, 0.35)
	if slot == 0:
		_ability_pulse = pulse
	else:
		_ability_pulse_2 = pulse


func _show_ability_buttons(show: bool) -> void:
	ability_button.visible = show
	ability_button_2.visible = show and _ability_count == 2


## Tela inicial: escolher 1 das habilidades (teclas 1, 2, 3 ou clique).
func show_ability_picker(abilities: Array[AbilityData], highlighted: int) -> void:
	hide_ability_picker()
	picker = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.08, 0.08, 0.88)
	style.set_corner_radius_all(16)
	style.set_content_margin_all(24)
	picker.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	picker.add_child(box)
	var title := Label.new()
	title.text = "Escolha a habilidade desta luta"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 34)
	box.add_child(title)
	for i in abilities.size():
		var a := abilities[i]
		var b := Button.new()
		b.text = "%d  •  %s  (custo %d de mana)\n%s" % [i + 1, a.display_name, roundi(a.mana_cost), a.description]
		b.custom_minimum_size = Vector2(680, 78)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_color_override("font_color", a.color)
		b.add_theme_color_override("font_hover_color", a.color.lightened(0.3))
		b.add_theme_color_override("font_focus_color", a.color.lightened(0.3))
		b.pressed.connect(func() -> void: ability_chosen.emit(i))
		box.add_child(b)
		if i == highlighted:
			b.call_deferred("grab_focus")
	var tip := Label.new()
	tip.text = "Teclas 1, 2, 3 ou clique"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(tip, 18)
	box.add_child(tip)
	add_child(picker)
	picker.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_show_ability_buttons(false)


func hide_ability_picker() -> void:
	if picker:
		picker.queue_free()
		picker = null
	_show_ability_buttons(true)


# --- Montagem dos elementos novos ----------------------------------------------

func _build_mana_bar(health_bar: ProgressBar) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 14)
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.value = 0.0
	_style_bar(bar, MANA_COLOR)
	var panel := health_bar.get_parent()
	panel.add_child(bar)
	panel.move_child(bar, health_bar.get_index() + 1)
	return bar


func _build_wins_label(name_label: Label, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.horizontal_alignment = align
	_style_label(label, 24)
	label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	var panel := name_label.get_parent()
	panel.add_child(label)
	panel.move_child(label, name_label.get_index() + 1)
	return label


func _build_round_info() -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(200, 0)
	round_label = Label.new()
	round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(round_label, 24)
	timer_label = Label.new()
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(timer_label, 52)
	box.add_child(round_label)
	box.add_child(timer_label)
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 14)
	set_round(1)
	set_time(30)


func _build_ability_button() -> void:
	ability_button = _make_ability_button(0)
	ability_button_2 = _make_ability_button(1)
	ability_button_2.hide()


func _make_ability_button(slot: int) -> Button:
	var button := Button.new()
	button.name = "Ability%d" % (slot + 1)
	button.custom_minimum_size = Vector2(320, 58)
	button.add_theme_font_size_override("font_size", 22)
	button.focus_mode = Control.FOCUS_NONE
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.12, 0.2, 0.4, 0.95)
	normal.set_corner_radius_all(14)
	normal.set_border_width_all(4)
	normal.border_color = MANA_FULL_COLOR
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.15, 0.15, 0.18, 0.7)
	disabled.border_color = Color(0.3, 0.3, 0.35)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", normal)
	button.add_theme_stylebox_override("disabled", disabled)
	button.disabled = true
	button.pressed.connect(func() -> void: ability_pressed.emit(slot))
	add_child(button)
	button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	button.offset_left = -200.0
	button.offset_right = 200.0
	button.offset_top = -110.0
	button.offset_bottom = -54.0
	return button


func _bind(rooster: Rooster, name_label: Label, bar: ProgressBar, text: Label, mana_bar: ProgressBar) -> void:
	name_label.text = rooster.display_name()
	bar.max_value = rooster.stats.health
	bar.value = rooster.current_health
	text.text = "%d / %d" % [ceili(rooster.current_health), rooster.stats.health]
	rooster.health_changed.connect(func(current: float, maximum: float) -> void:
		create_tween().tween_property(bar, "value", current, 0.2)
		text.text = "%d / %d" % [ceili(current), maximum])
	mana_bar.max_value = rooster.stats.max_mana
	mana_bar.value = rooster.current_mana
	var fill := mana_bar.get_theme_stylebox("fill") as StyleBoxFlat
	rooster.mana_changed.connect(func(current: float, maximum: float) -> void:
		mana_bar.value = current
		fill.bg_color = MANA_FULL_COLOR if current >= maximum else MANA_COLOR)


func _pips(wins: int, to_win: int) -> String:
	var s := ""
	for i in to_win:
		s += "● " if i < wins else "○ "
	return s.strip_edges()


func _style_bar(bar: ProgressBar, color: Color) -> void:
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(8)
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.12, 0.1, 0.1, 0.75)
	background.set_corner_radius_all(8)
	background.set_border_width_all(3)
	background.border_color = Color(0.12, 0.1, 0.1)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", background)


func _style_label(label: Label, size: int) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.05))
	label.add_theme_constant_override("outline_size", maxi(4, size / 5))


# --- Tela de resultado (Fase 4) ---------------------------------------------------

var result_panel: PanelContainer


## Painel final: tipo de vitória/derrota, placar, aposta e os dois botões.
func show_result_screen(match_result: BattleManager.MatchResult, player_wins: int, enemy_wins: int,
		bet: int, payout: int, reputation_change := 0, extra := "", in_arena := false,
		arena_completed := false, can_fight_again := true, heal_text := "") -> void:
	var won := match_result <= BattleManager.MatchResult.WIN_POINTS
	var color := Color(1.0, 0.85, 0.2) if won else Color(0.95, 0.4, 0.35)
	_show_ability_buttons(false)
	hint_label.hide()
	result_label.hide()
	if result_panel:
		remove_child(result_panel)  # libera o nome "ResultPanel" para o painel novo
		result_panel.queue_free()
	result_panel = PanelContainer.new()
	result_panel.name = "ResultPanel"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.08, 0.05, 0.88)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(32)
	style.border_color = color
	style.set_border_width_all(4)
	result_panel.add_theme_stylebox_override("panel", style)
	result_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	result_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(result_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	result_panel.add_child(box)
	var lines: Array = RESULT_TEXT[match_result]
	var title := Label.new()
	title.text = lines[0]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 56)
	title.add_theme_color_override("font_color", color)
	box.add_child(title)
	var detail := Label.new()
	detail.text = "Rounds  %d × %d\n%s" % [player_wins, enemy_wins, lines[1]]
	if bet > 0:
		detail.text += "\nAposta R$%d  →  você recebe R$%d" % [bet, payout]
	else:
		detail.text += "\nSem aposta nesta luta."
	if reputation_change != 0:
		detail.text += "\nReputação %+d" % reputation_change
	if extra != "":
		detail.text += "\n" + extra
	if not can_fight_again:
		detail.text += "\nSeu galo está esgotado: descanse no galinheiro."
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(detail, 24)
	box.add_child(detail)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	box.add_child(buttons)
	var entries := [["Próxima luta", next_match_pressed], ["Voltar ao galinheiro", back_to_coop_pressed]]
	if in_arena:
		if arena_completed:
			entries = [["Voltar ao mundo", go_to_world_pressed], ["Voltar ao galinheiro", back_to_coop_pressed]]
		else:
			entries.insert(1, ["Ir ao mundo", go_to_world_pressed])
	if not can_fight_again:
		entries = entries.filter(func(e: Array) -> bool: return e[1] != next_match_pressed)
	_add_buttons(buttons, entries)
	if heal_text != "":
		var heal_row := HBoxContainer.new()
		heal_row.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(heal_row)
		_add_buttons(heal_row, [[heal_text, heal_item_pressed]])
		heal_row.get_child(0).name = "HealButton"
	_result_message = Label.new()
	_result_message.name = "ResultMessage"
	_result_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_result_message, 20)
	_result_message.add_theme_color_override("font_color", Color(0.75, 1.0, 0.6))
	box.add_child(_result_message)
	_pop_in(result_panel)


var _result_message: Label


## Texto embaixo dos botões do resultado (ex.: efeito da Vitamina).
func set_result_message(text: String) -> void:
	if _result_message:
		_result_message.text = text


var item_hint: Button


## Texto do item de luta ("F: Pimenta ×2 (pronto)"). Vazio esconde.
func set_item_hint(text: String) -> void:
	if item_hint == null:
		item_hint = Button.new()
		item_hint.name = "ItemHint"
		item_hint.flat = true
		item_hint.focus_mode = Control.FOCUS_NONE
		item_hint.add_theme_font_size_override("font_size", 20)
		item_hint.add_theme_color_override("font_color", Color(1.0, 0.75, 0.5))
		item_hint.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03))
		item_hint.add_theme_constant_override("outline_size", 6)
		item_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		item_hint.offset_left = -300
		item_hint.offset_right = 300
		item_hint.offset_top = -150
		item_hint.offset_bottom = -116
		item_hint.pressed.connect(func() -> void: item_pressed.emit())
		add_child(item_hint)
	item_hint.text = text
	item_hint.visible = text != ""


## Tela quando o galo chega com a fadiga no máximo: não dá para lutar, só sair.
func show_exhausted_screen(rooster_name: String, retired: bool, in_arena: bool) -> void:
	_show_ability_buttons(false)
	hint_label.hide()
	result_label.hide()
	hide_bet_modal()
	if result_panel:
		remove_child(result_panel)  # libera o nome "ResultPanel" para o painel novo
		result_panel.queue_free()
	var color := Color(0.95, 0.45, 0.4)
	result_panel = PanelContainer.new()
	result_panel.name = "ExhaustedPanel"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.08, 0.05, 0.9)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(32)
	style.border_color = color
	style.set_border_width_all(4)
	result_panel.add_theme_stylebox_override("panel", style)
	result_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	result_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(result_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	result_panel.add_child(box)
	var title := Label.new()
	title.text = "GALO ESGOTADO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 52)
	title.add_theme_color_override("font_color", color)
	box.add_child(title)
	var detail := Label.new()
	if retired:
		detail.text = "%s chegou ao desgaste máximo e não luta mais.\nO desgaste é permanente: vai ser preciso outro galo." % rooster_name
	else:
		detail.text = "%s está com a fadiga no máximo e não pode lutar.\nDescanse e alimente ele no galinheiro." % rooster_name
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(detail, 24)
	box.add_child(detail)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	box.add_child(buttons)
	var entries := [["Voltar ao galinheiro", back_to_coop_pressed]]
	if in_arena:
		entries.append(["Ir ao mundo", go_to_world_pressed])
	_add_buttons(buttons, entries)
	_pop_in(result_panel)


func _add_buttons(buttons: HBoxContainer, entries: Array) -> void:
	for entry in entries:
		var button := Button.new()
		button.name = String(entry[0]).validate_node_name()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(260, 56)
		button.add_theme_font_size_override("font_size", 24)
		var sig: Signal = entry[1]
		button.pressed.connect(func() -> void: sig.emit())
		buttons.add_child(button)


func _pop_in(panel: Control) -> void:
	panel.pivot_offset = panel.size / 2.0
	panel.scale = Vector2.ONE * 0.6
	create_tween().tween_property(panel, "scale", Vector2.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Aposta (Fase 5) --------------------------------------------------------------

var bet_panel: PanelContainer
var _bet_amount := 0
var _bet_max := 0
var _bet_step := 5
var _bet_value_label: Label
var _bet_preview: Label
var _bet_rules: EconomyRules


func hide_ability() -> void:
	_show_ability_buttons(false)


## Janela antes da luta: escolher quanto apostar (0 = sem aposta).
func show_bet_modal(money: int, opponent_name: String, rules: EconomyRules) -> void:
	hide_bet_modal()
	_bet_rules = rules
	_bet_max = money
	_bet_step = maxi(rules.bet_step, 1)
	_bet_amount = mini(_bet_step * 2, money)
	_show_ability_buttons(false)
	bet_panel = PanelContainer.new()
	bet_panel.name = "BetPanel"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.08, 0.05, 0.92)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(28)
	style.border_color = Color(1.0, 0.85, 0.2)
	style.set_border_width_all(4)
	bet_panel.add_theme_stylebox_override("panel", style)
	add_child(bet_panel)
	bet_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	bet_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bet_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	bet_panel.add_child(box)
	box.add_child(_bet_label("APOSTA contra %s" % opponent_name, 36, Color(1.0, 0.85, 0.2)))
	box.add_child(_bet_label("Seu dinheiro: R$%d   •   o oponente cobre a aposta" % money, 20, Color.WHITE))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	row.add_child(_bet_button("−", func() -> void: _set_bet(_bet_amount - _bet_step), Vector2(64, 56)))
	_bet_value_label = _bet_label("", 44, Color.WHITE)
	_bet_value_label.custom_minimum_size = Vector2(200, 0)
	row.add_child(_bet_value_label)
	row.add_child(_bet_button("+", func() -> void: _set_bet(_bet_amount + _bet_step), Vector2(64, 56)))
	var quick := HBoxContainer.new()
	quick.alignment = BoxContainer.ALIGNMENT_CENTER
	quick.add_theme_constant_override("separation", 10)
	box.add_child(quick)
	quick.add_child(_bet_button("Sem aposta", func() -> void: _set_bet(0), Vector2(150, 44)))
	quick.add_child(_bet_button("Metade", func() -> void: _set_bet(_bet_max / 2), Vector2(150, 44)))
	quick.add_child(_bet_button("Tudo", func() -> void: _set_bet(_bet_max), Vector2(150, 44)))
	_bet_preview = _bet_label("", 18, Color(0.9, 0.85, 0.75))
	box.add_child(_bet_preview)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 24)
	box.add_child(actions)
	var confirm := _bet_button("Confirmar", func() -> void: bet_confirmed.emit(_bet_amount), Vector2(220, 56))
	confirm.name = "Confirm"
	actions.add_child(confirm)
	var cancel := _bet_button("Cancelar", func() -> void: bet_cancelled.emit(), Vector2(220, 56))
	cancel.name = "Cancel"
	actions.add_child(cancel)
	_set_bet(_bet_amount)


func hide_bet_modal() -> void:
	if bet_panel:
		bet_panel.queue_free()
		bet_panel = null
	_show_ability_buttons(true)


## Valor atual na janela de aposta.
func current_bet_amount() -> int:
	return _bet_amount


func _set_bet(value: int) -> void:
	_bet_amount = clampi(value, 0, _bet_max)
	if _bet_value_label == null:
		return
	_bet_value_label.text = "R$%d" % _bet_amount
	var r := _bet_rules
	var M := BattleManager.MatchResult
	_bet_preview.text = "Você recebe  •  Nocaute: R$%d   Pontos: R$%d   Derrota parcial: R$%d   Derrota total: R$0" % [
		r.winnings(_bet_amount, M.WIN_KNOCKOUT), r.winnings(_bet_amount, M.WIN_POINTS),
		r.winnings(_bet_amount, M.LOSS_PARTIAL)]


func _bet_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(label, size)
	label.add_theme_color_override("font_color", color)
	return label


func _bet_button(text: String, action: Callable, min_size: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", 22)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	return button


# --- Fadiga (barra laranja abaixo da mana) ------------------------------------------

func _build_fatigue_bar(mana_bar: ProgressBar) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.name = "FatigueBar"
	bar.custom_minimum_size = Vector2(0, 8)
	bar.show_percentage = false
	bar.max_value = 100.0
	_style_bar(bar, FATIGUE_COLOR)
	bar.tooltip_text = "Fadiga: cheia = o galo não aguenta mais (derrota parcial)."
	var panel := mana_bar.get_parent()
	panel.add_child(bar)
	panel.move_child(bar, mana_bar.get_index() + 1)
	return bar


func _bind_fatigue(rooster: Rooster, bar: ProgressBar) -> void:
	bar.max_value = rooster.max_fatigue
	bar.value = rooster.current_fatigue
	var fill := bar.get_theme_stylebox("fill") as StyleBoxFlat
	rooster.fatigue_changed.connect(func(current: float, maximum: float) -> void:
		bar.value = current
		fill.bg_color = FATIGUE_HIGH_COLOR if current >= maximum * 0.8 else FATIGUE_COLOR)


## Texto pequeno abaixo do tempo: "Arena da Fazenda • Luta 2/3".
var fight_info_label: Label


func set_fight_info(text: String) -> void:
	if fight_info_label == null:
		fight_info_label = Label.new()
		fight_info_label.name = "FightInfo"
		_style_label(fight_info_label, 20)
		fight_info_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
		fight_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(fight_info_label)
		fight_info_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		fight_info_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		fight_info_label.offset_left = -300
		fight_info_label.offset_right = 300
		fight_info_label.offset_top = 118
		fight_info_label.offset_bottom = 146
	fight_info_label.text = text
