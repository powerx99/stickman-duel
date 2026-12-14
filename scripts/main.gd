extends Node2D
## Builds the controller test scene in code: input actions, stage, floor and
## walls, Kaji (CharacterBody2D + procedural figure), ground shadow, and
## on-screen touch buttons (also clickable with the mouse).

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
var _shake := 0.0  # current camera-shake amplitude in px, decays fast


func _ready() -> void:
	_setup_input()
	_build_camera()
	add_child(preload("res://scripts/stage.gd").new())
	_build_bounds()
	_build_player()
	_build_shadow()
	_build_touch_controls()
	_build_update_checker()
	_build_hint()
	_build_music()


func _process(delta: float) -> void:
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
	if event.is_action_pressed("vfx_flash"):
		demo_hit_flash()
	elif event.is_action_pressed("vfx_impact"):
		demo_impact()
	elif event.is_action_pressed("vfx_shock"):
		demo_shockwave()
	elif event.is_action_pressed("vfx_heavy"):
		demo_heavy()
	elif event.is_action_pressed("music_toggle"):
		toggle_music()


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
	music.volume_db = -8.0
	add_child(music)
	music.play()


func toggle_music() -> void:
	if music.playing:
		music.stop()
	else:
		music.play()
