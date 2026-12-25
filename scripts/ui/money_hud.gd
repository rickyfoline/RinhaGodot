extends CanvasLayer
## HUD fixa com dinheiro e reputação (autoload "MoneyHud").
## Escuta os sinais do GameState e conta o número até o valor novo.
## Para esconder em alguma tela (menus): MoneyHud.visible = false.

const COUNT_TIME := 0.6

var _money_label: Label
var _reputation_label: Label
var _shown_money := 0.0
var _shown_reputation := 0.0
var _money_tween: Tween
var _reputation_tween: Tween


func _ready() -> void:
	layer = 50
	var panel := PanelContainer.new()
	panel.name = "Panel"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.08, 0.05, 0.75)
	style.set_corner_radius_all(12)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	panel.add_child(row)
	_money_label = _make_label(Color(0.55, 0.9, 0.45))
	_reputation_label = _make_label(Color(1.0, 0.82, 0.3))
	row.add_child(_money_label)
	row.add_child(_reputation_label)
	var game_state := get_node_or_null("/root/GameState")
	if game_state:
		_shown_money = game_state.money
		_shown_reputation = game_state.reputation
		game_state.money_changed.connect(_on_money_changed)
		game_state.reputation_changed.connect(_on_reputation_changed)
		game_state.tutorial_rewarded.connect(_on_tutorial_rewarded)
	_refresh()


## Aviso que não se perde na troca de cena (o último passo é entrar na arena).
var reward_label: Label


func _on_tutorial_rewarded(amount: int) -> void:
	if reward_label:
		reward_label.queue_free()
	reward_label = _make_label(Color(0.55, 0.9, 0.45))
	reward_label.text = "Tutorial completo! +R$%d" % amount
	reward_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(reward_label)
	reward_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	reward_label.offset_top -= 56
	reward_label.offset_bottom -= 56
	var tween := reward_label.create_tween()
	tween.tween_interval(4.0)
	tween.tween_property(reward_label, "modulate:a", 0.0, 0.6)


func _make_label(color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.05))
	label.add_theme_constant_override("outline_size", 5)
	return label


func _on_money_changed(value: int) -> void:
	if _money_tween and _money_tween.is_valid():
		_money_tween.kill()
	_money_tween = create_tween()
	_money_tween.tween_method(func(v: float) -> void: _shown_money = v; _refresh(), _shown_money, float(value), COUNT_TIME)
	_pop(_money_label)


func _on_reputation_changed(value: int) -> void:
	if _reputation_tween and _reputation_tween.is_valid():
		_reputation_tween.kill()
	_reputation_tween = create_tween()
	_reputation_tween.tween_method(func(v: float) -> void: _shown_reputation = v; _refresh(), _shown_reputation, float(value), COUNT_TIME)
	_pop(_reputation_label)


func _pop(label: Label) -> void:
	label.pivot_offset = label.size / 2.0
	var t := create_tween()
	t.tween_property(label, "scale", Vector2.ONE * 1.2, 0.1)
	t.tween_property(label, "scale", Vector2.ONE, 0.2)


func _refresh() -> void:
	_money_label.text = "R$ %d" % roundi(_shown_money)
	_reputation_label.text = "★ Reputação %d" % roundi(_shown_reputation)
