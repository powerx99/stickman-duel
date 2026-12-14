extends Node
## Match setup test (v0.5): START -> pilih petarung P1/COM -> pilih
## latar (musik berganti) -> atur waktu/ronde -> arena + HUD timer,
## navigasi kembali, ACAK terundi ke petarung sungguhan, timer habis
## lanjut ronde berikutnya, pertandingan selesai -> MAIN LAGI /
## KEMBALI KE MENU, pilihan + aturan tersimpan antar instance.
## Run: godot --headless --path . res://tests/test_match_setup.tscn

const Characters := preload("res://scripts/characters.gd")

var failures := 0
var main: Node2D
var menu: Control


func _ready() -> void:
	main = preload("res://scenes/main.tscn").instantiate()
	main.settings_path = "user://test_match_setup_settings.cfg"
	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(main.settings_path))
	add_child(main)
	await _frames(5)
	menu = main.main_menu

	_check("defaults 60s/3 rounds, Kaji vs Acak, Arena Gelap",
		main.round_time == 60 and main.round_count == 3
		and main.p1_id == "kaji" and main.com_id == "acak"
		and main.stage_id == "arena" and main.current_track == "phonk",
		"t=%d r=%d p1=%s com=%s stage=%s" % [main.round_time,
			main.round_count, main.p1_id, main.com_id, main.stage_id])

	# START -> pilih petarung P1; kursor jalan ke Zeno.
	_key(KEY_ENTER)
	_check("START -> character P1", menu.screen == "character"
		and menu.char_phase == "p1", "screen=%s" % menu.screen)
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	_key(KEY_DOWN)  # zeton -> yui
	_key(KEY_LEFT)  # yui -> zeno
	_check("cursor on Zeno", Characters.ORDER[menu.char_cursor] == "zeno",
		"cursor=%d" % menu.char_cursor)
	_key(KEY_ENTER)
	_check("P1 Zeno -> COM phase", menu.char_phase == "com"
		and main.p1_id == "zeno", "p1=%s" % main.p1_id)
	# Kembali selangkah ke P1, lalu maju lagi.
	_key(KEY_ESCAPE)
	_check("Esc back to P1 phase", menu.char_phase == "p1",
		"phase=%s" % menu.char_phase)
	_key(KEY_ENTER)
	_key(KEY_LEFT)  # acak -> zeton
	_key(KEY_ENTER)
	_check("COM Zeton -> stage select", menu.screen == "stage"
		and main.com_id == "zeton", "com=%s" % main.com_id)

	# Pilih latar: musik pratinjau berganti mengikuti latar.
	_key(KEY_DOWN)
	_check("Desa Jepang preview music", main.stage_id == "jepang"
		and main.current_track == "jepang" and main.music.playing,
		"stage=%s track=%s" % [main.stage_id, main.current_track])
	_key(KEY_DOWN)
	_check("Kota China preview music", main.stage_id == "china"
		and main.current_track == "china",
		"stage=%s track=%s" % [main.stage_id, main.current_track])
	_key(KEY_UP)
	_key(KEY_ENTER)
	_check("stage -> rules", menu.screen == "rules"
		and main.stage_id == "jepang", "screen=%s" % menu.screen)

	# Atur pertandingan: ronde 3->5, waktu 60->30, lalu MULAI.
	_key(KEY_UP)
	_key(KEY_RIGHT)
	_check("rules ronde 5", main.round_count == 5,
		"ronde=%d" % main.round_count)
	_key(KEY_UP)
	_key(KEY_LEFT)
	_check("rules waktu 30", main.round_time == 30,
		"waktu=%d" % main.round_time)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	await _frames(5)
	_check("arena Zeno vs Zeton di Desa Jepang",
		main.screen_state == "arena" and main.p1_fighter == "zeno"
		and main.com_fighter == "zeton"
		and main.player.get_node("Figure").character_id == "zeno"
		and main.opponent.character_id == "zeton"
		and main.opponent.visible and main.current_track == "jepang",
		"p1=%s com=%s track=%s" % [main.p1_fighter, main.com_fighter,
			main.current_track])
	_check("HUD timer 0:30 ronde 1/5",
		main.match_hud.visible and main.match_hud.timer_text() == "0:30"
		and main.match_hud.current_round == 1
		and main.match_hud.round_count == 5
		and main.match_hud.p1_id == "zeno"
		and main.match_hud.com_id == "zeton",
		"timer=%s" % main.match_hud.timer_text())

	# Pilihan + aturan tersimpan; instance baru mengingatnya.
	var main2: Node2D = preload("res://scenes/main.tscn").instantiate()
	main2.settings_path = main.settings_path
	add_child(main2)
	await _frames(3)
	_check("last choices remembered",
		main2.p1_id == "zeno" and main2.com_id == "zeton"
		and main2.stage_id == "jepang" and main2.round_time == 30
		and main2.round_count == 5,
		"p1=%s com=%s stage=%s t=%d r=%d" % [main2.p1_id, main2.com_id,
			main2.stage_id, main2.round_time, main2.round_count])
	main2.queue_free()
	await _frames(3)

	# ACAK terundi ke petarung sungguhan untuk kedua sisi.
	main.p1_id = "acak"
	main.com_id = "acak"
	main.round_time = 30
	main.round_count = 3
	main.show_arena()
	await _frames(3)
	_check("ACAK resolves to real fighters",
		main.p1_fighter in Characters.REAL
		and main.com_fighter in Characters.REAL,
		"p1=%s com=%s" % [main.p1_fighter, main.com_fighter])

	# Timer habis -> WAKTU HABIS -> ronde 2, posisi + timer reset.
	main.player.position.x = 900.0
	main.time_left = 0.05
	await _frames(10)
	_check("time up -> round_end banner", main.match_phase == "round_end"
		and main.match_hud.phase == "round_end",
		"phase=%s" % main.match_phase)
	await _frames(160)
	_check("next round resets", main.match_phase == "fight"
		and main.current_round == 2 and main.time_left > 28.0
		and absf(main.player.position.x - main.P1_X) < 1.0,
		"round=%d t=%.1f x=%.0f" % [main.current_round, main.time_left,
			main.player.position.x])

	# Ronde terakhir habis -> PERTANDINGAN SELESAI -> MAIN LAGI.
	main.current_round = 3
	main.time_left = 0.05
	await _frames(10)
	_check("final time up -> match_end", main.match_phase == "match_end"
		and main.match_hud.phase == "match_end",
		"phase=%s" % main.match_phase)
	_tap_hud(main.match_hud.end_button_rect(0).get_center())
	await _frames(3)
	_check("MAIN LAGI restarts round 1", main.match_phase == "fight"
		and main.current_round == 1 and main.screen_state == "arena",
		"round=%d" % main.current_round)

	# Selesai lagi -> KEMBALI KE MENU, musik menu phonk lagi.
	main.current_round = 3
	main.time_left = 0.05
	await _frames(10)
	_tap_hud(main.match_hud.end_button_rect(1).get_center())
	await _frames(3)
	_check("KEMBALI KE MENU", main.screen_state == "menu"
		and menu.screen == "title" and main.current_track == "phonk",
		"state=%s track=%s" % [main.screen_state, main.current_track])

	# SETTING dan ATUR PERTANDINGAN sinkron (nilai yang sama).
	menu.open_screen("setting")
	menu.setting_row = 2
	_key(KEY_RIGHT)
	_check("setting waktu syncs rules value", main.round_time == 60
		and menu.round_time == 60, "waktu=%d" % main.round_time)

	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(main.settings_path))
	print("TEST RESULT: %s (%d failures)"
		% ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _key(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.pressed = true
	menu._input(ev)


func _tap_hud(pos: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = pos
	ev.pressed = true
	main.match_hud._input(ev)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _check(name: String, ok: bool, detail: String) -> void:
	print("%s %s — %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1
