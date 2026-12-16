extends Node2D
## Builds the game in code: menu flow first (scripts/main_menu.gd:
## menu awal -> pilih petarung P1/COM -> pilih latar -> atur waktu
## dan jumlah ronde), then the arena: tombol kombat PER KARAKTER
## (v0.6, scripts/combat.gd — damage/cooldown dari combat sheet,
## semua skill ber-cooldown dan tampil di tombol), COM bertarung
## dengan AI sederhana, HUD HP/timer/ronde, K.O. dan layar
## pemenang. Music (per-stage track) and the update checker live
## across all screens.

const FLOOR_Y := 920.0
const WALL_L := 110.0
const WALL_R := 1810.0
const P1_X := 560.0
const COM_X := 1360.0
const VFX := preload("res://scripts/vfx.gd")
const Characters := preload("res://scripts/characters.gd")
const Combat := preload("res://scripts/combat.gd")
const SFX_STREAMS := {
	"swing": preload("res://audio/combat/swing.wav"),
	"hit": preload("res://audio/combat/hit.wav"),
	"block": preload("res://audio/combat/block.wav"),
	"ko": preload("res://audio/combat/ko.wav"),
	"thump": preload("res://audio/combat/thump.wav"),
}
const StageArt := preload("res://scripts/stage_art.gd")
const TRACKS := {
	"phonk": preload("res://audio/musik-latar-phonk.mp3"),
	"jepang": preload("res://audio/musik-desa-jepang.mp3"),
	"china": preload("res://audio/musik-kota-china.mp3"),
}

var player: CharacterBody2D
var opponent: Node2D  # figur COM idle (scripts/figure.gd)
var opponent_label: Label
var shadow: Node2D
var opponent_shadow: Node2D
var camera: Camera2D
var music: AudioStreamPlayer
var touch_controls  # scripts/touch_controls.gd
var update_checker  # scripts/update_checker.gd
var main_menu  # scripts/main_menu.gd
var match_hud  # scripts/match_hud.gd
var screen_state := "menu"  # "menu" or "arena"
# Pilihan pertandingan terakhir (tersimpan, diingat antar buka game).
var p1_id := "kaji"
var com_id := "acak"
var stage_id := "arena"
var round_time := 60   # detik per ronde (bawaan Muse)
var round_count := 3   # jumlah ronde (bawaan Muse)
# Keadaan pertandingan berjalan.
var p1_fighter := "kaji"   # hasil resolve ACAK
var com_fighter := "udin"
var current_round := 1
var time_left := 60.0
var match_phase := "fight"  # fight, round_end, match_end
var _phase_timer := 0.0
var current_track := "phonk"
var _stage: Node2D
var _bounds: StaticBody2D
var _hint_layer: CanvasLayer
var _shake := 0.0  # current camera-shake amplitude in px, decays fast
var _hitstop_left := 0.0  # micro-freeze kombat pukulan berat (v0.9)
var _p1_airborne := false  # untuk debu mendarat
var combat_fx: Node2D  # scripts/combat_fx.gd
var _sfx_pool: Array[AudioStreamPlayer] = []
# --- Keadaan kombat v0.6 (sisi "p1" dan "com") ---
var hp := {"p1": 1000, "com": 900}
var wins := {"p1": 0, "com": 0}
var ai_enabled := true  # tes bisa mematikan AI COM
var _fight_time := 0.0
var _cd := {"p1": {}, "com": {}}        # move_id -> siap pada t
var _cd_total := {"p1": {}, "com": {}}  # move_id -> total cooldown
var _attack := {"p1": {}, "com": {}}
var _block_held := {"p1": false, "com": false}
var _dodge := {"p1": {"until": -1.0, "ready": 0.0, "success": false},
	"com": {"until": -1.0, "ready": 0.0, "success": false}}
var _hitstun_until := {"p1": 0.0, "com": 0.0}
var _counter_until := {"p1": -1.0, "com": -1.0}
var _tenang := {"p1": false, "com": false}
var _zeno_hits := {"p1": 0, "com": 0}
var _burn := {"p1": {"until": 0.0, "next": 0.0},
	"com": {"until": 0.0, "next": 0.0}}
var _ultimate_used := {"p1": false, "com": false}
var _ko_side := ""
var _banner_big := "WAKTU HABIS"
var _banner_small := ""
var _winner_id := ""
var _ai := {"think": 0.8, "move_dir": 0.0, "block_until": 0.0,
	"react_at": -1.0, "react": ""}

# Pengaturan musik (menu SETTING): tersimpan di user://, diterapkan
# langsung, dan tombol M / tombol sentuh MUSIK mengubah keadaan yang
# sama. Level 6 = -8 dB, volume latar sejak awal (pilihan Muse).
var settings_path := "user://settings.cfg"
var music_enabled := true
var music_volume_level := 6  # 0..10


func _ready() -> void:
	_setup_input()
	_load_settings()
	_build_camera()
	_stage = preload("res://scripts/stage.gd").new()
	add_child(_stage)
	_build_bounds()
	_build_player()
	_build_opponent()
	_build_shadow()
	_build_touch_controls()
	combat_fx = Node2D.new()
	combat_fx.set_script(preload("res://scripts/combat_fx.gd"))
	add_child(combat_fx)
	for i in range(6):
		var sp := AudioStreamPlayer.new()
		add_child(sp)
		_sfx_pool.append(sp)
	_build_hud()
	_build_update_checker()
	_build_hint()
	_build_music()
	_build_main_menu()
	show_menu()


func _process(delta: float) -> void:
	if screen_state != "arena":
		camera.offset = Vector2.ZERO
		return
	# Camera shake (VFX demo heavy hits): random offset, quick decay.
	if _shake > 0.05:
		camera.offset = Vector2(randf_range(-_shake, _shake),
			randf_range(-_shake, _shake) * 0.6)
		_shake *= exp(-7.0 * delta)
	else:
		camera.offset = Vector2.ZERO
		_shake = 0.0
	# Shadow follows the feet, shrinking/fading as the fighter jumps.
	var height := maxf(0.0, FLOOR_Y - player.position.y)
	var k := clampf(1.0 - height / 420.0, 0.35, 1.0)
	shadow.position = Vector2(player.position.x, FLOOR_Y + 14.0)
	shadow.scale = Vector2(k, k)
	shadow.modulate.a = 0.45 * k
	shadow.queue_redraw()
	opponent_shadow.position = Vector2(opponent.position.x, FLOOR_Y + 14.0)
	opponent_shadow.modulate.a = 0.45
	opponent_shadow.queue_redraw()
	_sync_touch_combat_state()
	_sync_hud()


func _physics_process(delta: float) -> void:
	# Timer ronde + kombat di physics supaya deterministik (60 tick/dtk).
	if screen_state != "arena":
		return
	if match_phase == "fight":
		if _hitstop_left > 0.0:
			# Hitstop sangat singkat: jam kombat/cooldown berhenti
			# bersama, jadi tidak ada yang desync.
			_hitstop_left -= delta
			return
		_fight_time += delta
		_update_landing_dust()
		_update_combat(delta)
		if match_phase == "fight":  # bisa berubah jadi K.O. di atas
			time_left = maxf(0.0, time_left - delta)
			if time_left <= 0.0:
				_on_time_up()
	elif match_phase == "round_end":
		_phase_timer -= delta
		_update_ko_pose(delta)
		if _phase_timer <= 0.0:
			current_round += 1
			_reset_round()
	elif match_phase == "match_end":
		_update_ko_pose(delta)


func _setup_input() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("jump", [KEY_W, KEY_UP])
	_add_action("crouch", [KEY_S, KEY_DOWN])
	_add_action("music_toggle", [KEY_M])


func _build_camera() -> void:
	camera = Camera2D.new()
	camera.position = Vector2(960, 540)
	add_child(camera)
	camera.make_current()


func add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


# --- VFX demo (temporary): fire each effect at Kaji so kanzo can see it.
# Real combat will call VFX.* from hit resolution instead of from here. ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_ESCAPE \
			and screen_state == "arena":
		show_menu()
	elif event.is_action_pressed("music_toggle"):
		toggle_music()
	elif screen_state == "arena" and match_phase == "fight" \
			and event is InputEventKey and event.pressed \
			and not event.echo:
		# Keyboard kombat: J/K/L/U/I serangan sesuai urutan tombol,
		# Spasi hindar, H/Shift tahan untuk tangkis (dibaca per frame).
		var keys := [KEY_J, KEY_K, KEY_L, KEY_U, KEY_I]
		var idx := keys.find(event.physical_keycode)
		if idx >= 0:
			var moves := Combat.moves(p1_fighter)
			if idx < moves.size():
				start_attack("p1", String(moves[idx]["id"]))
		elif event.physical_keycode == KEY_SPACE:
			start_dodge("p1")


## Point just in front of Kaji's guard fist, where a blow would land.
func _hit_point() -> Vector2:
	return player.position + Vector2(player.facing * 165.0, -295.0)


func demo_hit_flash() -> void:
	VFX.hit_flash(self, _hit_point(), VFX.DEFAULT_COLOR, 1.0,
		player.get_node("Figure"))


func demo_impact() -> void:
	VFX.impact(self, _hit_point(),
		Vector2(player.facing, -0.18), VFX.DEFAULT_COLOR, 1.0)


func demo_shockwave() -> void:
	VFX.shockwave(self, player.position, VFX.DEFAULT_COLOR, 1.0, true)
	add_shake(4.0)


func demo_heavy() -> void:
	# Big hit: heavy impact + ground shockwave + camera shake.
	VFX.impact(self, _hit_point(),
		Vector2(player.facing, -0.10), Color(1.0, 0.55, 0.15), 1.8)
	VFX.hit_flash(self, _hit_point(), Color(1.0, 0.55, 0.15), 1.5,
		player.get_node("Figure"))
	VFX.shockwave(self, player.position, Color(1.0, 0.55, 0.15), 1.7, true)
	add_shake(14.0)


func _add_action(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		if not InputMap.action_has_event(action, ev):
			InputMap.action_add_event(action, ev)


func _build_bounds() -> void:
	var body := StaticBody2D.new()
	_bounds = body
	add_child(body)
	_add_box(body, Vector2(960, FLOOR_Y + 80), Vector2(2400, 160))       # floor
	_add_box(body, Vector2(WALL_L - 40, 540), Vector2(80, 1400))        # left wall
	_add_box(body, Vector2(WALL_R + 40, 540), Vector2(80, 1400))        # right wall


func _add_box(body: StaticBody2D, center: Vector2, size: Vector2) -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = center
	body.add_child(shape)


func _build_player() -> void:
	player = CharacterBody2D.new()
	player.set_script(preload("res://scripts/player.gd"))
	player.position = Vector2(P1_X, FLOOR_Y)
	player.floor_snap_length = 12.0
	var shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 34.0
	capsule.height = 330.0
	shape.shape = capsule
	shape.position = Vector2(0, -165)
	player.add_child(shape)
	var figure := Node2D.new()
	figure.name = "Figure"
	figure.set_script(preload("res://scripts/figure.gd"))
	player.add_child(figure)
	add_child(player)
	figure.player = player


func _build_opponent() -> void:
	# Lawan COM: figur mocap idle menghadap P1, belum ada AI/combat.
	opponent = Node2D.new()
	opponent.set_script(preload("res://scripts/figure.gd"))
	opponent.idle_only = true
	opponent.standalone_facing = -1
	opponent.position = Vector2(COM_X, FLOOR_Y)
	add_child(opponent)
	opponent_label = Label.new()
	opponent_label.text = "COM"
	opponent_label.position = Vector2(COM_X - 52, FLOOR_Y - 512)
	opponent_label.add_theme_font_size_override("font_size", 40)
	opponent_label.add_theme_color_override("font_color",
		Color("#ff5a36"))
	opponent_label.add_theme_color_override("font_outline_color",
		Color(0, 0, 0, 0.85))
	opponent_label.add_theme_constant_override("outline_size", 10)
	add_child(opponent_label)


func _build_shadow() -> void:
	shadow = Node2D.new()
	shadow.set_script(preload("res://scripts/shadow.gd"))
	shadow.z_index = -1
	add_child(shadow)
	opponent_shadow = Node2D.new()
	opponent_shadow.set_script(preload("res://scripts/shadow.gd"))
	opponent_shadow.z_index = -1
	add_child(opponent_shadow)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	match_hud = Control.new()
	match_hud.set_script(preload("res://scripts/match_hud.gd"))
	match_hud.visible = false
	layer.add_child(match_hud)
	match_hud.rematch_requested.connect(_on_rematch)
	match_hud.menu_requested.connect(show_menu)


func _build_touch_controls() -> void:
	# Android touch controller (scripts/touch_controls.gd): multi-touch
	# movement + LOMPAT/JONGKOK, small VFX demo row, MUSIK toggle.
	# Also clickable with the mouse for desktop testing.
	var layer := CanvasLayer.new()
	add_child(layer)
	touch_controls = Control.new()
	touch_controls.set_script(preload("res://scripts/touch_controls.gd"))
	touch_controls.player = player
	layer.add_child(touch_controls)
	touch_controls.combat_requested.connect(
		func(move_id: String) -> void: start_attack("p1", move_id))
	touch_controls.dodge_requested.connect(
		func() -> void: start_dodge("p1"))
	touch_controls.music_requested.connect(toggle_music)
	touch_controls.menu_requested.connect(show_menu)


func _build_update_checker() -> void:
	# Cek update dalam game (scripts/update_checker.gd): cek manifest
	# saat mulai + tombol CEK UPDATE, popup UPDATE/NANTI, unduh APK,
	# lalu Android minta konfirmasi pasang. Gagal = diam, game jalan.
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	update_checker = Control.new()
	update_checker.set_script(preload("res://scripts/update_checker.gd"))
	layer.add_child(update_checker)


func _build_hint() -> void:
	var layer := CanvasLayer.new()
	_hint_layer = layer
	add_child(layer)
	var label := Label.new()
	label.text = "A/D jalan, W lompat, S jongkok, J/K/L/U/I serang, H tangkis, Spasi hindar, Esc menu"
	label.position = Vector2(430, 1022)
	label.add_theme_font_size_override("font_size", 28)
	label.modulate = Color(1, 1, 1, 0.55)
	layer.add_child(label)


func _build_music() -> void:
	# Musik latar per pemetaan kanzo (2026-12-13): menu/arena gelap/
	# kota senja = phonk bass boosted; desa Jepang = phonk melodi
	# Jepang; kota China = hip hop melodi China. Semua loop lewat
	# pengaturan impor, volume bawaan -8 dB (pilihan Muse), M mati/
	# nyala, SETTING mengatur nyala + volume untuk semua trek.
	music = AudioStreamPlayer.new()
	music.name = "MusikLatar"
	music.stream = TRACKS["phonk"]
	current_track = "phonk"
	add_child(music)
	_apply_music_settings()


func track_for_stage(id: String) -> String:
	match id:
		"jepang": return "jepang"
		"china": return "china"
		_: return "phonk"


## Ganti trek musik (pratinjau latar / masuk arena / kembali menu).
func set_music_track(track: String) -> void:
	if track == current_track or music == null:
		return
	current_track = track
	music.stream = TRACKS[track]
	_apply_music_settings()


func toggle_music() -> void:
	set_music_enabled(not music_enabled)


# --- Menu + pertandingan + pengaturan ----------------------------------

func _build_main_menu() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1  # di atas arena/kontrol sentuh, di bawah cek update
	add_child(layer)
	main_menu = Control.new()
	main_menu.set_script(preload("res://scripts/main_menu.gd"))
	main_menu.update_checker = update_checker
	layer.add_child(main_menu)
	main_menu.match_started.connect(show_arena)
	main_menu.settings_changed.connect(_on_settings_changed)
	main_menu.selection_changed.connect(_on_selection_changed)
	main_menu.stage_preview.connect(
		func(id: String) -> void: set_music_track(track_for_stage(id)))
	_sync_menu_settings()


func show_menu() -> void:
	screen_state = "menu"
	set_music_track("phonk")
	_stage.visible = false
	player.visible = false
	player.combat_lock = false
	player.velocity = Vector2.ZERO
	player.set_physics_process(false)
	player.touch_left = false
	player.touch_right = false
	player.touch_jump = false
	player.touch_crouch = false
	opponent.visible = false
	opponent.set_physics_process(false)
	opponent_label.visible = false
	shadow.visible = false
	opponent_shadow.visible = false
	match_hud.visible = false
	touch_controls.visible = false
	touch_controls.set_process_input(false)
	_hint_layer.visible = false
	_sync_menu_settings()
	main_menu.visible = true
	main_menu.set_process_input(true)
	main_menu.show_title()


## Masuk arena dengan pilihan terakhir (ACAK diundi di sini).
func show_arena() -> void:
	screen_state = "arena"
	main_menu.visible = false
	main_menu.set_process_input(false)
	p1_fighter = Characters.resolve(p1_id)
	com_fighter = Characters.resolve(com_id)
	player.get_node("Figure").set_character(p1_fighter)
	opponent.set_character(com_fighter)
	_stage.set_stage(stage_id)
	_stage.visible = true
	set_music_track(track_for_stage(stage_id))
	current_round = 1
	wins = {"p1": 0, "com": 0}
	_ultimate_used = {"p1": false, "com": false}
	_winner_id = ""
	touch_controls.set_character(p1_fighter, Combat.moves(p1_fighter))
	match_hud.visible = true
	_reset_round()


## Alias untuk tes/alat capture: masuk arena seperti selesai memilih.
func start_game() -> void:
	show_arena()


func _reset_round() -> void:
	match_phase = "fight"
	time_left = float(round_time)
	_fight_time = 0.0
	hp = {"p1": int(Characters.data(p1_fighter)["hp"]),
		"com": int(Characters.data(com_fighter)["hp"])}
	_cd = {"p1": {}, "com": {}}
	_cd_total = {"p1": {}, "com": {}}
	_attack = {"p1": {}, "com": {}}
	_block_held = {"p1": false, "com": false}
	_dodge = {"p1": {"until": -1.0, "ready": 0.0, "success": false},
		"com": {"until": -1.0, "ready": 0.0, "success": false}}
	_hitstun_until = {"p1": 0.0, "com": 0.0}
	_counter_until = {"p1": -1.0, "com": -1.0}
	_tenang = {"p1": p1_fighter == "yui", "com": com_fighter == "yui"}
	_zeno_hits = {"p1": 0, "com": 0}
	_burn = {"p1": {"until": 0.0, "next": 0.0},
		"com": {"until": 0.0, "next": 0.0}}
	_ko_side = ""
	_hitstop_left = 0.0
	_p1_airborne = false
	_ai = {"think": 0.8, "move_dir": 0.0, "block_until": 0.0,
		"react_at": -1.0, "react": ""}
	player.combat_lock = false
	player.knockback_x = 0.0
	if combat_fx != null:
		combat_fx.clear_all()
	_reset_figure_pose(player.get_node("Figure"))
	_reset_figure_pose(opponent)
	player.position = Vector2(P1_X, FLOOR_Y)
	player.velocity = Vector2.ZERO
	player.facing = 1
	player.visible = true
	# Spasi/Enter memilih MULAI; jangan sampai Spasi yang masih ditekan
	# langsung membuat petarung melompat begitu arena muncul.
	player.jump_suppressed = Input.is_action_pressed("jump")
	player.set_physics_process(true)
	opponent.position = Vector2(COM_X, FLOOR_Y)
	opponent.standalone_facing = -1
	opponent.visible = true
	opponent.set_physics_process(true)
	opponent_label.visible = true
	shadow.visible = true
	opponent_shadow.visible = true
	touch_controls.visible = true
	touch_controls.set_process_input(true)
	_hint_layer.visible = true
	_sync_hud()


func _on_time_up() -> void:
	# Waktu habis: sisa HP (persen) lebih besar menang ronde;
	# sama persis = ronde seri (pilihan Muse).
	var p1_share := float(hp["p1"]) \
		/ float(Characters.data(p1_fighter)["hp"])
	var com_share := float(hp["com"]) \
		/ float(Characters.data(com_fighter)["hp"])
	var winner := ""
	if p1_share > com_share:
		winner = "p1"
	elif com_share > p1_share:
		winner = "com"
	_end_round(winner, "WAKTU HABIS")


func _end_round(winner: String, banner: String) -> void:
	if match_phase != "fight":
		return
	if winner != "":
		wins[winner] += 1
	_banner_big = banner
	_banner_small = "%s menang ronde %d" % [
		Characters.display_name(p1_fighter if winner == "p1"
			else com_fighter), current_round] if winner != "" \
		else "Ronde %d seri" % current_round
	player.velocity = Vector2.ZERO
	player.combat_lock = true
	touch_controls.visible = false
	touch_controls.set_process_input(false)
	_hint_layer.visible = false
	var need := round_count / 2 + 1
	if wins["p1"] >= need or wins["com"] >= need \
			or current_round >= round_count:
		match_phase = "match_end"
		match_hud.end_sel = 0
		_winner_id = p1_fighter if wins["p1"] > wins["com"] else \
			(com_fighter if wins["com"] > wins["p1"] else "")
	else:
		match_phase = "round_end"
		_phase_timer = 2.4
	_sync_hud()


func _on_rematch() -> void:
	show_arena()


func _sync_hud() -> void:
	if match_hud == null:
		return
	match_hud.p1_id = p1_fighter
	match_hud.com_id = com_fighter
	match_hud.stage_name = StageArt.NAMES[stage_id]
	match_hud.current_round = current_round
	match_hud.round_count = round_count
	match_hud.time_left = time_left
	match_hud.phase = match_phase
	match_hud.p1_hp = hp["p1"]
	match_hud.com_hp = hp["com"]
	match_hud.p1_wins = wins["p1"]
	match_hud.com_wins = wins["com"]
	match_hud.banner_big = _banner_big
	match_hud.banner_small = _banner_small
	match_hud.winner_id = _winner_id
	match_hud.score_text = "%d - %d" % [wins["p1"], wins["com"]]
	match_hud.queue_redraw()


func _sync_menu_settings() -> void:
	if main_menu == null:
		return
	main_menu.music_enabled = music_enabled
	main_menu.music_volume_level = music_volume_level
	main_menu.sfx_volume_db = music_volume_db()
	main_menu.round_time = round_time
	main_menu.round_count = round_count
	main_menu.p1_id = p1_id
	main_menu.com_id = com_id
	main_menu.stage_id = stage_id
	main_menu.queue_redraw()


func _on_settings_changed(enabled: bool, level: int, time_s: int,
		rounds: int) -> void:
	music_enabled = enabled
	music_volume_level = clampi(level, 0, 10)
	round_time = time_s if time_s in [30, 60, 90] else 60
	round_count = rounds if rounds in [1, 3, 5] else 3
	_apply_music_settings()
	_save_settings()
	_sync_menu_settings()


func _on_selection_changed(p1: String, com: String, stage: String) -> void:
	p1_id = p1 if Characters.is_valid(p1) else "kaji"
	com_id = com if Characters.is_valid(com) else "acak"
	stage_id = stage if stage in StageArt.ORDER else "arena"
	_save_settings()


func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	_apply_music_settings()
	_save_settings()
	_sync_menu_settings()


func set_music_volume_level(level: int) -> void:
	music_volume_level = clampi(level, 0, 10)
	_apply_music_settings()
	_save_settings()
	_sync_menu_settings()


func music_volume_db() -> float:
	return -20.0 + 2.0 * float(music_volume_level)


func _apply_music_settings() -> void:
	if music == null:
		return
	music.volume_db = music_volume_db()
	if music_enabled and not music.playing:
		music.play()
	elif not music_enabled and music.playing:
		music.stop()


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) == OK:
		music_enabled = bool(cfg.get_value("musik", "nyala", true))
		music_volume_level = clampi(
			int(cfg.get_value("musik", "volume", 6)), 0, 10)
		round_time = int(cfg.get_value("pertandingan", "waktu_ronde", 60))
		if round_time not in [30, 60, 90]:
			round_time = 60
		round_count = int(cfg.get_value("pertandingan", "jumlah_ronde", 3))
		if round_count not in [1, 3, 5]:
			round_count = 3
		p1_id = String(cfg.get_value("pilihan", "p1", "kaji"))
		com_id = String(cfg.get_value("pilihan", "com", "acak"))
		stage_id = String(cfg.get_value("pilihan", "latar", "arena"))
		if not Characters.is_valid(p1_id):
			p1_id = "kaji"
		if not Characters.is_valid(com_id):
			com_id = "acak"
		if stage_id not in StageArt.ORDER:
			stage_id = "arena"


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("musik", "nyala", music_enabled)
	cfg.set_value("musik", "volume", music_volume_level)
	cfg.set_value("pertandingan", "waktu_ronde", round_time)
	cfg.set_value("pertandingan", "jumlah_ronde", round_count)
	cfg.set_value("pilihan", "p1", p1_id)
	cfg.set_value("pilihan", "com", com_id)
	cfg.set_value("pilihan", "latar", stage_id)
	cfg.save(settings_path)

# --- Kombat v0.6 -------------------------------------------------------
# Serangan per karakter dari scripts/combat.gd (combat sheet).
# Semua skill ber-cooldown: dasar = waktu serangan, khusus =
# tambahan dari akhir serangan; tombol menampilkan refill + angka.

func _char_of(side: String) -> String:
	return p1_fighter if side == "p1" else com_fighter


func _other(side: String) -> String:
	return "com" if side == "p1" else "p1"


func _pos_of(side: String) -> Vector2:
	return player.position if side == "p1" else opponent.position


func _facing_of(side: String) -> int:
	return player.facing if side == "p1" else opponent.standalone_facing


func _figure_of(side: String) -> Node2D:
	return player.get_node("Figure") if side == "p1" else opponent


func _reset_figure_pose(fig: Node2D) -> void:
	fig.combat_pose = ""
	fig.combat_pose_t = 0.0
	fig.blocking = false
	fig.dodging = false
	fig.hitstun = false
	fig.ko_amount = 0.0
	fig.sheathed = false


func cooldown_left(side: String, move_id: String) -> float:
	return maxf(0.0, float(_cd[side].get(move_id, 0.0)) - _fight_time)


func is_attacking(side: String) -> bool:
	return not _attack[side].is_empty()


func is_dodging(side: String) -> bool:
	return _fight_time < float(_dodge[side]["until"])


func is_blocking(side: String) -> bool:
	return _block_held[side] and not is_attacking(side) \
		and not is_dodging(side) \
		and _fight_time >= float(_hitstun_until[side])


func start_attack(side: String, move_id: String) -> bool:
	if screen_state != "arena" or match_phase != "fight":
		return false
	var move := Combat.move_by_id(_char_of(side), move_id)
	if move.is_empty() or is_attacking(side) or is_dodging(side):
		return false
	if _fight_time < float(_hitstun_until[side]) or hp[side] <= 0:
		return false
	if _block_held[side]:
		return false  # tidak bisa menyerang sambil menangkis
	if side == "p1" and not _p1_grounded():
		return false  # serangan dari tanah saja (pilihan Muse)
	if cooldown_left(side, move_id) > 0.0:
		return false
	if bool(move.get("counter", false)) \
			and _fight_time > float(_counter_until[side]):
		return false
	if bool(move.get("ultimate", false)) and _ultimate_used[side]:
		return false
	var total := float(move["total"])
	var cd_extra := float(move.get("cooldown", 0.0))
	_cd[side][move_id] = _fight_time + total + cd_extra
	_cd_total[side][move_id] = total + cd_extra
	_attack[side] = {"move": move, "t": 0.0, "hits_done": 0,
		"clean_counted": false, "fx_done": false,
		"facing": _facing_of(side), "flickered": false}
	var fig := _figure_of(side)
	fig.combat_pose = String(move["pose"])
	fig.combat_pose_t = 0.0
	fig.sheathed = bool(move.get("ultimate", false))
	if side == "p1":
		player.combat_lock = true
		player.velocity.x = 0.0
		_ai_react_to_player_attack(move)
	_windup_fx(side, move)
	var step := float(move.get("step", 0.0))
	if step > 0.0:
		var from_pos := _pos_of(side)
		_shift_fighter(side, float(_facing_of(side)) * step * Combat.SCALE)
		combat_fx.ghost_trail(from_pos, _pos_of(side),
			_facing_of(side), Color("#ffe98a"), 4, 0.34)
		combat_fx.dust(from_pos, _facing_of(side), 12)
	_play_sfx("swing" if _char_of(side) in ["kaji", "yui"] else "thump")
	return true


func start_dodge(side: String) -> bool:
	if screen_state != "arena" or match_phase != "fight":
		return false
	if is_attacking(side) or is_dodging(side) or hp[side] <= 0:
		return false
	if _fight_time < float(_hitstun_until[side]):
		return false
	if _fight_time < float(_dodge[side]["ready"]):
		return false
	if side == "p1" and not _p1_grounded():
		return false
	var def := Combat.defense(_char_of(side))
	_dodge[side] = {"until": _fight_time + float(def["dodge_time"]),
		"ready": _fight_time + float(def["dodge_time"])
			+ float(def["dodge_wait"]),
		"success": false, "dir": -float(_facing_of(side)),
		"dist": float(def["dodge_dist"]) * Combat.SCALE,
		"time": float(def["dodge_time"])}
	if side == "p1":
		player.combat_lock = true
	var dpos := _pos_of(side)
	var dcol: Color = Characters.data(_char_of(side))["accent"]
	combat_fx.ghost_trail(dpos,
		dpos + Vector2(float(_dodge[side]["dir"])
			* float(_dodge[side]["dist"]), 0),
		_facing_of(side), dcol, 4, float(def["dodge_time"]) + 0.12)
	combat_fx.dust(dpos, -_facing_of(side), 10)
	return true


func _p1_grounded() -> bool:
	return player.is_on_floor() or (player.position.y >= FLOOR_Y - 2.0
		and player.velocity.y >= 0.0)


func _shift_fighter(side: String, dx: float) -> void:
	if side == "p1":
		player.position.x = clampf(player.position.x + dx,
			WALL_L + 40.0, WALL_R - 40.0)
	else:
		opponent.position.x = clampf(opponent.position.x + dx,
			WALL_L + 40.0, WALL_R - 40.0)
		opponent_label.position.x = opponent.position.x - 52.0


func _windup_fx(side: String, move: Dictionary) -> void:
	# Aura charge aba-aba jurus seperti promosi; serangan biasa
	# tidak diberi charge supaya tetap terbaca cepat.
	var pos := _pos_of(side)
	var facing := _facing_of(side)
	var col: Color = move.get("color", Color.WHITE)
	match String(move["id"]):
		"semburan_api":
			combat_fx.charge(pos, facing, Color("#ff3b30"), 1.0)
			combat_fx.glint(pos + Vector2(facing * 30.0, -356.0),
				Color("#ff6a1a"))
		"nukitsuke":
			combat_fx.charge(pos, facing, Color("#ff7a1a"), 0.8)
			combat_fx.glint(pos + Vector2(-facing * 52.0, -205.0),
				Color("#ffd166"))
		"hantaman_tanah":
			combat_fx.charge(pos, facing, Color("#35a2ff"), 1.0)
			combat_fx.dust(pos, facing, 10)
		"tebasan_kilat":
			combat_fx.charge(pos, facing, Color("#ffd23f"), 3.0)
			combat_fx.glint(pos + Vector2(-facing * 52.0, -205.0),
				Color("#ffd23f"))
		"hantaman_bara", "bantingan":
			combat_fx.charge(pos, facing, col, 0.55)


func _update_landing_dust() -> void:
	var airborne := player.position.y < FLOOR_Y - 34.0
	if _p1_airborne and not airborne:
		combat_fx.dust(player.position, player.facing, 12)
		combat_fx.ring(player.position + Vector2(0, -4),
			Color("#b8a88f"), 130.0, true, 0.38)
	_p1_airborne = airborne


func _update_combat(delta: float) -> void:
	# Tangkis P1: tombol sentuh TANGKIS ditahan, atau H / Shift.
	_block_held["p1"] = touch_controls.is_pressed("block") \
		or Input.is_physical_key_pressed(KEY_H) \
		or Input.is_physical_key_pressed(KEY_SHIFT)
	if _block_held["p1"] and not is_attacking("p1"):
		player.combat_lock = true
		player.velocity.x = 0.0
	elif not is_attacking("p1") and not is_dodging("p1") \
			and _fight_time >= float(_hitstun_until["p1"]):
		player.combat_lock = false
	_block_held["com"] = _fight_time < float(_ai["block_until"])
	# Hadap otomatis saat bebas (gaya game fighting).
	if not is_attacking("p1") and not is_dodging("p1"):
		var dir_in := (1 if player.touch_right else 0) \
			- (1 if player.touch_left else 0)
		if dir_in == 0 and not Input.is_action_pressed("move_left") \
				and not Input.is_action_pressed("move_right"):
			player.facing = 1 if opponent.position.x >= player.position.x \
				else -1
	if not is_attacking("com"):
		opponent.standalone_facing = 1 \
			if player.position.x >= opponent.position.x else -1
	_update_dodge("p1", delta)
	_update_dodge("com", delta)
	_update_attack("p1", delta)
	if match_phase != "fight":
		return
	_update_attack("com", delta)
	if match_phase != "fight":
		return
	_update_burn("p1")
	_update_burn("com")
	if match_phase != "fight":
		return
	if ai_enabled:
		_update_ai(delta)
	# Pose figur mengikuti keadaan.
	_sync_figure_state("p1")
	_sync_figure_state("com")
	# Jangan saling tembus: jaga jarak badan minimum.
	var gap := opponent.position.x - player.position.x
	if absf(gap) < 86.0 and player.is_on_floor():
		var push := (86.0 - absf(gap)) * 0.5 * signf(gap if gap != 0 else 1)
		_shift_fighter("com", push)
		_shift_fighter("p1", -push)


func _sync_figure_state(side: String) -> void:
	var fig := _figure_of(side)
	fig.blocking = is_blocking(side)
	fig.dodging = is_dodging(side)
	fig.hitstun = _fight_time < float(_hitstun_until[side]) \
		and hp[side] > 0
	if is_attacking(side):
		var atk: Dictionary = _attack[side]
		fig.combat_pose_t = clampf(float(atk["t"])
			/ float(atk["move"]["total"]), 0.0, 1.0)
	elif fig.combat_pose != "":
		fig.combat_pose = ""
		fig.sheathed = false


func _update_dodge(side: String, delta: float) -> void:
	var d: Dictionary = _dodge[side]
	if float(d["until"]) < 0.0:
		return
	if _fight_time < float(d["until"]):
		_shift_fighter(side, float(d["dir"]) * float(d["dist"])
			/ float(d["time"]) * delta)
	else:
		# Hindar selesai: Udin yang berhasil menghindar dapat
		# jendela Balasan 0,2 detik.
		if _char_of(side) == "udin" and bool(d["success"]):
			_counter_until[side] = _fight_time + 0.2
		d["until"] = -1.0
		_dodge[side] = d


func _update_attack(side: String, delta: float) -> void:
	if not is_attacking(side):
		return
	var atk: Dictionary = _attack[side]
	var move: Dictionary = atk["move"]
	atk["t"] = float(atk["t"]) + delta
	var t := float(atk["t"])
	# Tebasan Kilat: setelah aba-aba 3 dtk, flicker ke belakang lawan.
	if bool(move.get("ultimate", false)) and not bool(atk["flickered"]) \
			and t >= 3.0:
		atk["flickered"] = true
		var _flicker_from := _pos_of(side)
		_ultimate_used[side] = true
		var def_side := _other(side)
		var behind := _pos_of(def_side).x \
			+ float(atk["facing"]) * 170.0 * Combat.SCALE
		if side == "p1":
			player.position.x = clampf(behind, WALL_L + 40, WALL_R - 40)
			player.facing = -int(atk["facing"])
		else:
			opponent.position.x = clampf(behind, WALL_L + 40, WALL_R - 40)
			opponent_label.position.x = opponent.position.x - 52.0
			opponent.standalone_facing = -int(atk["facing"])
		atk["facing"] = _facing_of(side)
		_figure_of(side).sheathed = false
		combat_fx.ghost_trail(_flicker_from, _pos_of(side),
			int(atk["facing"]), Color("#ffd23f"), 6, 0.55)
		combat_fx.glint(_pos_of(side)
			+ Vector2(-float(atk["facing"]) * 52.0, -205.0),
			Color("#ffd23f"))
		VFX.shockwave(self, _pos_of(side), Color("#ffd23f"), 0.9, false)
		_play_sfx("swing")
	# Semburan api: kerucut api keluar setelah aba-aba 1 dtk.
	if bool(move.get("breath", false)) and not bool(atk["fx_done"]) \
			and t >= 1.0:
		atk["fx_done"] = true
		var mouth := _pos_of(side) + Vector2(
			float(atk["facing"]) * 30.0, -356.0)
		combat_fx.fire_breath(mouth, int(atk["facing"]),
			840.0 * Combat.SCALE)
		_play_sfx("thump")
	if bool(move.get("ultimate", false)) and bool(atk["flickered"]) \
			and not bool(atk.get("clicked", false)) and t >= 3.55:
		atk["clicked"] = true
		combat_fx.label_pop(_pos_of(side) + Vector2(0, -470),
			"KLIK", Color("#ffd23f"))
		combat_fx.glint(_pos_of(side)
			+ Vector2(-float(atk["facing"]) * 52.0, -205.0),
			Color.WHITE)
		_play_sfx("block")
	if String(move["id"]) == "nukitsuke" \
			and not bool(atk.get("dashed", false)) and t >= 0.70:
		atk["dashed"] = true
		var npos := _pos_of(side)
		combat_fx.ghost_trail(npos,
			npos + Vector2(float(atk["facing"]) * 270.0, 0),
			int(atk["facing"]), Color("#ff7a1a"), 5, 0.42)
		combat_fx.dust(npos, int(atk["facing"]), 10)
	if bool(move.get("breath", false)) \
			and not bool(atk.get("recovered", false)) and t >= 1.85:
		atk["recovered"] = true
		combat_fx.burst(_pos_of(side)
			+ Vector2(float(atk["facing"]) * 42.0, -348.0),
			Color("#ff6a1a"), 16, 380.0, "ember",
			Vector2(float(atk["facing"]), -0.35), 0.65, 14.0)
	# Pukulan yang waktunya tiba.
	var hits: Array = move["hits"]
	while int(atk["hits_done"]) < hits.size() \
			and t >= float(hits[int(atk["hits_done"])]["at"]):
		var hit: Dictionary = hits[int(atk["hits_done"])]
		atk["hits_done"] = int(atk["hits_done"]) + 1
		_attack[side] = atk
		_resolve_hit(side, move, hit)
		if match_phase != "fight":
			return
		atk = _attack[side]
		if atk.is_empty():
			return
	_attack[side] = atk
	if t >= float(move["total"]):
		_attack[side] = {}
		_figure_of(side).combat_pose = ""
		_figure_of(side).sheathed = false


func _resolve_hit(side: String, move: Dictionary, hit: Dictionary) -> void:
	var def_side := _other(side)
	var atk_pos := _pos_of(side)
	var def_pos := _pos_of(def_side)
	var facing := int(_attack[side]["facing"])
	var dx := def_pos.x - atk_pos.x
	var reach := float(hit["reach"]) * Combat.SCALE + 42.0
	var in_range := absf(dx) <= reach \
		and (signf(dx) == float(facing) or absf(dx) < 40.0)
	# Efek visual serangan tetap keluar walau meleset (jejak saja).
	_attack_fx(side, move, hit, in_range, def_pos)
	if not in_range:
		# Hindar yang membuat serangan meleset tetap hindar berhasil
		# (membuka jendela Balasan Udin).
		if is_dodging(def_side) and signf(dx) == float(facing) \
				and absf(dx) <= reach + float(_dodge[def_side]
					.get("dist", 0.0)):
			_dodge[def_side]["success"] = true
			combat_fx.label_pop(def_pos + Vector2(0, -440), "HINDAR",
				Color("#7fd8ff"))
		return  # whiff: tidak ada damage
	if bool(move.get("ground", false)) and def_side == "p1" \
			and not player.is_on_floor():
		return  # gelombang tanah tidak mengenai yang melompat
	if def_side == "p1" and player.position.y < FLOOR_Y - 260.0 \
			and not bool(move.get("breath", false)):
		return  # lompatan tinggi melewati serangan darat
	var forced_clean := bool(move.get("ultimate", false))
	if _char_of(side) == "yui" and bool(move.get("basic", false)) \
			and _tenang[side]:
		# Pasif Tenang: tebasan dasar pertama tiap ronde selalu bersih.
		forced_clean = true
		_tenang[side] = false
		if in_range:
			combat_fx.label_pop(_pos_of(side) + Vector2(0, -470),
				"TENANG", Color("#ffb03a"))
			combat_fx.glint(def_pos + Vector2(0, -285),
				Color("#ffd166"))
	if is_dodging(def_side) and not forced_clean:
		_dodge[def_side]["success"] = true
		combat_fx.label_pop(def_pos + Vector2(0, -440), "HINDAR",
			Color("#7fd8ff"))
		return
	var dmg := int(hit["dmg"])
	var blocked := false
	if not forced_clean and not bool(move.get("unblockable", false)) \
			and is_blocking(def_side) \
			and _facing_of(def_side) == -facing:
		blocked = true
		if bool(move.get("breath", false)):
			dmg = int(round(dmg * 0.5))
		else:
			var stop := float(Combat.defense(_char_of(def_side))["block"])
			if bool(move.get("half_block", false)):
				stop *= 0.5
			dmg = int(round(dmg * (1.0 - stop)))
	_apply_damage(side, def_side, dmg, blocked, move, hit)


func _attack_fx(side: String, move: Dictionary, hit: Dictionary,
		in_range: bool, def_pos: Vector2) -> void:
	# Jejak serangan per jurus, meniru efek promosi per karakter.
	# Keluar juga saat whiff; efek kena hanya di _apply_damage,
	# kecuali api cengkeraman yang memang memeluk target masuk
	# jangkauan dan retakan bantingan/hantaman yang menghantam tanah.
	var pos := _pos_of(side)
	var facing := int(_attack[side]["facing"])
	var f := float(facing)
	var col: Color = move.get("color", Color.WHITE)
	var center := pos + Vector2(0, -252)
	var hand := pos + Vector2(f * 168.0, -288.0)
	match String(move["id"]):
		"tebas":
			combat_fx.slash_arc(center, facing, col, 252.0,
				-1.18, 0.78, 0.30, 44.0)
		"tusuk":
			combat_fx.streak(center + Vector2(f * 70.0, -18.0),
				Vector2(f, 0.02), col, 390.0, 0.24, 5, 12.0)
			combat_fx.glint(hand + Vector2(f * 150.0, -8.0), col)
		"tebas_berat":
			combat_fx.slash_arc(center, facing, Color("#7fd8ff"),
				302.0, -1.38, 0.96, 0.42, 66.0)
			combat_fx.dust(pos + Vector2(f * 150.0, 0), facing, 16)
			combat_fx.ring(pos + Vector2(f * 120.0, -4.0), col,
				190.0, true, 0.45)
		"kombo":
			var n := int(_attack[side]["hits_done"])
			if n >= 3:
				combat_fx.slash_arc(center, facing, col, 292.0,
					-1.32, 0.92, 0.40, 60.0)
				combat_fx.burst(hand + Vector2(f * 90.0, 0), col,
					16, 620.0, "spark", Vector2(f, -0.2), 0.42)
			elif n == 2:
				combat_fx.slash_arc(center, facing, col, 256.0,
					0.82, -1.05, 0.30, 44.0)
			else:
				combat_fx.slash_arc(center, facing, col, 256.0,
					-1.18, 0.78, 0.30, 44.0)
		"pukul":
			combat_fx.streak(hand, Vector2(f, -0.04),
				Color("#ffd166"), 205.0, 0.20, 4, 11.0)
			combat_fx.fist_trail(hand, facing, Color("#ff5a36"))
		"beruntun":
			combat_fx.streak(hand, Vector2(f, -0.03),
				Color("#ffd166"), 225.0, 0.18, 5, 11.0)
			combat_fx.fist_trail(hand, facing, Color("#ff5a36"))
		"uppercut":
			combat_fx.slash_arc(pos + Vector2(f * 92.0, -168.0),
				facing, Color("#ff9a3a"), 218.0, 1.22, -1.08,
				0.38, 50.0)
			combat_fx.dust(pos, facing, 12)
		"balasan":
			combat_fx.streak(center, Vector2(f, -0.03),
				Color("#ffe98a"), 330.0, 0.26, 6, 14.0)
			combat_fx.ring(center, Color("#7fe0a0"), 150.0,
				false, 0.40)
			combat_fx.fist_trail(hand, facing, Color("#ff5a36"))
		"pukul_api":
			combat_fx.streak(hand, Vector2(f, -0.04),
				Color("#ff3b30"), 220.0, 0.26, 4, 13.0)
			combat_fx.burst(hand, Color("#ff6a1a"), 15, 520.0,
				"ember", Vector2(f, -0.25), 0.48, 15.0)
		"hantaman_bara":
			combat_fx.burst(hand + Vector2(f * 60.0, 30.0),
				Color("#ff5a2a"), 30, 820.0, "ember",
				Vector2(f, -0.30), 0.62, 19.0)
			combat_fx.ring(hand + Vector2(f * 60.0, 30.0),
				Color("#ff3b30"), 205.0, false, 0.50)
			combat_fx.crack(pos + Vector2(f * 205.0, 0), facing,
				Color("#ff5a2a"), 230.0)
			combat_fx.screen_flash(Color("#ff8a4a"), 0.10)
			_play_sfx("thump")
		"cengkeraman_api":
			for k in range(3):
				combat_fx.streak(center + Vector2(f * 80.0,
					-70.0 + float(k) * 62.0),
					Vector2(f, 0.10 - float(k) * 0.10),
					Color("#ff3b30"), 360.0, 0.32, 3, 16.0)
			if in_range:
				combat_fx.flames(def_pos, Color("#ff3b30"), 0.62, 1.0)
		"injakan_api":
			combat_fx.ground_wave(Vector2(pos.x, FLOOR_Y), facing,
				col, float(hit["reach"]) * Combat.SCALE, "fire")
			combat_fx.burst(pos + Vector2(f * 80.0, -20.0), col,
				20, 560.0, "ember", Vector2(f, -0.55), 0.55, 16.0)
			add_shake(7.0)
			_play_sfx("thump")
		"semburan_api":
			pass  # kerucut api keluar di _update_attack (aba-aba 1 dtk)
		"kirioroshi":
			combat_fx.slash_arc(center, facing, col, 318.0,
				-1.48, 0.72, 0.36, 52.0)
		"kesagiri":
			combat_fx.slash_arc(center, facing, col, 342.0,
				-0.82, 0.62, 0.32, 56.0)
		"tsuki":
			combat_fx.streak(center + Vector2(f * 90.0, -12.0),
				Vector2(f, 0.01), col, 460.0, 0.26, 5, 12.0)
			combat_fx.glint(hand + Vector2(f * 210.0, -6.0),
				Color("#ffd166"))
		"nukitsuke":
			combat_fx.slash_line(center + Vector2(f * 190.0, -16.0),
				facing, Color("#ff7a1a"), 500.0, -0.07, 58.0, 0.42)
			combat_fx.screen_flash(Color("#ffd9b0"), 0.10)
			_play_sfx("swing")
		"tebasan_kilat":
			combat_fx.slash_line(center + Vector2(f * 40.0, -30.0),
				facing, Color("#ffd23f"), 680.0, 0.16, 82.0, 0.55)
			combat_fx.slash_arc(center, facing, Color("#ff7a1a"),
				340.0, -1.30, 0.95, 0.50, 54.0)
			combat_fx.screen_flash(Color.WHITE, 0.20)
			_play_sfx("swing")
		"tinju_berat":
			combat_fx.streak(hand, Vector2(f, -0.03),
				Color("#7fd0ff"), 250.0, 0.26, 5, 14.0)
			combat_fx.ring(hand, Color("#35a2ff"), 132.0,
				false, 0.42)
		"sapuan_lengan":
			combat_fx.slash_arc(center, facing, Color("#35a2ff"),
				326.0, -0.92, 0.78, 0.40, 62.0)
			combat_fx.dust(pos + Vector2(f * 140.0, 0), facing, 12)
		"bantingan":
			combat_fx.crack(pos + Vector2(f * 215.0, 0), facing,
				Color("#7fd0ff"), 270.0)
			combat_fx.ring(pos + Vector2(f * 180.0, -4.0),
				Color("#35a2ff"), 240.0, true, 0.52)
			combat_fx.dust(pos + Vector2(f * 180.0, 0), facing, 20)
			add_shake(10.0)
			_play_sfx("thump")
		"hantaman_tanah":
			combat_fx.ground_wave(Vector2(pos.x, FLOOR_Y), facing,
				col, float(hit["reach"]) * Combat.SCALE, "dust")
			combat_fx.crack(pos + Vector2(f * 120.0, 0), facing,
				Color("#ffb03a"), 300.0)
			combat_fx.ring(pos, Color("#ffb03a"), 260.0, true, 0.55)
			add_shake(11.0)
			_play_sfx("thump")
		_:
			if _char_of(side) in ["kaji", "yui"]:
				combat_fx.slash_arc(center, facing, col, 250.0)
	if _char_of(side) in ["kaji", "yui"] \
			and String(move["id"]) not in ["nukitsuke", "tebasan_kilat"]:
		_play_sfx("swing")


func _apply_damage(side: String, def_side: String, dmg: int,
		blocked: bool, move: Dictionary, hit: Dictionary) -> void:
	hp[def_side] = maxi(0, int(hp[def_side]) - dmg)
	var def_pos := _pos_of(def_side)
	var facing := int(_attack[side]["facing"])
	var f := float(facing)
	var col: Color = move.get("color", Color.WHITE)
	var big := dmg >= 100
	combat_fx.damage_number(def_pos + Vector2(0, -452), dmg,
		Color("#aab2c4") if blocked else
		(Color("#ffd23f") if big else Color.WHITE), big)
	var hit_point := def_pos + Vector2(-f * 46.0, -282.0)
	if blocked:
		combat_fx.block_shield(def_pos + Vector2(0, -240),
			_facing_of(def_side), Color("#7fd8ff"))
		combat_fx.burst(hit_point, Color("#7fd8ff"), 13, 620.0,
			"spark", Vector2(-f, -0.35), 0.36, 13.0)
		add_shake(2.0)
		_play_sfx("block")
		_hitstun_until[def_side] = _fight_time + 0.16
	else:
		var intensity := clampf(0.75 + float(dmg) / 170.0, 0.8, 2.2)
		VFX.hit_flash(self, hit_point, col, intensity,
			_figure_of(def_side))
		VFX.impact(self, hit_point, Vector2(f, -0.15), col, intensity)
		# Shake + hitstop mikro diskalakan damage, seperti promosi.
		add_shake(clampf(float(dmg) / 16.0, 2.5, 14.0))
		if dmg >= 80:
			_hitstop_left = clampf(0.030 + float(dmg) / 9000.0,
				0.035, 0.065)
		if big:
			combat_fx.screen_flash(Color.WHITE, 0.12)
		_impact_fx(side, def_side, move, hit_point, def_pos)
		_play_sfx("hit")
		_hitstun_until[def_side] = _fight_time + (0.45 if big else 0.28)
		# Pukulan bersih memotong serangan lawan (termasuk aba-aba
		# jurus/ultimate; ultimate yang terpotong belum terpakai).
		if is_attacking(def_side):
			_attack[def_side] = {}
			_figure_of(def_side).combat_pose = ""
			_figure_of(def_side).sheathed = false
		# Pasif api hitam Zeno: 5 pukulan bersih -> bakar 10/dtk 2 dtk.
		if _char_of(side) == "zeno" and is_attacking(side) \
				and not bool(_attack[side]["clean_counted"]):
			_attack[side]["clean_counted"] = true
			_zeno_hits[side] += 1
			if _zeno_hits[side] >= 5:
				_zeno_hits[side] = 0
				_burn[def_side] = {"until": _fight_time + 2.0,
					"next": _fight_time + 0.5,
					"next_fx": _fight_time}
				combat_fx.label_pop(def_pos + Vector2(0, -500),
					"TERBAKAR!", Color("#ff3b30"))
				combat_fx.flames(def_pos, Color("#ff3b30"), 0.85, 1.05)
	var push := float(hit.get("push", 26.0)) * Combat.SCALE
	_shift_fighter(def_side, f * push)
	if push >= 66.0:
		combat_fx.dust(_pos_of(def_side), facing, 14)
	_sync_hud()
	if hp[def_side] <= 0:
		_ko_side = def_side
		combat_fx.burst(def_pos + Vector2(0, -260), col, 34, 980.0,
			"ember" if _char_of(side) == "zeno" else "spark",
			Vector2(f, -0.45), 0.75, 19.0)
		combat_fx.ring(def_pos + Vector2(0, -6), col, 330.0,
			true, 0.70)
		combat_fx.dust(def_pos, facing, 22)
		combat_fx.screen_flash(Color.WHITE, 0.26)
		_hitstop_left = 0.08
		_play_sfx("ko")
		add_shake(16.0)
		_end_round(side, "K.O.")


func _impact_fx(side: String, def_side: String, move: Dictionary,
		hit_point: Vector2, def_pos: Vector2) -> void:
	# Dampak khas per jurus di titik kena (hanya pukulan bersih).
	var facing := int(_attack[side]["facing"])
	var f := float(facing)
	match String(move["id"]):
		"tebas_berat", "kombo":
			combat_fx.ring(hit_point, Color("#7fd8ff"), 165.0,
				false, 0.45)
			combat_fx.dust(def_pos, facing, 14)
		"beruntun", "pukul":
			combat_fx.burst(hit_point, Color("#ffd166"), 11, 560.0,
				"spark", Vector2(f, -0.2), 0.34, 13.0)
		"uppercut":
			combat_fx.ring(hit_point, Color("#ff9a3a"), 175.0,
				false, 0.48)
			combat_fx.burst(def_pos + Vector2(0, -30),
				Color("#ff9a3a"), 16, 520.0, "dust",
				Vector2(f, -0.8), 0.55, 16.0)
		"balasan":
			combat_fx.ring(hit_point, Color("#7fe0a0"), 205.0,
				false, 0.52)
			combat_fx.burst(hit_point, Color("#ffe98a"), 20, 760.0,
				"spark", Vector2(f, -0.25), 0.48, 15.0)
		"pukul_api", "cengkeraman_api":
			combat_fx.burst(hit_point, Color("#ff6a1a"), 18, 640.0,
				"ember", Vector2(f, -0.3), 0.55, 16.0)
		"hantaman_bara":
			combat_fx.burst(hit_point, Color("#ff5a2a"), 30, 900.0,
				"ember", Vector2(f, -0.4), 0.70, 20.0)
			combat_fx.crack(def_pos, facing, Color("#ff5a2a"), 240.0)
		"injakan_api":
			combat_fx.flames(def_pos, Color("#ff6a1a"), 0.65, 0.9)
			combat_fx.burst(def_pos + Vector2(0, -24),
				Color("#ff6a1a"), 18, 600.0, "ember",
				Vector2(f, -0.7), 0.60, 16.0)
		"semburan_api":
			combat_fx.flames(def_pos, Color("#ff3b30"), 0.95, 1.12)
			combat_fx.burst(hit_point, Color("#ff6a1a"), 28, 880.0,
				"ember", Vector2(f, -0.35), 0.72, 19.0)
		"kirioroshi", "kesagiri", "tsuki":
			combat_fx.burst(hit_point, Color("#ffb03a"), 15, 680.0,
				"flame", Vector2(f, -0.25), 0.45, 15.0)
		"nukitsuke":
			combat_fx.burst(hit_point, Color("#ff7a1a"), 26, 900.0,
				"flame", Vector2(f, -0.3), 0.62, 18.0)
			combat_fx.ring(hit_point, Color("#ffd166"), 215.0,
				false, 0.55)
		"tebasan_kilat":
			combat_fx.burst(hit_point, Color("#ffd23f"), 34, 1050.0,
				"flame", Vector2(f, -0.35), 0.80, 20.0)
			combat_fx.ring(hit_point, Color("#ff7a1a"), 270.0,
				false, 0.65)
		"tinju_berat":
			combat_fx.ring(hit_point, Color("#35a2ff"), 185.0,
				false, 0.48)
			combat_fx.dust(def_pos, facing, 12)
		"sapuan_lengan":
			combat_fx.burst(hit_point, Color("#7fd0ff"), 18, 700.0,
				"spark", Vector2(f, -0.2), 0.48, 15.0)
			combat_fx.dust(def_pos, facing, 16)
		"bantingan":
			combat_fx.crack(def_pos, facing, Color("#7fd0ff"), 290.0)
			combat_fx.burst(def_pos + Vector2(0, -26),
				Color("#8fa8c8"), 24, 720.0, "rock",
				Vector2(f, -0.75), 0.68, 17.0)
		"hantaman_tanah":
			combat_fx.crack(def_pos, facing, Color("#ffb03a"), 320.0)
			combat_fx.burst(def_pos + Vector2(0, -26),
				Color("#ffb03a"), 28, 820.0, "rock",
				Vector2(f, -0.8), 0.75, 18.0)


func _update_burn(side: String) -> void:
	var b: Dictionary = _burn[side]
	if hp[side] <= 0 or float(b["until"]) <= 0.0 \
			or float(b["next"]) > float(b["until"]):
		return
	if _fight_time >= float(b.get("next_fx", 0.0)):
		b["next_fx"] = _fight_time + 0.28
		_burn[side] = b
		combat_fx.flames(_pos_of(side), Color("#ff3b30"), 0.42, 0.95)
	if _fight_time >= float(b["next"]):
		b["next"] = float(b["next"]) + 0.5
		_burn[side] = b
		hp[side] = maxi(0, int(hp[side]) - 5)
		combat_fx.damage_number(_pos_of(side) + Vector2(0, -452), 5,
			Color("#ff3b30"))
		_figure_of(side).flash(Color("#b02a33"), 0.16)
		_sync_hud()
		if hp[side] <= 0:
			_ko_side = side
			combat_fx.burst(_pos_of(side) + Vector2(0, -260),
				Color("#ff3b30"), 30, 900.0, "ember",
				Vector2(0, -0.6), 0.75, 19.0)
			combat_fx.screen_flash(Color.WHITE, 0.24)
			_play_sfx("ko")
			_end_round(_other(side), "K.O.")


func _update_ko_pose(delta: float) -> void:
	if _ko_side == "":
		return
	var fig := _figure_of(_ko_side)
	# Jatuh K.O. melambat di awal lalu menghantam tanah.
	fig.ko_amount = clampf(fig.ko_amount
		+ delta * (0.65 + 2.6 * fig.ko_amount), 0.0, 1.0)
	fig.combat_pose = ""
	fig.blocking = false
	fig.hitstun = false


# --- AI COM (desain Muse): mendekat, menyerang dengan jurusnya
# sendiri, kadang menangkis/menghindar dengan jeda reaksi, jurus
# saat siap. Tidak sempurna supaya manusia bisa menang. ---

func _ai_react_to_player_attack(move: Dictionary) -> void:
	if not ai_enabled or is_attacking("com") or is_dodging("com"):
		return
	var roll := randf()
	if roll < 0.34:
		_ai["react"] = "block"
	elif roll < 0.52:
		_ai["react"] = "dodge"
	else:
		return
	_ai["react_at"] = _fight_time + randf_range(0.14, 0.34)


func _update_ai(delta: float) -> void:
	# Reaksi terhadap serangan pemain.
	if float(_ai["react_at"]) > 0.0 \
			and _fight_time >= float(_ai["react_at"]):
		var react := String(_ai["react"])
		_ai["react_at"] = -1.0
		if react == "block":
			_ai["block_until"] = _fight_time + randf_range(0.45, 0.85)
		elif react == "dodge":
			start_dodge("com")
	# Balasan Udin COM langsung dipakai saat jendela terbuka.
	if com_fighter == "udin" and _fight_time <= float(_counter_until["com"]):
		start_attack("com", "balasan")
		return
	_ai["think"] = float(_ai["think"]) - delta
	var dist := absf(player.position.x - opponent.position.x)
	if float(_ai["think"]) <= 0.0:
		_ai["think"] = randf_range(0.28, 0.5)
		_ai_decide(dist)
	# Gerak COM (manual, figur tanpa body fisika).
	if is_attacking("com") or is_dodging("com") or is_blocking("com") \
			or _fight_time < float(_hitstun_until["com"]):
		return
	var dir := float(_ai["move_dir"])
	if dir != 0.0:
		_shift_fighter("com", dir * 365.0 * delta)


func _ai_decide(dist: float) -> void:
	var to_player := signf(player.position.x - opponent.position.x)
	var moves := Combat.moves(com_fighter)
	# Jurus/ultimate saat siap dan masuk jangkauan.
	for m in moves:
		if bool(m.get("ultimate", false)) and not _ultimate_used["com"] \
				and dist > 330.0 and randf() < 0.30:
			if start_attack("com", String(m["id"])):
				_ai["move_dir"] = 0.0
				return
		if bool(m.get("jurus", false)) \
				and cooldown_left("com", String(m["id"])) <= 0.0:
			var reach := float(m["hits"][0]["reach"]) * Combat.SCALE
			if dist < reach * 0.88 and randf() < 0.72:
				if start_attack("com", String(m["id"])):
					_ai["move_dir"] = 0.0
					return
	# Serangan biasa/khusus yang siap dan masuk jangkauan.
	var ready: Array = []
	for m in moves:
		if bool(m.get("jurus", false)) or bool(m.get("ultimate", false)) \
				or bool(m.get("counter", false)):
			continue
		if cooldown_left("com", String(m["id"])) > 0.0:
			continue
		var reach := float(m["hits"][0]["reach"]) * Combat.SCALE + 42.0
		if dist <= reach:
			ready.append(m)
	if not ready.is_empty() and randf() < 0.62:
		var pick: Dictionary = ready[randi() % ready.size()]
		if start_attack("com", String(pick["id"])):
			_ai["move_dir"] = 0.0
			return
	# Posisi: dekati sampai jangkauan dasar, kadang mundur.
	var basic_reach := float(moves[0]["hits"][0]["reach"]) * Combat.SCALE
	if dist > basic_reach * 0.92:
		_ai["move_dir"] = to_player
	elif dist < 175.0 and randf() < 0.45:
		_ai["move_dir"] = -to_player
	elif randf() < 0.30:
		_ai["move_dir"] = -to_player * 0.6
	else:
		_ai["move_dir"] = 0.0
	# Kadang menangkis sebentar saat dekat.
	if dist < 430.0 and randf() < 0.16:
		_ai["block_until"] = _fight_time + randf_range(0.4, 0.8)
		_ai["move_dir"] = 0.0


func _sync_touch_combat_state() -> void:
	if touch_controls == null or screen_state != "arena":
		return
	var state := {}
	for m in Combat.moves(p1_fighter):
		var id := String(m["id"])
		var note := ""
		var disabled := false
		if bool(m.get("ultimate", false)) and _ultimate_used["p1"]:
			disabled = true
			note = "SUDAH DIPAKAI"
		elif bool(m.get("counter", false)) \
				and _fight_time > float(_counter_until["p1"]):
			disabled = true
			note = "HINDAR DULU"
		state[id] = {"left": cooldown_left("p1", id),
			"total": float(_cd_total["p1"].get(id,
				float(m["total"]) + float(m.get("cooldown", 0.0)))),
			"disabled": disabled, "note": note}
	var dodge_left := maxf(0.0, float(_dodge["p1"]["ready"]) - _fight_time) \
		if is_dodging("p1") or _fight_time < float(_dodge["p1"]["ready"]) \
		else 0.0
	state["dodge"] = {"left": dodge_left,
		"total": float(Combat.defense(p1_fighter)["dodge_time"])
			+ float(Combat.defense(p1_fighter)["dodge_wait"]),
		"disabled": false, "note": "Spasi"}
	touch_controls.combat_state = state
	touch_controls.queue_redraw()


func _play_sfx(name: String) -> void:
	if music_volume_level <= 0:
		return
	for sp in _sfx_pool:
		if not sp.playing:
			sp.stream = SFX_STREAMS[name]
			sp.volume_db = music_volume_db() - 2.0
			sp.pitch_scale = randf_range(0.94, 1.06)
			sp.play()
			return
