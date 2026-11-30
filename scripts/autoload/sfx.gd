extends Node
## Efeitos sonoros temporários do MVP (autoload "Sfx"): Sfx.play(&"hit").
## Os .wav estão em audio/sfx/ (gerados por tools/make_sfx.py) e tocam no bus "SFX",
## que o volume de Efeitos das Opções controla. Todo Button toca "click" ao ser apertado
## (para um botão ficar mudo: button.set_meta("no_click", true)).

const SOUNDS := {
	&"hit": "res://audio/sfx/hit.wav",
	&"crit": "res://audio/sfx/crit.wav",
	&"miss": "res://audio/sfx/miss.wav",
	&"ability": "res://audio/sfx/ability.wav",
	&"victory": "res://audio/sfx/victory.wav",
	&"defeat": "res://audio/sfx/defeat.wav",
	&"click": "res://audio/sfx/click.wav",
	&"buy": "res://audio/sfx/buy.wav",
	&"error": "res://audio/sfx/error.wav",
	&"pickup": "res://audio/sfx/pickup.wav",
}
const VOICES := 8

## Último som pedido (para os testes).
var last_played: StringName = &""
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # toca também com o jogo pausado (menu de pausa)
	for id in SOUNDS:
		_streams[id] = load(SOUNDS[id])
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_players.append(p)
	get_tree().node_added.connect(_on_node_added)


## Toca um efeito. pitch_jitter varia um pouco o tom (bicadas não soam todas iguais).
func play(id: StringName, volume_db := 0.0, pitch_jitter := 0.0) -> void:
	var stream: AudioStream = _streams.get(id)
	if stream == null:
		push_warning("Sfx: som desconhecido '%s'" % id)
		return
	last_played = id
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).pressed.connect(_on_button_pressed.bind(node))


func _on_button_pressed(button: BaseButton) -> void:
	if not button.has_meta("no_click"):
		play(&"click", -4.0)
