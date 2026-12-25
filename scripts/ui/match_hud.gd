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
## Cartão antes da luta (training = true no botão Treinar).
signal fight_confirmed(training: bool)
signal fight_cancelled
## "Ver serviços" na tela de galo esgotado.
signal see_missions_pressed

const RESULT_TEXT := {
	BattleManager.MatchResult.WIN_KNOCKOUT: ["VITÓRIA POR NOCAUTE!", "Você leva o prêmio inteiro."],
	BattleManager.MatchResult.WIN_POINTS: ["VITÓRIA POR PONTOS", "Venceu no saldo de vida: leva 75% do prêmio."],
	BattleManager.MatchResult.LOSS_PARTIAL: ["DERROTA PARCIAL", "Seu galo terminou de pé: ainda leva 10% do prêmio."],
	BattleManager.MatchResult.LOSS_TOTAL: ["DERROTA TOTAL", "Seu galo foi nocauteado: sem prêmio desta vez."],
}

const PLAYER_COLOR := UiStyle.GREEN
const ENEMY_COLOR := UiStyle.RED
const MANA_COLOR := UiStyle.BLUE
const MANA_FULL_COLOR := Color("9fdcff")
const FATIGUE_COLOR := UiStyle.ORANGE
const FATIGUE_HIGH_COLOR := UiStyle.RED
## Banner do resultado.
const RESULT_BANNER := {
	BattleManager.MatchResult.WIN_KNOCKOUT: "NOCAUTE!",
	BattleManager.MatchResult.WIN_POINTS: "VITÓRIA POR PONTOS",
	BattleManager.MatchResult.LOSS_PARTIAL: "DERROTA DE PÉ",
	BattleManager.MatchResult.LOSS_TOTAL: "NOCAUTEADO",
}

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
		_style_label(label, 26)
	for label in [player_text, enemy_text]:
		_style_label(label, 14)
	_style_label(hint_label, 15)
	_style_label(result_label, 76)
	UiStyle.outline(result_label, 16)
	add_to_group("fight_screen")
	hint_label.text = "Esc  Pausa"
	hint_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint_label.offset_left = -220
	hint_label.offset_right = -20
	hint_label.offset_top = -42
	hint_label.offset_bottom = -16
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiStyle.outline(hint_label, 6)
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
	_build_plate(player_name.get_parent(), 0.08)
	_build_plate(enemy_name.get_parent(), -0.08)


## Placa inclinada atrás do nome e das barras de um lado.
func _build_plate(box: Control, skew: float) -> void:
	var plate := PanelContainer.new()
	var style := UiStyle.box(UiStyle.WOOD_800, UiStyle.INK, 4, 8, 12, 6)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.skew = Vector2(skew, 0)
	plate.add_theme_stylebox_override("panel", style)
	plate.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var row := box.get_parent()
	var index := box.get_index()
	row.add_child(plate)
	row.move_child(plate, index)
	box.reparent(plate)


var _player_data: RoosterData
var _player_display := ""
var _enemy_display := ""

## Chamado pelo BattleManager no começo da luta.
func setup(player: Rooster, enemy: Rooster) -> void:
	_bind(player, player_name, player_bar, player_text, player_mana_bar)
	_bind(enemy, enemy_name, enemy_bar, enemy_text, enemy_mana_bar)
	_bind_fatigue(player, player_fatigue_bar)
	_bind_fatigue(enemy, enemy_fatigue_bar)
	result_label.hide()
	_player_data = player.data
	_player_display = player.display_name()
	_enemy_display = enemy.display_name()
	set_wins(0, 0, 2)


# --- Placar, tempo, mensagens ---------------------------------------------------

func set_wins(player_wins: int, enemy_wins: int, to_win: int) -> void:
	player_wins_label.text = _pips(player_wins, to_win)
	enemy_wins_label.text = _pips(enemy_wins, to_win)


func set_round(number: int) -> void:
	round_label.text = "ROUND %d" % number


func set_time(seconds: float) -> void:
	timer_label.text = str(ceili(maxf(seconds, 0.0)))
	timer_label.add_theme_color_override("font_color", UiStyle.RED_DARK if seconds <= 5.0 else UiStyle.INK)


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
		button.text = "%d     %s     %d" % [slot + 1, ability.display_name, roundi(ability.mana_cost)]
		_color_ability_button(button, ability.color)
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
	var clear := StyleBoxEmpty.new()
	picker.add_theme_stylebox_override("panel", clear)
	var box := UiStyle.column(16)
	picker.add_child(box)
	var title := UiStyle.label("Escolha a habilidade desta luta", 34, UiStyle.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.outline(title, 10)
	box.add_child(title)
	var row := UiStyle.row(18, BoxContainer.ALIGNMENT_CENTER)
	box.add_child(row)
	for i in abilities.size():
		var a := abilities[i]
		var card := UiStyle.panel(UiStyle.WOOD_800, UiStyle.GOLD if i == highlighted else UiStyle.BORDER_CREAM, 16)
		card.custom_minimum_size = Vector2(280, 0)
		row.add_child(card)
		var lines := UiStyle.column(8)
		card.add_child(lines)
		var key := UiStyle.keycap(str(i + 1))
		key.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lines.add_child(key)
		var description := UiStyle.paragraph(a.description, 15, UiStyle.CREAM, 240)
		for label: Label in [UiStyle.label(a.display_name, 24, UiStyle.GOLD),
				UiStyle.paragraph("%d de mana" % roundi(a.mana_cost), 14, UiStyle.BLUE), description]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lines.add_child(label)
		description.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var b := UiStyle.button("Escolher", 220, 20, "PrimaryButton" if i == highlighted else "")
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void: ability_chosen.emit(i))
		lines.add_child(b)
		if i == highlighted:
			b.call_deferred("grab_focus")
	var tip := UiStyle.label("Teclas 1, 2, 3 ou clique", 15, UiStyle.CREAM)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.outline(tip, 6)
	box.add_child(tip)
	add_child(picker)
	picker.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	picker.grow_horizontal = Control.GROW_DIRECTION_BOTH
	picker.grow_vertical = Control.GROW_DIRECTION_BOTH
	picker.offset_top += 40
	picker.offset_bottom += 40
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
	_style_label(label, 22)
	label.add_theme_color_override("font_color", UiStyle.GOLD)
	var panel := name_label.get_parent()
	panel.add_child(label)
	panel.move_child(label, name_label.get_index() + 1)
	return label


func _build_round_info() -> void:
	var plate := PanelContainer.new()
	var style := UiStyle.box(UiStyle.GOLD, UiStyle.INK, 4, 10, 6, 6)
	style.shadow_color = UiStyle.GOLD_DARK
	plate.add_theme_stylebox_override("panel", style)
	plate.custom_minimum_size = Vector2(144, 0)
	var box := UiStyle.column(0)
	plate.add_child(box)
	round_label = Label.new()
	round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(round_label, 14)
	round_label.add_theme_color_override("font_color", UiStyle.INK)
	timer_label = Label.new()
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(timer_label, 46)
	box.add_child(round_label)
	box.add_child(timer_label)
	add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 16)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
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
	_color_ability_button(button, UiStyle.BLUE)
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


func _color_ability_button(button: Button, color: Color) -> void:
	var normal := UiStyle.box(color.darkened(0.08), UiStyle.WHITE, 4, 20, 8, 6)
	normal.shadow_color = color.darkened(0.55)
	var disabled := UiStyle.box(UiStyle.NEUTRAL.lerp(color, 0.25).darkened(0.1), UiStyle.INK, 4, 20, 8, 3)
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, normal)
	button.add_theme_stylebox_override("disabled", disabled)
	for item in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(item, UiStyle.WHITE)
	button.add_theme_color_override("font_disabled_color", UiStyle.SOFT)
	button.add_theme_color_override("font_outline_color", UiStyle.INK)
	button.add_theme_constant_override("outline_size", 6)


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
	bar.add_theme_stylebox_override("fill", UiStyle.box(color, UiStyle.INK, 2, 6, 0, 0))
	bar.add_theme_stylebox_override("background", UiStyle.box(UiStyle.INK, UiStyle.INK, 3, 8, 0, 0))


func _style_label(label: Label, size: int) -> void:
	UiStyle.style_label(label, size)


# --- Tela de resultado (Fase 4) ---------------------------------------------------

var result_panel: PanelContainer


## Painel final: banner inclinado, retrato do galo, cartão com prêmio e os botões.
func show_result_screen(match_result: BattleManager.MatchResult, player_wins: int, enemy_wins: int,
		training: bool, prize: int, reputation_change := 0, extra := "", in_arena := false,
		arena_completed := false, can_fight_again := true, heal_text := "") -> void:
	var won := match_result <= BattleManager.MatchResult.WIN_POINTS
	var color := UiStyle.GOLD if won else UiStyle.RED
	_show_ability_buttons(false)
	hint_label.hide()
	result_label.hide()
	var box := _new_result_panel("ResultPanel")
	var banner := PanelContainer.new()
	var banner_style := UiStyle.box(color, UiStyle.INK, 6, 6, 8, 8)
	banner_style.skew = Vector2(0.25, 0)
	banner_style.content_margin_left = 64
	banner_style.content_margin_right = 64
	banner.add_theme_stylebox_override("panel", banner_style)
	banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var title := UiStyle.label("ARENA SUA!" if arena_completed and won else RESULT_BANNER[match_result], 60,
		UiStyle.INK if won else UiStyle.WHITE)
	banner.add_child(title)
	box.add_child(banner)

	var middle := UiStyle.row(40, BoxContainer.ALIGNMENT_CENTER)
	box.add_child(middle)
	middle.add_child(UiStyle.picture(UiStyle.rooster_texture(_player_data), 360))
	var right := UiStyle.column(14)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	middle.add_child(right)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PAPER, UiStyle.INK, 4, 24, 22, 8))
	card.custom_minimum_size = Vector2(540, 0)
	right.add_child(card)
	var lines := UiStyle.column(10)
	card.add_child(lines)
	lines.add_child(UiStyle.label(_player_display, 40, UiStyle.INK))
	lines.add_child(UiStyle.paragraph("%s %s por %d × %d" % ["venceu" if won else "perdeu para", _enemy_display,
		player_wins, enemy_wins], 18, UiStyle.INK))
	var texts: Array = RESULT_TEXT[match_result]
	var rows := [["Prêmio", "Treino, sem prêmio" if training else "R$ %d" % prize]]
	if reputation_change != 0:
		rows.append(["Reputação", "%+d" % reputation_change])
	rows.append(["Resultado", (texts[0] as String).substr(0, 1) + (texts[0] as String).substr(1).to_lower().trim_suffix("!")])
	for entry in rows:
		var line := PanelContainer.new()
		var style := UiStyle.box(Color("efe6d8"), UiStyle.INK, 0, 14, 8, 0)
		style.content_margin_left = 18
		style.content_margin_right = 18
		line.add_theme_stylebox_override("panel", style)
		var cells := UiStyle.row(12)
		cells.add_child(UiStyle.paragraph(entry[0], 17, UiStyle.INK))
		cells.get_child(0).autowrap_mode = TextServer.AUTOWRAP_OFF
		cells.add_child(UiStyle.spacer())
		cells.add_child(UiStyle.label(entry[1], 24, UiStyle.INK))
		line.add_child(cells)
		lines.add_child(line)
	var notes := PackedStringArray()
	if training:
		notes.append("Treino: sem prêmio e sem cansaço.")
	else:
		notes.append(texts[1])
	if extra != "":
		notes.append(extra)
	if not can_fight_again:
		notes.append("Seu galo está esgotado: descanse no galinheiro.")
	lines.add_child(UiStyle.paragraph("\n".join(notes), 15, UiStyle.INK, 480))

	if heal_text != "":
		var heal_row := UiStyle.row(10, BoxContainer.ALIGNMENT_END)
		right.add_child(heal_row)
		heal_row.add_child(UiStyle.icon("vitamin", 40))
		_add_buttons(heal_row, [[heal_text, heal_item_pressed]])
		heal_row.get_child(1).name = "HealButton"
	var buttons := UiStyle.row(14, BoxContainer.ALIGNMENT_END)
	right.add_child(buttons)
	var entries := [["Próxima luta", next_match_pressed], ["Voltar ao galinheiro", back_to_coop_pressed]]
	if in_arena:
		if arena_completed:
			entries = [["Voltar ao mundo", go_to_world_pressed], ["Voltar ao galinheiro", back_to_coop_pressed]]
		else:
			entries.insert(1, ["Ir ao mundo", go_to_world_pressed])
	if not can_fight_again:
		entries = entries.filter(func(e: Array) -> bool: return e[1] != next_match_pressed)
	# O primeiro é o principal (amarelo) e fica à direita.
	entries.reverse()
	_add_buttons(buttons, entries)
	UiStyle.primary(buttons.get_child(buttons.get_child_count() - 1))
	_result_message = UiStyle.paragraph("", 18, UiStyle.GREEN)
	_result_message.name = "ResultMessage"
	_result_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_result_message)
	_pop_in(box)


## Tela escura de fim de luta; devolve a coluna central onde o conteúdo entra.
func _new_result_panel(panel_name: String) -> VBoxContainer:
	if result_panel:
		remove_child(result_panel)  # libera o nome para o painel novo
		result_panel.queue_free()
	result_panel = PanelContainer.new()
	result_panel.name = panel_name
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiStyle.WOOD_900, 0.82)
	result_panel.add_theme_stylebox_override("panel", style)
	add_child(result_panel)
	result_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := UiStyle.column(20)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	result_panel.add_child(box)
	return box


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
		item_hint.focus_mode = Control.FOCUS_NONE
		item_hint.icon = load("res://art/ui/icons/pepper.png")
		item_hint.expand_icon = true
		item_hint.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		item_hint.add_theme_font_size_override("font_size", 16)
		for state in ["normal", "hover", "pressed"]:
			item_hint.add_theme_stylebox_override(state, UiStyle.box(UiStyle.WOOD_900, UiStyle.INK, 3, 14, 10, 4))
		item_hint.custom_minimum_size = Vector2(0, 60)
		item_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		item_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
		item_hint.offset_left = 20
		item_hint.offset_right = 300
		item_hint.offset_top = -80
		item_hint.offset_bottom = -20
		item_hint.pressed.connect(func() -> void: item_pressed.emit())
		add_child(item_hint)
	item_hint.text = text
	item_hint.visible = text != ""


## Tela quando o galo chega com a fadiga no máximo: não dá para lutar, só sair.
func show_exhausted_screen(rooster_name: String, retired: bool, in_arena: bool) -> void:
	hint_label.hide()
	result_label.hide()
	hide_fight_card()
	_show_ability_buttons(false)
	set_ability_callout("")
	var outer := _new_result_panel("ExhaustedPanel")
	var card := UiStyle.panel(UiStyle.WOOD_800, UiStyle.ORANGE, 28)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.custom_minimum_size = Vector2(520, 0)
	outer.add_child(card)
	var box := UiStyle.column(14)
	card.add_child(box)
	var frame := UiStyle.framed(UiStyle.rooster_texture(_player_data), 120, UiStyle.ORANGE)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(frame)
	var title := UiStyle.label("Galo esgotado", 34, UiStyle.ORANGE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var detail := UiStyle.paragraph("", 17, UiStyle.CREAM, 460)
	if retired:
		detail.text = "%s chegou ao desgaste máximo e não luta mais.\nO desgaste é permanente: vai ser preciso outro galo." % rooster_name
	else:
		detail.text = "%s está com a fadiga no máximo e não pode lutar.\nDescanse e alimente ele no galinheiro." % rooster_name
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(detail)
	var tip := UiStyle.paragraph("Faça um serviço no Quadro e ganhe dinheiro." if retired else "Enquanto ele descansa, faça um serviço no Quadro e ganhe dinheiro.", 14, UiStyle.GREEN, 460)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tip)
	var buttons := UiStyle.row(14, BoxContainer.ALIGNMENT_CENTER)
	box.add_child(buttons)
	var entries := []
	if in_arena:
		entries.append(["Ver serviços", see_missions_pressed])
		entries.append(["Ir ao mundo", go_to_world_pressed])
	entries.append(["Voltar ao galinheiro", back_to_coop_pressed])
	_add_buttons(buttons, entries)
	for button: Button in buttons.get_children():
		button.custom_minimum_size.x = 150
		button.add_theme_font_size_override("font_size", 18)
	UiStyle.primary(buttons.get_child(buttons.get_child_count() - 1))
	_pop_in(card)


func _add_buttons(buttons: HBoxContainer, entries: Array) -> void:
	for entry in entries:
		var button := Button.new()
		button.name = String(entry[0]).validate_node_name()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(200, 56)
		button.add_theme_font_size_override("font_size", 22)
		var sig: Signal = entry[1]
		button.pressed.connect(func() -> void: sig.emit())
		buttons.add_child(button)


func _pop_in(panel: Control) -> void:
	panel.pivot_offset = panel.size / 2.0
	panel.scale = Vector2.ONE * 0.6
	create_tween().tween_property(panel, "scale", Vector2.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Cartão antes da luta -----------------------------------------------------------

var fight_card: PanelContainer


func hide_ability() -> void:
	_show_ability_buttons(false)


## Quem é o oponente, quanto vale cada resultado e os botões Lutar, Treinar e Voltar.
func show_fight_card(opponent: OpponentProfile, rules: EconomyRules) -> void:
	hide_fight_card()
	_show_ability_buttons(false)
	fight_card = UiStyle.panel(UiStyle.WOOD_800, UiStyle.BORDER_CREAM, 24)
	fight_card.name = "FightCard"
	add_child(fight_card)
	UiStyle.center(fight_card)
	var box := UiStyle.column(12)
	fight_card.add_child(box)
	if fight_info_label and fight_info_label.text != "":
		var info := UiStyle.paragraph(fight_info_label.text, 16, UiStyle.SOFT)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(info)
	var versus := UiStyle.row(48, BoxContainer.ALIGNMENT_CENTER)
	box.add_child(versus)
	var skills := ""
	if _player_data:
		skills = " • ".join(PackedStringArray(_player_data.abilities.map(func(a: AbilityData) -> String: return a.display_name)))
	var enemy_texture := UiStyle.portrait_texture("%s_original" % opponent.species.id)
	versus.add_child(_contender(UiStyle.rooster_texture(_player_data), "Você", _player_display, skills, UiStyle.GREEN))
	var vs := UiStyle.label("VS", 60, UiStyle.GOLD)
	vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	versus.add_child(vs)
	versus.add_child(_contender(enemy_texture, "Adversário", opponent.display_name, "%s • %s" % [
		["Afobado", "Esperto", "Mestre"][opponent.ai_level],
		opponent.ability.display_name if opponent.ability else "sem habilidade"], UiStyle.RED))
	var caption := UiStyle.eyebrow("Prêmio por resultado")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(caption)
	var grid := UiStyle.row(10, BoxContainer.ALIGNMENT_CENTER)
	box.add_child(grid)
	var M := BattleManager.MatchResult
	for entry in [["Nocaute", M.WIN_KNOCKOUT], ["Por pontos", M.WIN_POINTS],
			["Derrota de pé", M.LOSS_PARTIAL], ["Nocauteado", M.LOSS_TOTAL]]:
		var prize := rules.prize_for(opponent.prize_money, entry[1])
		var reputation := rules.reputation_for(entry[1])
		var cell := UiStyle.card(UiStyle.WOOD_900, 8)
		cell.custom_minimum_size = Vector2(138, 0)
		var lines := UiStyle.column(0)
		cell.add_child(lines)
		var labels := [UiStyle.label("R$ %d" % prize, 24, UiStyle.GOLD if entry[1] == M.WIN_KNOCKOUT else UiStyle.CREAM),
			UiStyle.label(entry[0], 13, UiStyle.SOFT), UiStyle.label("reputação %+d" % reputation if reputation != 0 else " ", 12, UiStyle.GOLD)]
		for label: Label in labels:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lines.add_child(label)
		grid.add_child(cell)
	var actions := UiStyle.row(12, BoxContainer.ALIGNMENT_CENTER)
	box.add_child(actions)
	var back := UiStyle.button("Voltar ao mundo", 190, 20)
	back.name = "Back"
	back.pressed.connect(func() -> void: fight_cancelled.emit())
	var training := UiStyle.button("Treinar (sem prêmio)", 230, 20)
	training.name = "Training"
	training.pressed.connect(func() -> void: fight_confirmed.emit(true))
	var fight := UiStyle.button("Lutar!", 220, 24, "PrimaryButton")
	fight.name = "Fight"
	fight.pressed.connect(func() -> void: fight_confirmed.emit(false))
	for b in [back, training, fight]:
		actions.add_child(b)
	var note := UiStyle.paragraph("Treinar não paga, não cansa o galo e não conta para a arena.", 14, UiStyle.SOFT)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)
	fight.grab_focus.call_deferred()


func _contender(texture: Texture2D, side: String, fighter: String, detail: String, color: Color) -> Control:
	var box := UiStyle.column(4)
	box.custom_minimum_size = Vector2(210, 0)
	var frame := UiStyle.framed(texture, 130, color)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(frame)
	for label: Label in [UiStyle.eyebrow(side, color), UiStyle.label(fighter, 24), UiStyle.label(detail, 14, UiStyle.SOFT)]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	return box


func hide_fight_card() -> void:
	if fight_card:
		fight_card.queue_free()
		fight_card = null
	_show_ability_buttons(true)


# --- Balão do tutorial (primeira habilidade) -----------------------------------------

var ability_callout: PanelContainer


## Balão acima do botão da habilidade. Texto vazio esconde.
func set_ability_callout(text: String) -> void:
	if ability_callout:
		ability_callout.queue_free()
		ability_callout = null
	if text == "":
		return
	ability_callout = UiStyle.panel(UiStyle.PAPER, UiStyle.INK, 12)
	ability_callout.name = "AbilityCallout"
	ability_callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := UiStyle.label(text, 20, UiStyle.INK)
	ability_callout.add_child(label)
	add_child(ability_callout)
	ability_callout.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	ability_callout.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ability_callout.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ability_callout.offset_top = -170
	ability_callout.offset_bottom = -170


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
		fight_info_label.add_theme_color_override("font_color", UiStyle.GOLD)
		UiStyle.outline(fight_info_label, 6)
		fight_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(fight_info_label)
		fight_info_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		fight_info_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		fight_info_label.offset_left = -300
		fight_info_label.offset_right = 300
		fight_info_label.offset_top = 118
		fight_info_label.offset_bottom = 146
	fight_info_label.text = text
