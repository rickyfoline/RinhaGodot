extends CanvasLayer
## HUD fixa com dinheiro e reputação (autoload "MoneyHud").
## Escuta os sinais do GameState e conta o número até o valor novo.
## Para esconder em alguma tela (menus): MoneyHud.visible = false.

const COUNT_TIME := 0.6

var _row: HBoxContainer
var _money_label: Label
var _reputation_label: Label
var _shown_money := 0.0
var _shown_reputation := 0.0
var _money_tween: Tween
var _reputation_tween: Tween


func _ready() -> void:
	layer = 50
	_row = UiStyle.row(10)
	_row.name = "Panel"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var money := UiStyle.pill("coin", UiStyle.GREEN)
	var reputation := UiStyle.pill("star", UiStyle.GOLD)
	_row.add_child(money)
	_row.add_child(reputation)
	add_child(_row)
	_money_label = money.find_child("Value", true, false)
	_reputation_label = reputation.find_child("Value", true, false)
	_row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var game_state := get_node_or_null("/root/GameState")
	if game_state:
		_shown_money = game_state.money
		_shown_reputation = game_state.reputation
		game_state.money_changed.connect(_on_money_changed)
		game_state.reputation_changed.connect(_on_reputation_changed)
		game_state.tutorial_rewarded.connect(_on_tutorial_rewarded)
	_refresh()


## As telas abertas (lojas, galinheiro...) mostram as próprias pílulas.
func _process(_delta: float) -> void:
	_row.visible = get_tree().get_nodes_in_group("modal_screen").is_empty() \
		and get_tree().get_nodes_in_group("fight_screen").is_empty()


## Aviso que não se perde na troca de cena (o último passo é entrar na arena).
var reward_label: Label
var _reward_panel: PanelContainer


func _on_tutorial_rewarded(amount: int) -> void:
	if _reward_panel:
		_reward_panel.queue_free()
	_reward_panel = PanelContainer.new()
	_reward_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.WOOD_800, UiStyle.GREEN, 3, 16, 12, 4))
	reward_label = UiStyle.label("Tutorial completo! +R$%d" % amount, 24, UiStyle.GREEN)
	_reward_panel.add_child(reward_label)
	add_child(_reward_panel)
	# No meio, acima do aviso "E: ..." (o canto é do minimapa).
	_reward_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_reward_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_reward_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_reward_panel.offset_top = -170
	_reward_panel.offset_bottom = -170
	var tween := _reward_panel.create_tween()
	tween.tween_interval(4.0)
	tween.tween_property(_reward_panel, "modulate:a", 0.0, 0.6)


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
	_reputation_label.text = str(roundi(_shown_reputation))
