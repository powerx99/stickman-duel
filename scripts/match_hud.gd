extends Control
## HUD pertandingan (v0.6): nama P1 (biru) dan COM (merah), bar HP
## sama panjang dengan angka HP di dalam bar (aturan kanzo), timer
## ronde di tengah, indikator RONDE n/N + pip kemenangan. Banner
## K.O./WAKTU HABIS antar ronde dan layar pemenang: nama karakter
## lalu WINNER (aturan kanzo), MAIN LAGI / KEMBALI KE MENU.

signal rematch_requested
signal menu_requested

const Characters := preload("res://scripts/characters.gd")
const Portraits := preload("res://scripts/portraits.gd")
const GOLD := Color("#ffd23f")
const BLUE := Color("#2a6fd0")
const BLUE_LIGHT := Color("#7fd8ff")
const RED := Color("#c8321e")
const RED_LIGHT := Color("#ff5a36")
const PANEL_BG := Color(0.05, 0.06, 0.10, 0.88)
const GREY_TEXT := Color("#aab2c4")

var p1_id := "kaji"
var com_id := "udin"
var stage_name := "ARENA GELAP"
var current_round := 1
var round_count := 3
var time_left := 60.0
var phase := "fight"  # fight, round_end, match_end
var end_sel := 0      # 0 MAIN LAGI, 1 KEMBALI KE MENU
var p1_hp := 1000
var com_hp := 900
var p1_wins := 0
var com_wins := 0
var banner_big := "WAKTU HABIS"
var banner_small := ""
var winner_id := ""   # "" = seri
var score_text := ""

var _font: Font
var _blink := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()


func _process(delta: float) -> void:
	if visible:
		_blink += delta
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or phase != "match_end":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode
		if key in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D, KEY_UP, KEY_W,
				KEY_DOWN, KEY_S]:
			end_sel = 1 - end_sel
		elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_activate_end(end_sel)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and event.pressed:
		_tap_end(event.position)
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		_tap_end(event.position)
	queue_redraw()


func end_button_rect(i: int) -> Rect2:
	return Rect2(500 + i * 500, 700, 420, 84)


func _tap_end(pos: Vector2) -> void:
	for i in range(2):
		if end_button_rect(i).grow(10).has_point(pos):
			_activate_end(i)
			return


func _activate_end(i: int) -> void:
	end_sel = i
	if i == 0:
		rematch_requested.emit()
	else:
		menu_requested.emit()


func timer_text() -> String:
	var total := maxi(0, int(ceil(time_left)))
	return "%d:%02d" % [total / 60, total % 60]


func _draw() -> void:
	_draw_side(true)
	_draw_side(false)
	# Timer + ronde di tengah atas.
	var plate := Rect2(810, 26, 300, 118)
	draw_rect(plate, PANEL_BG)
	draw_rect(plate, Color("#4a5063"), false, 4)
	var tcol := Color("#ff3b2e") if time_left <= 10.0 and phase == "fight" \
		else Color.WHITE
	_label(timer_text(), Vector2(960, 74), 58, tcol)
	_label("RONDE %d/%d" % [current_round, round_count],
		Vector2(960, 122), 30, GOLD)
	# Pip kemenangan: kiri biru (P1), kanan merah (COM).
	var need := round_count / 2 + 1
	for i in range(need):
		var lx := 960.0 - 70.0 - float(need - 1 - i) * 40.0
		var rx := 960.0 + 70.0 + float(i) * 40.0
		draw_circle(Vector2(lx, 172), 11,
			BLUE_LIGHT if i < p1_wins else Color(1, 1, 1, 0.20))
		draw_arc(Vector2(lx, 172), 11, 0, TAU, 24,
			Color(0, 0, 0, 0.55), 3, true)
		draw_circle(Vector2(rx, 172), 11,
			RED_LIGHT if i < com_wins else Color(1, 1, 1, 0.20))
		draw_arc(Vector2(rx, 172), 11, 0, TAU, 24,
			Color(0, 0, 0, 0.55), 3, true)
	if phase == "round_end":
		_banner(banner_big, banner_small)
	elif phase == "match_end":
		_draw_match_end()


func _draw_side(left: bool) -> void:
	var id := p1_id if left else com_id
	var d: Dictionary = Characters.data(id)
	var x := 250.0 if left else 1670.0
	var side_col := BLUE if left else RED
	var side_light := BLUE_LIGHT if left else RED_LIGHT
	# Plat nama miring sederhana: panel + garis warna sisi.
	var plate := Rect2(x - 230, 26, 460, 118)
	draw_rect(plate, PANEL_BG)
	draw_rect(Rect2(plate.position, Vector2(plate.size.x, 8)), side_light)
	draw_rect(plate, Color("#4a5063"), false, 3)
	# Potret pixel resmi di tepi luar plat (v0.7); COM dicerminkan.
	var prect := Rect2(x - 218, 38, 92, 92) if left \
		else Rect2(x + 126, 38, 92, 92)
	Portraits.draw_portrait(self, id, prect, not left)
	draw_rect(prect, Color(0, 0, 0, 0.45), false, 3)
	var name_x := x + 52.0 if left else x - 52.0
	_label("P1" if left else "COM", Vector2(name_x - 118.0, 62), 28,
		side_light)
	_label(String(d["name"]), Vector2(name_x + 30.0, 66), 46, Color.WHITE)
	# Bar HP sama panjang untuk semua, angka HP di dalam bar.
	# Isian menyusut ke arah tengah layar (P1 dari kanan, COM dari kiri).
	var bar := Rect2(x - 108, 92, 320, 34) if left \
		else Rect2(x - 212, 92, 320, 34)
	draw_rect(bar, Color(0, 0, 0, 0.65))
	var hp := p1_hp if left else com_hp
	var frac := clampf(float(hp) / float(maxi(int(d["hp"]), 1)), 0.0, 1.0)
	var inner_w := bar.size.x - 6
	var fill_w := inner_w * frac
	var fill_x := bar.position.x + 3 if left else \
		bar.position.x + 3 + (inner_w - fill_w)
	var fill := Rect2(fill_x, bar.position.y + 3, fill_w, bar.size.y - 6)
	if fill_w > 0.5:
		draw_rect(fill, side_col)
		draw_rect(Rect2(fill.position, Vector2(fill.size.x, 9)),
			side_light)
	draw_rect(bar, Color("#4a5063"), false, 2)
	_label(str(maxi(hp, 0)), bar.get_center() + Vector2(0, -2), 22,
		Color.WHITE)


func _banner(big: String, small: String) -> void:
	draw_rect(Rect2(0, 380, 1920, 240), Color(0.03, 0.03, 0.06, 0.78))
	draw_rect(Rect2(0, 380, 1920, 6), GOLD)
	draw_rect(Rect2(0, 614, 1920, 6), GOLD)
	_label(big, Vector2(960, 486), 96, GOLD)
	_label(small, Vector2(960, 566), 36, Color(1, 1, 1, 0.85))


func _draw_match_end() -> void:
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0.03, 0.03, 0.06, 0.72))
	var panel := Rect2(420, 300, 1080, 520)
	draw_rect(panel, PANEL_BG)
	draw_rect(panel, Color("#4a5063"), false, 4)
	draw_rect(Rect2(panel.position, Vector2(panel.size.x, 8)), GOLD)
	if winner_id != "":
		# Aturan kanzo: nama karakter dulu, lalu WINNER.
		_label(Characters.display_name(winner_id), Vector2(960, 408),
			84, Color.WHITE)
		_label("WINNER", Vector2(960, 492), 64, GOLD)
	else:
		_label("SERI", Vector2(960, 440), 84, Color.WHITE)
		_label("Tidak ada pemenang", Vector2(960, 512), 36, GREY_TEXT)
	_label("%s  VS  %s   •   %s" % [Characters.display_name(p1_id),
		Characters.display_name(com_id), score_text],
		Vector2(960, 566), 36, Color(1, 1, 1, 0.88))
	_label(stage_name, Vector2(960, 616), 30, GREY_TEXT)
	_draw_end_button(0, "MAIN LAGI")
	_draw_end_button(1, "KEMBALI KE MENU")


func _draw_end_button(i: int, text: String) -> void:
	var rect := end_button_rect(i)
	if i == end_sel:
		draw_rect(rect, BLUE)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, 6)), BLUE_LIGHT)
		draw_rect(Rect2(rect.position, Vector2(16, rect.size.y)), GOLD)
		draw_rect(Rect2(Vector2(rect.end.x - 16, rect.position.y),
			Vector2(16, rect.size.y)), GOLD)
		_label(text, rect.get_center(), 36, Color.WHITE)
	else:
		draw_rect(rect, Color("#161a26"))
		draw_rect(rect, Color("#2a2f42"), false, 3)
		_label(text, rect.get_center(), 34, GREY_TEXT)


func _label(text: String, center: Vector2, size: int, ink: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		size).x
	draw_string(_font, Vector2(center.x - w / 2.0, center.y + size * 0.36),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
