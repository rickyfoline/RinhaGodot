extends Node
## Opções do jogador (autoload "Settings"): volume de música e efeitos, tela cheia
## e resolução. Ficam em user://settings.cfg e valem desde a abertura do jogo.

const PATH := "user://settings.cfg"
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]

## Volume de 0 a 1.
var music_volume: float = 0.8
var sfx_volume: float = 0.8
var fullscreen: bool = false
## Índice em RESOLUTIONS (janela).
var resolution_index: int = 0
## Mostrar as dicas de primeira vez (o Guia continua sempre disponível).
var tips: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # F11 também vale na pausa.
	load_settings()
	apply()


## F11 alterna a tela cheia em qualquer tela do jogo.
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F11:
		fullscreen = not fullscreen
		save_settings()
		apply()
		get_viewport().set_input_as_handled()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	music_volume = clampf(float(cfg.get_value("audio", "music", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
	fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
	tips = bool(cfg.get_value("help", "tips", tips))
	resolution_index = clampi(int(cfg.get_value("video", "resolution", resolution_index)), 0, RESOLUTIONS.size() - 1)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "resolution", resolution_index)
	cfg.set_value("help", "tips", tips)
	cfg.save(PATH)


## Aplica volume nos buses de áudio e o modo da janela.
func apply() -> void:
	_set_bus_volume("Music", music_volume)
	_set_bus_volume("SFX", sfx_volume)
	if DisplayServer.get_name() == "headless":
		return
	var window := get_window()
	if fullscreen:
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		window.size = RESOLUTIONS[resolution_index]
		window.move_to_center()


func _set_bus_volume(bus_name: String, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(index, volume <= 0.001)
