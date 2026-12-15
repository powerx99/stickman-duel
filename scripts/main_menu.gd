extends Control
## Menu game (v0.4 menu utama, v0.5 alur pertandingan dioptimalkan
## atas arahan kanzo: "optimalkan menu dulu, menu awal, menu
## pemilihan karakter, kemudian latar tempat bisa milih, setting
## waktu dan jumlah ronde").
##
## Alur: menu awal (START, VS ONLINE, SETTING, ABOUT) -> PILIH
## PETARUNG (P1 lalu COM, roster v6: Kaji, Udin, Zeton, Acak, Zeno,
## Yui; panel besar biru P1 / merah COM, pratinjau figur mocap asli)
## -> PILIH LATAR (Arena Gelap, Desa Jepang, Kota China, Kota Senja;
## arena turnamen tidak ditawarkan di mode normal) -> ATUR
## PERTANDINGAN (waktu ronde 30/60/90 detik, jumlah ronde 1/3/5)
## -> arena. SETTING juga memuat waktu + jumlah ronde yang sama.
## Gear belum dipilih di update ini (menyusul, aturan gear menu
## tetap berlaku nanti). Kata-kata panel, bawaan 60 detik/3 ronde,
## dan gambar latar adalah pilihan Muse untuk dinilai kanzo.
##
## Input: sentuh/klik target besar, panah/WASD + Enter/Spasi,
## Esc/KEMBALI mundur selangkah di semua layar. main.gd memegang
## keadaan menu/arena, musik, dan penyimpanan pengaturan/pilihan.

signal match_started
signal settings_changed(music_enabled: bool, music_volume_level: int,
	round_time: int, round_count: int)
signal selection_changed(p1_id: String, com_id: String, stage_id: String)
signal stage_preview(stage_id: String)

const UpdateChecker := preload("res://scripts/update_checker.gd")
const Characters := preload("res://scripts/characters.gd")
const StageArt := preload("res://scripts/stage_art.gd")

const ITEMS := ["START", "VS ONLINE", "SETTING", "ABOUT"]
const TIME_OPTIONS := [30, 60, 90]
const ROUND_OPTIONS := [1, 3, 5]
const BG := Color("#0c0d12")
const FRAME_LIGHT := Color("#8089a0")
const FRAME_DARK := Color("#4a5063")
const GOLD := Color("#ffd23f")
const GOLD_SOFT := Color("#ffd166")
const BLUE := Color("#2a6fd0")
const BLUE_LIGHT := Color("#7fd8ff")
const BLUE_DARK := Color("#143a78")
const RED := Color("#c8321e")
const RED_LIGHT := Color("#ff5a36")
const RED_DARK := Color("#6e1a10")
const BTN_IDLE := Color("#161a26")
const PANEL_BG := Color("#12151f")
const GREY_TEXT := Color("#8089a0")
const STREAK_RED := Color("#ff3b2e")
const ORANGE := Color("#ff7a1a")

var screen := "title"  # title, vs, setting, about, character, stage, rules
var sel := 0           # tombol judul terpilih 0..3
var setting_row := 0   # 0 musik, 1 volume, 2 waktu, 3 ronde, 4 kembali
var music_enabled := true
var music_volume_level := 6  # 0..10, disinkronkan main.gd
var sfx_volume_db := -8.0
var round_time := 60
var round_count := 3
var p1_id := "kaji"
var com_id := "acak"
var stage_id := "arena"
var char_phase := "p1"  # p1, com
var char_cursor := 0
var stage_cursor := 0
var rules_row := 0      # 0 waktu, 1 ronde, 2 mulai, 3 kembali
var update_checker  # untuk menahan input saat popup update tampil

var _font: Font
var _blink := 0.0
var _pressed_rect := Rect2()
var _pressed_until := 0.0
var _preview_l: Node2D
var _preview_r: Node2D
var _sfx_move: AudioStreamPlayer
var _sfx_pick: AudioStreamPlayer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()
	_preview_l = _make_preview(1)
	_preview_r = _make_preview(-1)
	_sfx_move = _make_sfx("res://audio/ui/ui-gerak.wav")
	_sfx_pick = _make_sfx("res://audio/ui/ui-pilih.wav")


func _make_preview(facing: int) -> Node2D:
	var fig := Node2D.new()
	fig.set_script(preload("res://scripts/figure.gd"))
	fig.idle_only = true
	fig.standalone_facing = facing
	fig.scale = Vector2(0.92, 0.92)
	fig.visible = false
	add_child(fig)
	return fig


func _make_sfx(path: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = load(path)
	player.volume_db = sfx_volume_db
	add_child(player)
	return player


func play_ui(pick: bool) -> void:
	var player := _sfx_pick if pick else _sfx_move
	if player != null and player.stream != null:
		player.volume_db = sfx_volume_db
		player.play()


func show_title() -> void:
	screen = "title"
	sel = 0
	queue_redraw()


func open_screen(name: String) -> void:
	screen = name
	match name:
		"setting":
			setting_row = 0
		"character":
			char_phase = "p1"
			char_cursor = maxi(0, Characters.ORDER.find(p1_id))
		"stage":
			stage_cursor = maxi(0, StageArt.ORDER.find(stage_id))
			stage_preview.emit(stage_id)
		"rules":
			rules_row = 2
	queue_redraw()


func _process(delta: float) -> void:
	_sync_previews()
	if not visible:
		return
	_blink += delta
	queue_redraw()  # panah emas berkedip tiap 0.25 detik


func _sync_previews() -> void:
	var show := visible and screen == "character"
	for fig in [_preview_l, _preview_r]:
		if fig != null:
			fig.visible = show
			fig.set_physics_process(show)
	if not show:
		return
	var left_id: String = Characters.ORDER[char_cursor] \
		if char_phase == "p1" else p1_id
	var right_id: String = Characters.ORDER[char_cursor] \
		if char_phase == "com" else com_id
	_preview_l.position = Vector2(314, 692)
	_preview_r.position = Vector2(1606, 692)
	_preview_l.visible = left_id != "acak"
	_preview_r.visible = right_id != "acak"
	if _preview_l.character_id != left_id:
		_preview_l.set_character(left_id)
	if _preview_r.character_id != right_id:
		_preview_r.set_character(right_id)


# --- Geometri (ruang desain 1920x1080) ----------------------------------

func button_rect(i: int) -> Rect2:
	return Rect2(672, 636 + i * 84, 576, 66)


func _back_rect() -> Rect2:
	return Rect2(672, 856, 576, 66)


func _panel_rect() -> Rect2:
	return Rect2(330, 246, 1260, 574)


func _setting_row_rect(row: int) -> Rect2:
	return Rect2(410, 272 + row * 108, 1100, 88)


func _music_chip_rect(on: bool) -> Rect2:
	return Rect2(1010 if on else 1240, 288, 200, 56)


func _volume_block_rect(i: int) -> Rect2:
	return Rect2(990 + i * 51, 402, 44, 44)


func _setting_chip_rect(row: int, i: int) -> Rect2:
	return Rect2(990 + i * 166, 272 + row * 108 + 16, 150, 56)


func char_slot_rect(i: int) -> Rect2:
	return Rect2(622 + (i % 3) * 230, 486 + (i / 3) * 152, 216, 138)


func _char_back_rect() -> Rect2:
	return Rect2(750, 806, 420, 72)


func stage_item_rect(i: int) -> Rect2:
	return Rect2(96, 300 + i * 132, 500, 118)


func _stage_preview_rect() -> Rect2:
	return Rect2(660, 210, 1164, 655)


func _stage_next_rect() -> Rect2:
	return Rect2(660, 890, 1164, 76)


func _stage_back_rect() -> Rect2:
	return Rect2(96, 890, 500, 76)


func _rules_row_rect(row: int) -> Rect2:
	return Rect2(420, 392 + row * 142, 1080, 112)


func _rules_chip_rect(row: int, i: int) -> Rect2:
	return Rect2(850 + i * 224, 392 + row * 142 + 24, 208, 64)


func _rules_start_rect() -> Rect2:
	return Rect2(760, 836, 740, 84)


func _rules_back_rect() -> Rect2:
	return Rect2(420, 836, 280, 84)


# --- Input ----------------------------------------------------------------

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


func _confirm_key(key: Key) -> bool:
	return key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]


func _on_key(key: Key) -> void:
	match screen:
		"title":
			if key in [KEY_UP, KEY_W]:
				sel = (sel + ITEMS.size() - 1) % ITEMS.size()
				play_ui(false)
			elif key in [KEY_DOWN, KEY_S]:
				sel = (sel + 1) % ITEMS.size()
				play_ui(false)
			elif _confirm_key(key):
				_activate(sel)
				get_viewport().set_input_as_handled()
		"setting":
			if key in [KEY_UP, KEY_W]:
				setting_row = (setting_row + 4) % 5
				play_ui(false)
			elif key in [KEY_DOWN, KEY_S]:
				setting_row = (setting_row + 1) % 5
				play_ui(false)
			elif key in [KEY_LEFT, KEY_A]:
				_adjust_setting(-1)
			elif key in [KEY_RIGHT, KEY_D]:
				_adjust_setting(1)
			elif _confirm_key(key):
				if setting_row == 4:
					show_title()
				else:
					_adjust_setting(1)
				get_viewport().set_input_as_handled()
			elif key == KEY_ESCAPE:
				show_title()
		"character":
			if key in [KEY_LEFT, KEY_A]:
				_move_char_cursor(-1)
			elif key in [KEY_RIGHT, KEY_D]:
				_move_char_cursor(1)
			elif key in [KEY_UP, KEY_W]:
				_move_char_cursor(-3)
			elif key in [KEY_DOWN, KEY_S]:
				_move_char_cursor(3)
			elif _confirm_key(key):
				_confirm_character()
				get_viewport().set_input_as_handled()
			elif key == KEY_ESCAPE:
				_char_back()
		"stage":
			if key in [KEY_UP, KEY_W, KEY_LEFT, KEY_A]:
				_move_stage_cursor(-1)
			elif key in [KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D]:
				_move_stage_cursor(1)
			elif _confirm_key(key):
				_confirm_stage()
				get_viewport().set_input_as_handled()
			elif key == KEY_ESCAPE:
				_stage_back()
		"rules":
			if key in [KEY_UP, KEY_W]:
				rules_row = (rules_row + 3) % 4
				play_ui(false)
			elif key in [KEY_DOWN, KEY_S]:
				rules_row = (rules_row + 1) % 4
				play_ui(false)
			elif key in [KEY_LEFT, KEY_A]:
				_adjust_rules(-1)
			elif key in [KEY_RIGHT, KEY_D]:
				_adjust_rules(1)
			elif _confirm_key(key):
				if rules_row == 2:
					_start_match()
				elif rules_row == 3:
					open_screen("stage")
				else:
					_adjust_rules(1)
				get_viewport().set_input_as_handled()
			elif key == KEY_ESCAPE:
				open_screen("stage")
		_:  # vs, about
			if _confirm_key(key) or key == KEY_ESCAPE:
				show_title()
				get_viewport().set_input_as_handled()
	queue_redraw()


func _activate(i: int) -> void:
	sel = i
	_flash(button_rect(i))
	play_ui(true)
	match ITEMS[i]:
		"START":
			open_screen("character")
		"VS ONLINE":
			open_screen("vs")
		"SETTING":
			open_screen("setting")
		"ABOUT":
			open_screen("about")


func _emit_settings() -> void:
	settings_changed.emit(music_enabled, music_volume_level,
		round_time, round_count)


func _cycle(options: Array, value: int, dir: int) -> int:
	var i := options.find(value)
	if i < 0:
		i = 0
	return int(options[(i + dir + options.size()) % options.size()])


func _adjust_setting(dir: int) -> void:
	match setting_row:
		0:
			music_enabled = not music_enabled
		1:
			music_volume_level = clampi(music_volume_level + dir, 0, 10)
		2:
			round_time = _cycle(TIME_OPTIONS, round_time, dir)
		3:
			round_count = _cycle(ROUND_OPTIONS, round_count, dir)
		_:
			return
	play_ui(false)
	_emit_settings()
	queue_redraw()


func _adjust_rules(dir: int) -> void:
	if rules_row == 0:
		round_time = _cycle(TIME_OPTIONS, round_time, dir)
	elif rules_row == 1:
		round_count = _cycle(ROUND_OPTIONS, round_count, dir)
	else:
		return
	play_ui(false)
	_emit_settings()
	queue_redraw()


func _move_char_cursor(step: int) -> void:
	char_cursor = (char_cursor + step + Characters.ORDER.size()) \
		% Characters.ORDER.size()
	play_ui(false)


func _confirm_character() -> void:
	play_ui(true)
	_flash(char_slot_rect(char_cursor))
	if char_phase == "p1":
		p1_id = Characters.ORDER[char_cursor]
		selection_changed.emit(p1_id, com_id, stage_id)
		char_phase = "com"
		char_cursor = maxi(0, Characters.ORDER.find(com_id))
	else:
		com_id = Characters.ORDER[char_cursor]
		selection_changed.emit(p1_id, com_id, stage_id)
		open_screen("stage")
	queue_redraw()


func _char_back() -> void:
	play_ui(false)
	if char_phase == "com":
		char_phase = "p1"
		char_cursor = maxi(0, Characters.ORDER.find(p1_id))
	else:
		show_title()
	queue_redraw()


func _move_stage_cursor(step: int) -> void:
	stage_cursor = (stage_cursor + step + StageArt.ORDER.size()) \
		% StageArt.ORDER.size()
	stage_id = StageArt.ORDER[stage_cursor]
	play_ui(false)
	stage_preview.emit(stage_id)
	selection_changed.emit(p1_id, com_id, stage_id)


func _confirm_stage() -> void:
	play_ui(true)
	stage_id = StageArt.ORDER[stage_cursor]
	selection_changed.emit(p1_id, com_id, stage_id)
	open_screen("rules")


func _stage_back() -> void:
	play_ui(false)
	stage_preview.emit("arena")  # musik menu lagi
	screen = "character"
	char_phase = "com"
	char_cursor = maxi(0, Characters.ORDER.find(com_id))
	queue_redraw()


func _start_match() -> void:
	play_ui(true)
	_flash(_rules_start_rect())
	match_started.emit()


func _on_tap(pos: Vector2) -> void:
	match screen:
		"title":
			for i in range(ITEMS.size()):
				if button_rect(i).grow(10).has_point(pos):
					_activate(i)
					return
		"setting":
			_tap_setting(pos)
		"character":
			if _char_back_rect().grow(10).has_point(pos):
				_char_back()
				return
			for i in range(Characters.ORDER.size()):
				if char_slot_rect(i).grow(6).has_point(pos):
					char_cursor = i
					_confirm_character()
					return
		"stage":
			if _stage_back_rect().grow(10).has_point(pos):
				_stage_back()
				return
			if _stage_next_rect().grow(10).has_point(pos) \
					or _stage_preview_rect().has_point(pos):
				_confirm_stage()
				return
			for i in range(StageArt.ORDER.size()):
				if stage_item_rect(i).grow(6).has_point(pos):
					if i != stage_cursor:
						stage_cursor = i
						stage_id = StageArt.ORDER[i]
						play_ui(false)
						stage_preview.emit(stage_id)
						selection_changed.emit(p1_id, com_id, stage_id)
					return
		"rules":
			if _rules_start_rect().grow(10).has_point(pos):
				rules_row = 2
				_start_match()
				return
			if _rules_back_rect().grow(10).has_point(pos):
				open_screen("stage")
				return
			for row in range(2):
				for i in range(3):
					if _rules_chip_rect(row, i).grow(6).has_point(pos):
						rules_row = row
						if row == 0:
							round_time = TIME_OPTIONS[i]
						else:
							round_count = ROUND_OPTIONS[i]
						play_ui(false)
						_emit_settings()
						queue_redraw()
						return
				if _rules_row_rect(row).has_point(pos):
					rules_row = row
		_:  # vs, about
			if _back_rect().grow(10).has_point(pos):
				_flash(_back_rect())
				show_title()
	queue_redraw()


func _tap_setting(pos: Vector2) -> void:
	if _back_rect().grow(10).has_point(pos):
		_flash(_back_rect())
		show_title()
		return
	if _music_chip_rect(true).grow(8).has_point(pos):
		setting_row = 0
		if not music_enabled:
			_adjust_setting(1)
		return
	if _music_chip_rect(false).grow(8).has_point(pos):
		setting_row = 0
		if music_enabled:
			_adjust_setting(1)
		return
	for i in range(10):
		if _volume_block_rect(i).grow(6).has_point(pos):
			setting_row = 1
			var level := 0 if (i == 0 and music_volume_level == 1) else i + 1
			if level != music_volume_level:
				music_volume_level = level
				play_ui(false)
				_emit_settings()
			return
	for row in [2, 3]:
		for i in range(3):
			if _setting_chip_rect(row, i).grow(6).has_point(pos):
				setting_row = row
				if row == 2:
					round_time = TIME_OPTIONS[i]
				else:
					round_count = ROUND_OPTIONS[i]
				play_ui(false)
				_emit_settings()
				return
	for row in range(4):
		if _setting_row_rect(row).has_point(pos):
			setting_row = row


func _on_hover(pos: Vector2) -> void:
	match screen:
		"title":
			for i in range(ITEMS.size()):
				if button_rect(i).has_point(pos):
					sel = i
		"setting":
			for row in range(4):
				if _setting_row_rect(row).has_point(pos):
					setting_row = row
			if _back_rect().has_point(pos):
				setting_row = 4
		"character":
			for i in range(Characters.ORDER.size()):
				if char_slot_rect(i).has_point(pos):
					char_cursor = i
		"stage":
			for i in range(StageArt.ORDER.size()):
				if stage_item_rect(i).has_point(pos) and i != stage_cursor:
					stage_cursor = i
					stage_id = StageArt.ORDER[i]
					stage_preview.emit(stage_id)
					selection_changed.emit(p1_id, com_id, stage_id)
		"rules":
			for row in range(2):
				if _rules_row_rect(row).has_point(pos):
					rules_row = row
			if _rules_start_rect().has_point(pos):
				rules_row = 2
			elif _rules_back_rect().has_point(pos):
				rules_row = 3
	queue_redraw()


func _flash(rect: Rect2) -> void:
	_pressed_rect = rect
	_pressed_until = Time.get_ticks_msec() / 1000.0 + 0.15


# --- Gambar ---------------------------------------------------------------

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
		"character":
			_draw_character()
		"stage":
			_draw_stage()
		"rules":
			_draw_rules()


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


func _draw_heading(heading: String) -> void:
	_draw_streak(150)
	_draw_gradient_word(heading, Vector2(960, 116), 72, 12)


func _draw_panel_screen(heading: String) -> void:
	_draw_heading(heading)
	var panel := _panel_rect()
	draw_rect(panel, PANEL_BG)
	draw_rect(panel, FRAME_DARK, false, 4)
	_draw_button(_back_rect(), "KEMBALI",
		screen != "setting" or setting_row == 4)


func _draw_vs() -> void:
	_draw_panel_screen("VS ONLINE")
	_draw_label("SEGERA HADIR", Vector2(960, 420), 56, GOLD)
	_draw_label("Mode VS ONLINE belum bisa dimainkan di game ini.",
		Vector2(960, 506), 36, Color(1, 1, 1, 0.92))
	_draw_label("Daftar turnamen dan pantau pengumumannya di:",
		Vector2(960, 572), 36, Color(1, 1, 1, 0.92))
	_draw_label("powerx99.github.io/stickman-duel", Vector2(960, 656),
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
	_draw_label("START: pilih petarung, latar, waktu dan ronde",
		Vector2(960, 700), 30, Color(1, 1, 1, 0.75))
	_draw_label("Di arena: A/D jalan, W lompat, S jongkok, M musik, Esc menu",
		Vector2(960, 736), 30, Color(1, 1, 1, 0.75))
	_draw_label("Serang: tombol kombat per karakter / J K L U I, H tangkis, Spasi hindar",
		Vector2(960, 784), 30, Color(1, 1, 1, 0.75))
	_draw_footer("ESC / KEMBALI: MENU UTAMA")


func _draw_setting() -> void:
	_draw_panel_screen("SETTING")
	_draw_setting_band(0)
	_draw_label_left("MUSIK", Vector2(470, 316), 40, Color.WHITE)
	_draw_chip(_music_chip_rect(true), "NYALA", music_enabled)
	_draw_chip(_music_chip_rect(false), "MATI", not music_enabled)
	_draw_setting_band(1)
	_draw_label_left("VOLUME MUSIK", Vector2(470, 424), 40, Color.WHITE)
	for i in range(10):
		var lit := i < music_volume_level
		var col := GOLD if lit else Color(1, 1, 1, 0.16)
		if lit and i >= 8:
			col = ORANGE
		draw_rect(_volume_block_rect(i), col)
	_draw_setting_band(2)
	_draw_label_left("WAKTU RONDE", Vector2(470, 532), 40, Color.WHITE)
	for i in range(3):
		_draw_chip(_setting_chip_rect(2, i),
			"%d DTK" % TIME_OPTIONS[i], round_time == TIME_OPTIONS[i])
	_draw_setting_band(3)
	_draw_label_left("JUMLAH RONDE", Vector2(470, 640), 40, Color.WHITE)
	for i in range(3):
		_draw_chip(_setting_chip_rect(3, i),
			str(ROUND_OPTIONS[i]), round_count == ROUND_OPTIONS[i])
	_draw_label("Pengaturan tersimpan otomatis. Kiri/kanan untuk mengubah.",
		Vector2(960, 766), 30, Color(1, 1, 1, 0.65))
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


# --- PILIH PETARUNG -------------------------------------------------------

func _draw_character() -> void:
	_draw_heading("PILIH PETARUNG")
	var left_id: String = Characters.ORDER[char_cursor] \
		if char_phase == "p1" else p1_id
	var right_id: String = Characters.ORDER[char_cursor] \
		if char_phase == "com" else com_id
	_draw_fighter_panel(true, left_id, char_phase == "p1")
	_draw_fighter_panel(false, right_id, char_phase == "com")
	# Tengah: giliran memilih + VS.
	_draw_label("P1 PILIH PETARUNG" if char_phase == "p1"
		else "COM PILIH PETARUNG", Vector2(960, 224), 38,
		BLUE_LIGHT if char_phase == "p1" else RED_LIGHT)
	_draw_gradient_word("VS", Vector2(960, 356), 110, 10)
	_draw_label("Sentuh petarungnya, atau panah + Enter",
		Vector2(960, 430), 26, Color(1, 1, 1, 0.65))
	for i in range(Characters.ORDER.size()):
		_draw_char_slot(i)
	_draw_button(_char_back_rect(), "KEMBALI", false)
	_draw_footer("ESC: KEMBALI")


func _draw_fighter_panel(left: bool, id: String, active: bool) -> void:
	var panel := Rect2(64, 300, 500, 430) if left \
		else Rect2(1356, 300, 500, 430)
	var dark := BLUE_DARK if left else RED_DARK
	var light := BLUE_LIGHT if left else RED_LIGHT
	var mid := BLUE if left else RED
	draw_rect(panel, dark)
	draw_rect(Rect2(panel.position, Vector2(panel.size.x, 10)), light)
	draw_rect(panel, light if active else FRAME_DARK, false,
		6 if active else 3)
	# Dua huruf awal nama besar samar di belakang figur.
	var d: Dictionary = Characters.data(id)
	_draw_label(String(d["name"]).substr(0, 2),
		panel.get_center() + Vector2(0, -60), 240,
		Color(1, 1, 1, 0.10))
	# Tag P1/COM di sudut luar atas.
	var tag := Rect2(panel.position.x + 18, panel.position.y + 22, 92, 48) \
		if left else Rect2(panel.end.x - 110, panel.position.y + 22, 92, 48)
	draw_rect(tag, mid)
	_draw_label("P1" if left else "COM", tag.get_center(), 32, Color.WHITE)
	if id == "acak":
		_draw_label("?", panel.get_center() + Vector2(0, -30), 300, GOLD)
	if not active:
		# Sisi yang sudah terkunci: lencana SIAP.
		var badge := Rect2(panel.end.x - 198, panel.position.y + 22,
			180, 54) if left else Rect2(panel.position.x + 18,
			panel.position.y + 22, 180, 54)
		draw_rect(badge, GOLD)
		_draw_label("SIAP", badge.get_center(), 34, Color("#1a1405"))
	# Plat nama + detail di bawah panel.
	var plate := Rect2(panel.position.x, 742, 500, 64)
	draw_rect(plate, PANEL_BG)
	draw_rect(Rect2(plate.position, Vector2(plate.size.x, 6)), light)
	_draw_label(String(d["name"]), plate.get_center(), 44, Color.WHITE)
	var rows := [["HP", str(int(d["hp"])) if id != "acak" else "?"],
		["GAYA", String(d["gaya"])], ["SENJATA", String(d["senjata"])]]
	for r in range(3):
		var y := 852.0 + r * 52.0
		var chip := Rect2(panel.position.x, y - 24, 150, 42)
		draw_rect(chip, mid)
		_draw_label(rows[r][0], chip.get_center(), 26, Color.WHITE)
		_draw_label_left(rows[r][1], Vector2(panel.position.x + 176, y),
			34, Color.WHITE)


func _draw_char_slot(i: int) -> void:
	var id: String = Characters.ORDER[i]
	var d: Dictionary = Characters.data(id)
	var rect := char_slot_rect(i)
	var selected := i == char_cursor
	draw_rect(rect, Color("#1b2030") if selected else BTN_IDLE)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 10)),
		d["accent"])
	if id == "acak":
		_draw_label("?", rect.get_center() + Vector2(0, -16), 84, GOLD)
	else:
		# Kepala mini berwarna karakter sebagai ikon slot.
		draw_circle(rect.get_center() + Vector2(0, -26), 30,
			d["head_fill"])
		draw_arc(rect.get_center() + Vector2(0, -26), 30, 0, TAU, 36,
			d["near"], 8, true)
		if id == "zeno":
			draw_circle(rect.get_center() + Vector2(-10, -28), 5,
				Color("#ff3b30"))
			draw_circle(rect.get_center() + Vector2(10, -28), 5,
				Color("#ff3b30"))
		elif id == "zeton":
			draw_arc(rect.get_center() + Vector2(0, -34), 28,
				PI * 1.05, PI * 1.95, 20, Color("#17120f"), 13, true)
		elif id == "yui":
			draw_arc(rect.get_center() + Vector2(0, -34), 29,
				PI * 0.95, PI * 2.05, 20, Color("#2a1d24"), 15, true)
	_draw_label(String(d["name"]),
		rect.get_center() + Vector2(0, 40), 34,
		Color.WHITE if selected else GREY_TEXT)
	if selected:
		var frame_col := GOLD if int(_blink / 0.25) % 2 == 0 \
			else Color.WHITE
		draw_rect(rect.grow(5), frame_col, false, 6)
		var tag := Rect2(rect.position.x + 6, rect.position.y + 16, 64, 36)
		draw_rect(tag, BLUE if char_phase == "p1" else RED)
		_draw_label("P1" if char_phase == "p1" else "COM",
			tag.get_center(), 24, Color.WHITE)


# --- PILIH LATAR ----------------------------------------------------------

func _draw_stage() -> void:
	_draw_heading("PILIH LATAR")
	for i in range(StageArt.ORDER.size()):
		var id: String = StageArt.ORDER[i]
		var rect := stage_item_rect(i)
		var selected := i == stage_cursor
		if selected:
			draw_rect(rect, BLUE)
			draw_rect(Rect2(rect.position, Vector2(rect.size.x, 6)),
				BLUE_LIGHT)
			draw_rect(Rect2(rect.position, Vector2(16, rect.size.y)), GOLD)
			draw_rect(Rect2(Vector2(rect.end.x - 16, rect.position.y),
				Vector2(16, rect.size.y)), GOLD)
		else:
			draw_rect(rect, BTN_IDLE)
			draw_rect(rect, Color("#2a2f42"), false, 3)
		_draw_label_left(StageArt.NAMES[id],
			rect.position + Vector2(44, 52), 40,
			Color.WHITE if selected else GREY_TEXT)
		_draw_label_left(_stage_music_note(id),
			rect.position + Vector2(44, 96), 26,
			Color(1, 1, 1, 0.65) if selected else GREY_TEXT)
	# Pratinjau besar + nama/deskripsi di pita bawahnya.
	var preview := _stage_preview_rect()
	StageArt.draw_stage(self, preview, stage_id, _blink, _font)
	draw_rect(preview, GOLD, false, 5)
	var band := Rect2(preview.position.x, preview.end.y - 104,
		preview.size.x, 104)
	draw_rect(band, Color(0.04, 0.04, 0.08, 0.86))
	_draw_label_left(StageArt.NAMES[stage_id],
		band.position + Vector2(36, 42), 42, GOLD)
	_draw_label_left(StageArt.DESCS[stage_id],
		band.position + Vector2(36, 82), 28, Color(1, 1, 1, 0.88))
	_draw_button(_stage_back_rect(), "KEMBALI", false)
	_draw_button(_stage_next_rect(), "LANJUT: ATUR PERTANDINGAN", true)
	_draw_footer("PANAH: PILIH LATAR   ENTER: LANJUT")


func _stage_music_note(id: String) -> String:
	match id:
		"jepang": return "Musik phonk melodi Jepang"
		"china": return "Musik hip hop melodi China"
		_: return "Musik phonk"


# --- ATUR PERTANDINGAN ----------------------------------------------------

func _draw_rules() -> void:
	_draw_heading("ATUR PERTANDINGAN")
	var panel := Rect2(360, 246, 1200, 550)
	draw_rect(panel, PANEL_BG)
	draw_rect(panel, FRAME_DARK, false, 4)
	_draw_label("%s  VS  %s  •  %s" % [Characters.display_name(p1_id),
		Characters.display_name(com_id), StageArt.NAMES[stage_id]],
		Vector2(960, 330), 42, GOLD)
	_draw_rules_row(0, "WAKTU RONDE")
	for i in range(3):
		_draw_chip(_rules_chip_rect(0, i), "%d DETIK" % TIME_OPTIONS[i],
			round_time == TIME_OPTIONS[i])
	_draw_rules_row(1, "JUMLAH RONDE")
	for i in range(3):
		_draw_chip(_rules_chip_rect(1, i), str(ROUND_OPTIONS[i]),
			round_count == ROUND_OPTIONS[i])
	_draw_button(_rules_back_rect(), "KEMBALI", rules_row == 3)
	_draw_button(_rules_start_rect(), "MULAI BERTARUNG", rules_row == 2)
	_draw_footer("PANAH: PILIH   KIRI/KANAN: UBAH")


func _draw_rules_row(row: int, label: String) -> void:
	var rect := _rules_row_rect(row)
	if rules_row == row:
		draw_rect(rect, BLUE)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, 6)), BLUE_LIGHT)
		draw_rect(Rect2(rect.position, Vector2(16, rect.size.y)), GOLD)
		draw_rect(Rect2(Vector2(rect.end.x - 16, rect.position.y),
			Vector2(16, rect.size.y)), GOLD)
	else:
		draw_rect(rect, BTN_IDLE)
		draw_rect(rect, Color("#2a2f42"), false, 3)
	_draw_label_left(label, rect.position + Vector2(48, 66), 40,
		Color.WHITE)


# --- Bagian bersama -------------------------------------------------------

func _draw_chip(rect: Rect2, text: String, active: bool) -> void:
	if active:
		draw_rect(rect, GOLD)
		_draw_label(text, rect.get_center(), 32, Color("#1a1405"))
	else:
		draw_rect(rect, Color(0, 0, 0, 0.35))
		draw_rect(rect, Color(1, 1, 1, 0.35), false, 3)
		_draw_label(text, rect.get_center(), 32, Color(1, 1, 1, 0.75))


func _draw_button(rect: Rect2, text: String, selected: bool) -> void:
	var pressed := rect == _pressed_rect \
		and Time.get_ticks_msec() / 1000.0 < _pressed_until
	var size := 42 if rect.size.x >= 500 else 36
	if selected:
		draw_rect(rect, ORANGE if pressed else BLUE)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, 6)), BLUE_LIGHT)
		draw_rect(Rect2(rect.position, Vector2(18, rect.size.y)), GOLD)
		draw_rect(Rect2(Vector2(rect.end.x - 18, rect.position.y),
			Vector2(18, rect.size.y)), GOLD)
		_draw_label(text, rect.get_center(), size, Color.WHITE)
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
		_draw_label(text, rect.get_center(), size, GREY_TEXT)


func _draw_footer(hint: String) -> void:
	_draw_label_left(hint, Vector2(64, 1026), 26, GREY_TEXT)
	_draw_label("POWER X99", Vector2(960, 1026), 28, GOLD_SOFT)
	_draw_label_right("VER " + UpdateChecker.VERSION,
		Vector2(1856, 1026), 26, GREY_TEXT)


func _draw_streak(y: float) -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(430, y + 22), Vector2(1490, y - 14),
		Vector2(1490, y + 8), Vector2(430, y + 44)]), STREAK_RED)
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
