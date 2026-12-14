extends Node
## Background music test: the phonk track from the Music chat is loaded,
## set to loop, playing from scene start at background level, and the
## M toggle stops/restarts it.
## Run: godot --headless --path . res://tests/test_music.tscn

var failures := 0


func _ready() -> void:
	var main: Node2D = preload("res://scenes/main.tscn").instantiate()
	main.settings_path = "user://test_music_settings.cfg"
	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(main.settings_path))
	add_child(main)
	await _frames(5)
	var music: AudioStreamPlayer = main.music

	_check("music player exists", music != null, "")
	_check("stream loaded", music.stream != null
		and music.stream.resource_path == "res://audio/musik-latar-phonk.mp3",
		"path=%s" % music.stream.resource_path)
	_check("track length about 59 s", absf(music.stream.get_length() - 59.36) < 1.0,
		"length=%.2f" % music.stream.get_length())
	_check("loop enabled", music.stream.loop, "loop=%s" % music.stream.loop)
	_check("playing from start (menu)", music.playing,
		"playing=%s" % music.playing)
	_check("opens on main menu", main.screen_state == "menu"
		and main.main_menu.visible, "state=%s" % main.screen_state)
	_check("background volume -8 dB", music.volume_db == -8.0,
		"volume_db=%.1f" % music.volume_db)

	main.toggle_music()
	_check("toggle stops music", not music.playing, "playing=%s" % music.playing)
	main.toggle_music()
	await _frames(2)
	_check("toggle restarts music", music.playing, "playing=%s" % music.playing)

	print("TEST RESULT: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _check(name: String, ok: bool, detail: String) -> void:
	print("%s %s — %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1
