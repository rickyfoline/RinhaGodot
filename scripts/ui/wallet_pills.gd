class_name WalletPills
extends HBoxContainer
## Pílulas de dinheiro e reputação no cabeçalho das telas. Atualizam sozinhas.

var _money: Label
var _reputation: Label


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var money := UiStyle.pill("coin", UiStyle.GREEN)
	var reputation := UiStyle.pill("star", UiStyle.GOLD)
	add_child(money)
	add_child(reputation)
	_money = money.find_child("Value", true, false)
	_reputation = reputation.find_child("Value", true, false)
	_process(0.0)


func _process(_delta: float) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs:
		_money.text = "R$ %d" % gs.money
		_reputation.text = str(gs.reputation)
