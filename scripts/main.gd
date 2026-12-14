extends Node2D
## Builds the game in code: main menu first (scripts/main_menu.gd, layar
## awal v2: START, VS ONLINE, SETTING, ABOUT), then the arena with Kaji
## (CharacterBody2D + mocap figure), stage, floor and walls, ground
## shadow, and on-screen touch buttons (also clickable with the mouse).
## Music and the update checker live across both screens.

const FLOOR_Y := 920.0
const WALL_L := 110.0
const WALL_R := 1810.0
const VFX := preload("res://scripts/vfx.gd")

var player: CharacterBody2D
var shadow: Node2D
var camera: Camera2D
var music: AudioStreamPlayer
var touch_controls  # scripts/touch_controls.gd
var update_checker  # scripts/update_checker.gd
var main_menu  # scripts/main_menu.gd
var screen_state := "menu"  # "menu" or "arena"
var _stage: Node2D
var _bounds: StaticBody2D
var _hint_layer: CanvasLayer
var _shake := 0.0  # current camera-shake amplitude in px, decays fast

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
	_build_shadow()
	_build_touch_controls()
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
	# Shadow follows the feet, shrinking/fading as Kaji jumps.
	# Shadow follows the feet, shrinking/fading as Kaji jumps.
	var height := maxf(0.0, FLOOR_Y - player.position.y)
	var k := clampf(1.0 - height / 420.0, 0.35, 1.0)
	shadow.position = Vector2(player.position.x, FLOOR_Y + 14.0)
	shadow.scale = Vector2(k, k)
	shadow.modulate.a = 0.45 * k
	shadow.queue_redraw()


func _setup_input() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("jump", [KEY_W, KEY_UP, KEY_SPACE])
	_add_action("crouch", [KEY_S, KEY_DOWN])
	# VFX demo triggers (temporary, until combat exists).
	_add_action("vfx_flash", [KEY_1])
	_add_action("vfx_impact", [KEY_2])
	_add_action("vfx_shock", [KEY_3])
	_add_action("vfx_heavy", [KEY_4])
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
	elif screen_state != "arena":
		pass  # demo VFX hanya di arena; menu menangani tombolnya sendiri
	elif event.is_action_pressed("vfx_flash"):
		demo_hit_flash()
	elif event.is_action_pressed("vfx_impact"):
		demo_impact()
	elif event.is_action_pressed("vfx_shock"):
		demo_shockwave()
	elif event.is_action_pressed("vfx_heavy"):
		demo_heavy()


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
	player.position = Vector2(960, FLOOR_Y)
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


func _build_shadow() -> void:
	shadow = Node2D.new()
	shadow.set_script(preload("res://scripts/shadow.gd"))
	shadow.z_index = -1
	add_child(shadow)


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
	touch_controls.vfx_requested.connect(_on_vfx_requested)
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


func _on_vfx_requested(which: StringName) -> void:
	match which:
		"vfx_flash": demo_hit_flash()
		"vfx_impact": demo_impact()
		"vfx_shock": demo_shockwave()
		"vfx_heavy": demo_heavy()


func _build_hint() -> void:
	var layer := CanvasLayer.new()
	_hint_layer = layer
	add_child(layer)
	var label := Label.new()
	label.text = "Sentuh tombolnya, atau keyboard: A/D jalan, W lompat, S jongkok"
	label.position = Vector2(48, 36)
	label.add_theme_font_size_override("font_size", 30)
	label.modulate = Color(1, 1, 1, 0.55)
	layer.add_child(label)


func _build_music() -> void:
	# Background music: the phonk track from the Music chat (ACE Music online
	# demo, bass-boosted copy), looped by the import settings. Volume is
	# Muse's choice: the track measures about -14.8 LUFS, so -8 dB puts it
	# near -23 LUFS, under future fight sounds. M toggles it.
	music = AudioStreamPlayer.new()
	music.name = "MusikLatar"
	music.stream = preload("res://audio/musik-latar-phonk.mp3")
	add_child(music)
	_apply_music_settings()


func toggle_music() -> void:
	set_music_enabled(not music_enabled)


# --- Menu utama + pengaturan -------------------------------------------

func _build_main_menu() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1  # di atas arena/kontrol sentuh, di bawah cek update
	add_child(layer)
	main_menu = Control.new()
	main_menu.set_script(preload("res://scripts/main_menu.gd"))
	main_menu.update_checker = update_checker
	layer.add_child(main_menu)
	main_menu.start_requested.connect(show_arena)
	main_menu.settings_changed.connect(_on_settings_changed)
	_sync_menu_settings()


func show_menu() -> void:
	screen_state = "menu"
	_stage.visible = false
	player.visible = false
	player.velocity = Vector2.ZERO
	player.set_physics_process(false)
	player.touch_left = false
	player.touch_right = false
	player.touch_jump = false
	player.touch_crouch = false
	shadow.visible = false
	touch_controls.visible = false
	touch_controls.set_process_input(false)
	_hint_layer.visible = false
	_sync_menu_settings()
	main_menu.visible = true
	main_menu.set_process_input(true)
	main_menu.show_title()


func show_arena() -> void:
	screen_state = "arena"
	main_menu.visible = false
	main_menu.set_process_input(false)
	_stage.visible = true
	player.visible = true
	# Spasi/Enter memilih START; jangan sampai Spasi yang masih ditekan
	# langsung membuat Kaji melompat begitu arena muncul.
	player.jump_suppressed = Input.is_action_pressed("jump")
	player.set_physics_process(true)
	shadow.visible = true
	touch_controls.visible = true
	touch_controls.set_process_input(true)
	_hint_layer.visible = true


## Alias untuk tes/alat capture: masuk arena seperti menekan START.
func start_game() -> void:
	show_arena()


func _sync_menu_settings() -> void:
	if main_menu == null:
		return
	main_menu.music_enabled = music_enabled
	main_menu.music_volume_level = music_volume_level
	main_menu.queue_redraw()


func _on_settings_changed(enabled: bool, level: int) -> void:
	music_enabled = enabled
	music_volume_level = clampi(level, 0, 10)
	_apply_music_settings()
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


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("musik", "nyala", music_enabled)
	cfg.set_value("musik", "volume", music_volume_level)
	cfg.save(settings_path)
