extends Node2D
## Latar arena: menggambar latar terpilih (scripts/stage_art.gd)
## layar penuh. stage_id diatur main.gd dari menu PILIH LATAR;
## animasi halus (kelopak, naga) berjalan dari waktu.

const StageArt := preload("res://scripts/stage_art.gd")

var stage_id := "arena"
var _t := 0.0
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font


func set_stage(id: String) -> void:
	stage_id = id
	queue_redraw()


func _process(delta: float) -> void:
	if visible and stage_id in ["jepang", "china"]:
		_t += delta
		queue_redraw()


func _draw() -> void:
	StageArt.draw_stage(self, Rect2(0, 0, 1920, 1080), stage_id, _t, _font)
