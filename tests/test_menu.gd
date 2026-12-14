extends Node
## Main menu test: game opens on the menu (START, VS ONLINE, SETTING,
## ABOUT), keyboard + tap navigation, START opens character select
## (full flow in test_match_setup), MENU/Esc return, VS ONLINE/ABOUT
## panels open and close, SETTING music/volume/waktu/ronde apply
## immediately and persist to the config file.
## Run: godot --headless --path . res://tests/test_menu.tscn

var failures := 0
var main: Node2D
var menu: Control


func _ready() -> void:
	main = preload("res://scenes/main.tscn").instantiate()
	main.settings_path = "user://test_menu_settings.cfg"
	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(main.settings_path))
	add_child(main)
	await _frames(5)
	menu = main.main_menu

	_check("opens on main menu", main.screen_state == "menu"
		and menu.visible and menu.screen == "title",
		"state=%s screen=%s" % [main.screen_state, menu.screen])
	_check("menu order START/VS ONLINE/SETTING/ABOUT",
		menu.ITEMS == ["START", "VS ONLINE", "SETTING", "ABOUT"],
		"items=%s" % str(menu.ITEMS))
	_check("music plays on menu", main.music.playing
		and main.music.volume_db == -8.0,
		"playing=%s db=%.1f" % [main.music.playing, main.music.volume_db])

	# Kaji tidak bergerak selama menu tampil.
	var x0: float = main.player.position.x
	Input.action_press("move_right")
	await _frames(30)
	Input.action_release("move_right")
	_check("player frozen in menu",
		absf(main.player.position.x - x0) < 1.0,
		"dx=%.1f" % (main.player.position.x - x0))

	# Keyboard: turun ke VS ONLINE, Enter membuka panel, Esc kembali.
	_key(KEY_DOWN)
	_check("down selects VS ONLINE", menu.sel == 1, "sel=%d" % menu.sel)
	_key(KEY_ENTER)
	_check("VS ONLINE panel opens", menu.screen == "vs",
		"screen=%s" % menu.screen)
	_key(KEY_ESCAPE)
	_check("Esc back to title", menu.screen == "title",
		"screen=%s" % menu.screen)

	# Ketuk ABOUT, lalu ketuk KEMBALI.
	_tap(Vector2(960, 921))
	_check("tap ABOUT opens panel", menu.screen == "about",
		"screen=%s" % menu.screen)
	_tap(Vector2(960, 869))
	_check("tap KEMBALI back to title", menu.screen == "title",
		"screen=%s" % menu.screen)

	# SETTING: matikan musik, nyalakan lagi, naikkan volume ke 8.
	_tap(Vector2(960, 837))
	_check("SETTING opens", menu.screen == "setting",
		"screen=%s" % menu.screen)
	_key(KEY_RIGHT)
	_check("music off applies at once", not main.music_enabled
		and not main.music.playing, "enabled=%s" % main.music_enabled)
	_key(KEY_RIGHT)
	_check("music on applies at once", main.music_enabled
		and main.music.playing, "enabled=%s" % main.music_enabled)
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	_check("volume level 8 = -4 dB", main.music_volume_level == 8
		and main.music.volume_db == -4.0,
		"level=%d db=%.1f" % [main.music_volume_level, main.music.volume_db])
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	_check("waktu ronde 90 applies", main.round_time == 90
		and menu.round_time == 90, "waktu=%d" % main.round_time)
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	_check("jumlah ronde 5 applies", main.round_count == 5
		and menu.round_count == 5, "ronde=%d" % main.round_count)
	_key(KEY_ESCAPE)
	_check("Esc from setting back to title", menu.screen == "title",
		"screen=%s" % menu.screen)

	# Pengaturan tersimpan: instance baru membaca nilai yang sama.
	var cfg := ConfigFile.new()
	var loaded := cfg.load(main.settings_path)
	_check("settings file written", loaded == OK
		and int(cfg.get_value("musik", "volume", -1)) == 8
		and bool(cfg.get_value("musik", "nyala", false)),
		"load=%d" % loaded)
	var main2: Node2D = preload("res://scenes/main.tscn").instantiate()
	main2.settings_path = main.settings_path
	add_child(main2)
	await _frames(3)
	_check("settings reload in new instance",
		main2.music_volume_level == 8 and main2.music_enabled
		and main2.music.volume_db == -4.0
		and main2.round_time == 90 and main2.round_count == 5,
		"level=%d db=%.1f" % [main2.music_volume_level,
			main2.music.volume_db])
	main2.queue_free()
	await _frames(3)

	# Tombol M konsisten dengan keadaan SETTING.
	main.toggle_music()
	_check("M toggle syncs menu state", not main.music_enabled
		and not menu.music_enabled and not main.music.playing,
		"enabled=%s menu=%s" % [main.music_enabled, menu.music_enabled])
	main.toggle_music()
	await _frames(2)
	_check("M toggle back on", main.music_enabled and menu.music_enabled
		and main.music.playing, "enabled=%s" % main.music_enabled)

	# Ketuk START: masuk pilih petarung, bukan langsung arena.
	_tap(Vector2(960, 669))
	await _frames(3)
	_check("START opens character select", main.screen_state == "menu"
		and menu.screen == "character" and menu.char_phase == "p1",
		"state=%s screen=%s" % [main.screen_state, menu.screen])
	_tap(Vector2(730, 555))  # slot KAJI
	_check("tap KAJI -> COM phase", menu.char_phase == "com"
		and main.p1_id == "kaji", "phase=%s p1=%s" % [menu.char_phase, main.p1_id])
	_tap(Vector2(730, 707))  # slot ACAK untuk COM
	_check("tap ACAK -> stage select", menu.screen == "stage"
		and main.com_id == "acak", "screen=%s com=%s" % [menu.screen, main.com_id])
	_tap(Vector2(1242, 928))  # LANJUT
	_check("stage -> rules", menu.screen == "rules",
		"screen=%s" % menu.screen)
	_tap(Vector2(1130, 878))  # MULAI BERTARUNG
	await _frames(5)
	_check("MULAI enters arena", main.screen_state == "arena"
		and not menu.visible and main.touch_controls.visible
		and main.match_hud.visible and main.opponent.visible,
		"state=%s" % main.screen_state)
	_check("music keeps playing in arena", main.music.playing,
		"playing=%s" % main.music.playing)
	var ax: float = main.player.position.x
	Input.action_press("move_right")
	await _frames(30)
	Input.action_release("move_right")
	_check("fighter walks in arena", main.player.position.x - ax > 100.0,
		"dx=%.1f" % (main.player.position.x - ax))

	# Tombol sentuh MENU kembali ke menu utama.
	_touch_button(Vector2(133, 340))
	await _frames(3)
	_check("MENU touch button back to menu",
		main.screen_state == "menu" and menu.visible
		and menu.screen == "title", "state=%s" % main.screen_state)

	# Alur keyboard penuh: Enter x4 sampai arena, Esc kembali.
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	await _frames(3)
	_check("keyboard flow enters arena", main.screen_state == "arena",
		"state=%s screen=%s" % [main.screen_state, menu.screen])
	main._unhandled_input(_key_event(KEY_ESCAPE))
	await _frames(3)
	_check("Esc in arena back to menu", main.screen_state == "menu",
		"state=%s" % main.screen_state)

	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(main.settings_path))
	print("TEST RESULT: %s (%d failures)"
		% ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _key_event(key: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.pressed = true
	return ev


func _key(key: Key) -> void:
	menu._input(_key_event(key))


func _tap(pos: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = pos
	ev.pressed = true
	menu._input(ev)


func _touch_button(pos: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = pos
	ev.pressed = true
	main.touch_controls._input(ev)
	ev.pressed = false
	main.touch_controls._input(ev)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _check(name: String, ok: bool, detail: String) -> void:
	print("%s %s — %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1
