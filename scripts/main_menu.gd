extends Control
## Menu utama (permintaan kanzo 2026-12-14: "Buat menu utama dulu").
##
## Mengikuti layar awal v2 yang sudah dibuat di UI Stickman
## (references/ui-layar-awal.md): urutan START, VS ONLINE, SETTING,
## ABOUT; gaya pixel di atas isian gelap rata, bingkai tipis dengan
## kancing emas di sudut, lambang dua pedang bersilang biru/emas,
## "STICKMAN" putih berbayang biru di atas garis merah/kuning, "DUEL"
## putih ke oranye, tombol terpilih biru berujung emas dengan panah
## emas berkedip, footer POWER X99 + versi. Semua digambar dari kode
## (font bawaan Godot, bukan font/art game lain). Kata-kata panel
## VS ONLINE/SETTING/ABOUT selain baris "DUEL STICKMAN" adalah pilihan
## Muse untuk dinilai kanzo.
##
## Input: sentuh/klik tombol (target besar), panah atas/bawah atau
## W/S + Enter/Spasi, kiri/kanan atau A/D untuk mengubah SETTING,
## Esc untuk kembali. Keadaan layar: "title", "vs", "setting", "about".
## main.gd yang memegang keadaan menu/arena dan menyimpan pengaturan.

signal start_requested
signal settings_changed(music_enabled: bool, music_volume_level: int)

const UpdateChecker := preload("res://scripts/update_checker.gd")

const ITEMS := ["START", "VS ONLINE", "SETTING", "ABOUT"]
const BG := Color("#0c0d12")
const FRAME_LIGHT := Color("#8089a0")
const FRAME_DARK := Color("#4a5063")
const GOLD := Color("#ffd23f")
const GOLD_SOFT := Color("#ffd166")
const BLUE := Color("#2a6fd0")
const BLUE_LIGHT := Color("#7fd8ff")
const BTN_IDLE := Color("#161a26")
const PANEL_BG := Color("#12151f")
const GREY_TEXT := Color("#8089a0")
const RED := Color("#ff3b2e")
const ORANGE := Color("#ff7a1a")

var screen := "title"  # title, vs, setting, about
var sel := 0           # tombol judul terpilih 0..3
var setting_row := 0   # 0 musik, 1 volume, 2 kembali
var music_enabled := true
var music_volume_level := 6  # 0..10, disinkronkan main.gd
var update_checker  # untuk menahan input saat popup update tampil

var _font: Font
var _blink := 0.0
var _pressed_rect := Rect2()
var _pressed_until := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()


func show_title() -> void:
	screen = "title"
	sel = 0
	queue_redraw()


func open_screen(name: String) -> void:
	screen = name
	if name == "setting":
		setting_row = 0
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_blink += delta
	queue_redraw()  # panah emas berkedip tiap 0.25 detik


# --- Geometri tombol/panel (ruang desain 1920x1080) -------------------

func button_rect(i: int) -> Rect2:
	return Rect2(672, 636 + i * 84, 576, 66)


func _back_rect() -> Rect2:
	return Rect2(672, 836, 576, 66)


func _panel_rect() -> Rect2:
	return Rect2(330, 260, 1260, 540)


func _setting_row_rect(row: int) -> Rect2:
	return Rect2(410, 360 + row * 130, 1100, 92)


func _music_chip_rect(on: bool) -> Rect2:
	return Rect2(1010 if on else 1240, 378, 200, 56)


func _volume_block_rect(i: int) -> Rect2:
	return Rect2(990 + i * 51, 514, 44, 44)


# --- Input --------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	# Popup update (lapisan di atas menu) yang menerima sentuhan.
	if update_checker != null and update_checker.is_popup_visible():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_on_key(event.physical_keycode)
	elif event is InputEventScreenTouch and event.pressed:
		_on_tap(event.position)
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		_on_tap(event.position)
	elif event is InputEventMouseMotion:
		_on_hover(event.position)


func _on_key(key: Key) -> void:
	match screen:
		"title":
			if key in [KEY_UP, KEY_W]:
				sel = (sel + ITEMS.size() - 1) % ITEMS.size()
			elif key in [KEY_DOWN, KEY_S]:
				sel = (sel + 1) % ITEMS.size()
			elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				_activate(sel)
				get_viewport().set_input_as_handled()
		"setting":
			if key in [KEY_UP, KEY_W]:
				setting_row = (setting_row + 2) % 3
			elif key in [KEY_DOWN, KEY_S]:
				setting_row = (setting_row + 1) % 3
			elif key in [KEY_LEFT, KEY_A]:
				_adjust_setting(-1)
			elif key in [KEY_RIGHT, KEY_D]:
				_adjust_setting(1)
			elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				if setting_row == 2:
					show_title()
				else:
					_adjust_setting(1)
				get_viewport().set_input_as_handled()
			elif key == KEY_ESCAPE:
				show_title()
		_:  # vs, about
			if key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
				show_title()
				get_viewport().set_input_as_handled()
	queue_redraw()


func _activate(i: int) -> void:
	sel = i
	_flash(button_rect(i))
	match ITEMS[i]:
		"START":
			start_requested.emit()
		"VS ONLINE":
			open_screen("vs")
		"SETTING":
			open_screen("setting")
		"ABOUT":
			open_screen("about")


func _adjust_setting(dir: int) -> void:
	if setting_row == 0:
		music_enabled = not music_enabled
	elif setting_row == 1:
		music_volume_level = clampi(music_volume_level + dir, 0, 10)
	else:
		return
	settings_changed.emit(music_enabled, music_volume_level)
	queue_redraw()


func _on_tap(pos: Vector2) -> void:
	match screen:
		"title":
			for i in range(ITEMS.size()):
				if button_rect(i).grow(10).has_point(pos):
					_activate(i)
					return
		"setting":
			if _back_rect().grow(10).has_point(pos):
				_flash(_back_rect())
				show_title()
			elif _music_chip_rect(true).grow(8).has_point(pos):
				setting_row = 0
				if not music_enabled:
					_adjust_setting(1)
			elif _music_chip_rect(false).grow(8).has_point(pos):
				setting_row = 0
				if music_enabled:
					_adjust_setting(1)
			else:
				var hit_block := false
				for i in range(10):
					if _volume_block_rect(i).grow(6).has_point(pos):
						hit_block = true
						setting_row = 1
						# Ketuk blok pertama saat level 1 = matikan volume.
						var level := 0 if (i == 0 and music_volume_level == 1) \
							else i + 1
						if level != music_volume_level:
							music_volume_level = level
							settings_changed.emit(music_enabled,
								music_volume_level)
						break
				if not hit_block:
					for row in range(2):
						if _setting_row_rect(row).has_point(pos):
							setting_row = row
		_:  # vs, about
			if _back_rect().grow(10).has_point(pos):
				_flash(_back_rect())
				show_title()
	queue_redraw()


func _on_hover(pos: Vector2) -> void:
	if screen == "title":
		for i in range(ITEMS.size()):
			if button_rect(i).has_point(pos):
				sel = i
	elif screen == "setting":
		for row in range(2):
			if _setting_row_rect(row).has_point(pos):
				setting_row = row
		if _back_rect().has_point(pos):
			setting_row = 2
	queue_redraw()


func _flash(rect: Rect2) -> void:
	_pressed_rect = rect
	_pressed_until = Time.get_ticks_msec() / 1000.0 + 0.15


# --- Gambar -------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1920, 1080), BG)
	_draw_frame()
	match screen:
		"title":
			_draw_title()
		"vs":
			_draw_vs()
		"setting":
			_draw_setting()
		"about":
			_draw_about()


func _draw_frame() -> void:
	var r := Rect2(24, 24, 1872, 1032)
	draw_line(r.position, Vector2(r.end.x, r.position.y), FRAME_LIGHT, 6)
	draw_line(r.position, Vector2(r.position.x, r.end.y), FRAME_LIGHT, 6)
	draw_line(Vector2(r.position.x, r.end.y), r.end, FRAME_DARK, 6)
	draw_line(Vector2(r.end.x, r.position.y), r.end, FRAME_DARK, 6)
	for corner in [r.position, Vector2(r.end.x - 24, r.position.y),
			Vector2(r.position.x, r.end.y - 24), r.end - Vector2(24, 24)]:
		draw_rect(Rect2(corner, Vector2(24, 24)), GOLD)
		draw_rect(Rect2(corner + Vector2(6, 6), Vector2(12, 12)),
			Color("#b8860b"))


func _draw_title() -> void:
	_draw_emblem(Vector2(960, 158))
	_draw_tracked("STICKMAN", Vector2(960, 292), 104, 10,
		Color.WHITE, BLUE)
	_draw_streak(352)
	_draw_gradient_word("DUEL", Vector2(960, 492), 156, 26)
	for i in range(ITEMS.size()):
		_draw_button(button_rect(i), ITEMS[i], i == sel)
	_draw_footer("SENTUH / PANAH: PILIH")


func _draw_panel_screen(heading: String) -> void:
	_draw_streak(208)
	_draw_gradient_word(heading, Vector2(960, 172), 78, 14)
	var panel := _panel_rect()
	draw_rect(panel, PANEL_BG)
	draw_rect(panel, FRAME_DARK, false, 4)
	_draw_button(_back_rect(), "KEMBALI",
		screen != "setting" or setting_row == 2)


func _draw_vs() -> void:
	_draw_panel_screen("VS ONLINE")
	_draw_label("SEGERA HADIR", Vector2(960, 400), 56, GOLD)
	_draw_label("Mode VS ONLINE belum bisa dimainkan di game ini.",
		Vector2(960, 486), 36, Color(1, 1, 1, 0.92))
	_draw_label("Daftar turnamen dan pantau pengumumannya di:",
		Vector2(960, 552), 36, Color(1, 1, 1, 0.92))
	_draw_label("powerx99.github.io/stickman-duel", Vector2(960, 636),
		44, BLUE_LIGHT)
	_draw_footer("ESC / KEMBALI: MENU UTAMA")


func _draw_about() -> void:
	_draw_panel_screen("ABOUT")
	_draw_label("STICKMAN DUEL", Vector2(960, 356), 52, GOLD)
	_draw_label("VER " + UpdateChecker.VERSION, Vector2(960, 420), 34,
		Color(1, 1, 1, 0.85))
	_draw_label("DUEL STICKMAN", Vector2(960, 492), 44, Color.WHITE)
	_draw_label("DIBUAT OLEH", Vector2(960, 562), 30, GREY_TEXT)
	_draw_label("POWER X99", Vector2(960, 618), 44, BLUE_LIGHT)
	_draw_label("Keyboard: A/D jalan, W lompat, S jongkok, M musik, Esc menu",
		Vector2(960, 700), 30, Color(1, 1, 1, 0.75))
	_draw_label("Sentuh: tombol di layar, MENU untuk kembali",
		Vector2(960, 748), 30, Color(1, 1, 1, 0.75))
	_draw_footer("ESC / KEMBALI: MENU UTAMA")


func _draw_setting() -> void:
	_draw_panel_screen("SETTING")
	# Baris MUSIK: NYALA / MATI.
	_draw_setting_band(0)
	_draw_label_left("MUSIK", Vector2(470, 406), 40, Color.WHITE)
	_draw_chip(_music_chip_rect(true), "NYALA", music_enabled)
	_draw_chip(_music_chip_rect(false), "MATI", not music_enabled)
	# Baris VOLUME MUSIK: sepuluh blok, yang menyala emas.
	_draw_setting_band(1)
	_draw_label_left("VOLUME MUSIK", Vector2(470, 536), 40, Color.WHITE)
	for i in range(10):
		var lit := i < music_volume_level
		var col := GOLD if lit else Color(1, 1, 1, 0.16)
		if lit and i >= 8:
			col = ORANGE
		draw_rect(_volume_block_rect(i), col)
	_draw_label("Pengaturan tersimpan otomatis. Kiri/kanan untuk mengubah.",
		Vector2(960, 720), 30, Color(1, 1, 1, 0.65))
	_draw_footer("PANAH: PILIH   KIRI/KANAN: UBAH")


func _draw_setting_band(row: int) -> void:
	var rect := _setting_row_rect(row)
	if setting_row == row:
		draw_rect(rect, BLUE)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, 6)), BLUE_LIGHT)
		draw_rect(Rect2(rect.position, Vector2(18, rect.size.y)), GOLD)
		draw_rect(Rect2(Vector2(rect.end.x - 18, rect.position.y),
			Vector2(18, rect.size.y)), GOLD)
	else:
		draw_rect(rect, BTN_IDLE)
		draw_rect(rect, Color("#2a2f42"), false, 3)


func _draw_chip(rect: Rect2, text: String, active: bool) -> void:
	if active:
		draw_rect(rect, GOLD)
		_draw_label(text, rect.get_center(), 34, Color("#1a1405"))
	else:
		draw_rect(rect, Color(0, 0, 0, 0.35))
		draw_rect(rect, Color(1, 1, 1, 0.35), false, 3)
		_draw_label(text, rect.get_center(), 34, Color(1, 1, 1, 0.75))


func _draw_button(rect: Rect2, text: String, selected: bool) -> void:
	var pressed := rect == _pressed_rect \
		and Time.get_ticks_msec() / 1000.0 < _pressed_until
	if selected:
		draw_rect(rect, ORANGE if pressed else BLUE)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, 6)), BLUE_LIGHT)
		draw_rect(Rect2(rect.position, Vector2(18, rect.size.y)), GOLD)
		draw_rect(Rect2(Vector2(rect.end.x - 18, rect.position.y),
			Vector2(18, rect.size.y)), GOLD)
		_draw_label(text, rect.get_center(), 42, Color.WHITE)
		if int(_blink / 0.25) % 2 == 0:
			var cy := rect.get_center().y
			draw_colored_polygon(PackedVector2Array([
				Vector2(rect.position.x - 52, cy - 20),
				Vector2(rect.position.x - 52, cy + 20),
				Vector2(rect.position.x - 20, cy)]), GOLD)
			draw_colored_polygon(PackedVector2Array([
				Vector2(rect.end.x + 52, cy - 20),
				Vector2(rect.end.x + 52, cy + 20),
				Vector2(rect.end.x + 20, cy)]), GOLD)
	else:
		draw_rect(rect, BTN_IDLE)
		draw_rect(rect, Color("#2a2f42"), false, 3)
		_draw_label(text, rect.get_center(), 42, GREY_TEXT)


func _draw_footer(hint: String) -> void:
	_draw_label_left(hint, Vector2(64, 1002), 26, GREY_TEXT)
	_draw_label("POWER X99", Vector2(960, 1002), 28, GOLD_SOFT)
	_draw_label_right("VER " + UpdateChecker.VERSION,
		Vector2(1856, 1002), 26, GREY_TEXT)


func _draw_streak(y: float) -> void:
	# Garis merah miring berinti kuning/putih di belakang judul.
	draw_colored_polygon(PackedVector2Array([
		Vector2(430, y + 22), Vector2(1490, y - 14),
		Vector2(1490, y + 8), Vector2(430, y + 44)]), RED)
	draw_colored_polygon(PackedVector2Array([
		Vector2(520, y + 24), Vector2(1400, y - 4),
		Vector2(1400, y + 6), Vector2(520, y + 34)]), GOLD)
	draw_colored_polygon(PackedVector2Array([
		Vector2(640, y + 23), Vector2(1280, y + 2),
		Vector2(1280, y + 7), Vector2(640, y + 28)]), Color.WHITE)


func _draw_emblem(center: Vector2) -> void:
	_draw_sword(center, Vector2(-0.62, -0.78), GOLD_SOFT)
	_draw_sword(center, Vector2(0.62, -0.78), BLUE_LIGHT)


func _draw_sword(center: Vector2, dir: Vector2, blade: Color) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var tip := center + dir * 152.0
	draw_colored_polygon(PackedVector2Array([
		center + perp * 11.0, tip, center - perp * 11.0]), blade)
	draw_line(center, tip - dir * 18.0, Color(1, 1, 1, 0.55), 4)
	# Pelindung perak, gagang cokelat, pommel.
	draw_line(center - dir * 10.0 + perp * 42.0,
		center - dir * 10.0 - perp * 42.0, Color("#c7cede"), 14)
	draw_line(center - dir * 16.0, center - dir * 82.0,
		Color("#7a4a21"), 18)
	draw_circle(center - dir * 92.0, 13.0, GOLD)


func _word_width(text: String, size: int, tracking: float) -> float:
	var w := 0.0
	for ch in text:
		w += _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1,
			size).x + tracking
	return w - tracking


func _draw_tracked(text: String, center: Vector2, size: int,
		tracking: float, ink: Color, shadow: Color) -> void:
	var x := center.x - _word_width(text, size, tracking) / 2.0
	for ch in text:
		var cw := _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1,
			size).x
		if ch != " ":
			draw_string(_font, Vector2(x + 7, center.y + size * 0.36 + 7),
				ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, shadow)
			draw_string(_font, Vector2(x, center.y + size * 0.36), ch,
				HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
		x += cw + tracking


func _draw_gradient_word(text: String, center: Vector2, size: int,
		tracking: float) -> void:
	var x := center.x - _word_width(text, size, tracking) / 2.0
	var n := maxi(1, text.length() - 1)
	for i in range(text.length()):
		var ch := text[i]
		var cw := _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1,
			size).x
		if ch != " ":
			var ink := Color.WHITE.lerp(ORANGE, float(i) / float(n))
			draw_string(_font, Vector2(x + 7, center.y + size * 0.36 + 7),
				ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("#5e0f0a"))
			draw_string(_font, Vector2(x, center.y + size * 0.36), ch,
				HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
		x += cw + tracking


func _draw_label(text: String, center: Vector2, size: int,
		ink: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		size).x
	draw_string(_font, Vector2(center.x - w / 2.0, center.y + size * 0.36),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)


func _draw_label_left(text: String, center: Vector2, size: int,
		ink: Color) -> void:
	draw_string(_font, Vector2(center.x, center.y + size * 0.36), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)


func _draw_label_right(text: String, center: Vector2, size: int,
		ink: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		size).x
	draw_string(_font, Vector2(center.x - w, center.y + size * 0.36), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
