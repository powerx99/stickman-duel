extends Node
## Update checker test: serves tests/fixtures_update/ over local HTTP
## (python3 http.server) and drives scripts/update_checker.gd through
## every case: older version detects update + popup data, download
## completes with matching size/MD5, up-to-date shows no popup, bad
## manifest and offline fail gracefully (no popup, error status).
## Run: godot --headless --path . res://tests/test_update.tscn

const BASE := "http://127.0.0.1:18765"

var failures := 0
var uc: Control
var _server_pid := -1
var _last_check := ""
var _last_download: Variant = null


func _ready() -> void:
	var fixture_dir := ProjectSettings.globalize_path(
		"res://tests/fixtures_update")
	_server_pid = OS.create_process("python3",
		["-m", "http.server", "18765", "--directory", fixture_dir])
	await _frames(90)  # beri server waktu menyala

	uc = Control.new()
	uc.set_script(preload("res://scripts/update_checker.gd"))
	uc.auto_check = false
	uc.install_on_download = false
	add_child(uc)
	uc.check_finished.connect(func(s: String) -> void: _last_check = s)
	uc.download_finished.connect(func(ok: bool) -> void: _last_download = ok)
	await _frames(5)

	# 1) Versi lama (code 2) vs manifest code 3 -> update terdeteksi.
	uc.current_version = "0.2"
	uc.current_version_code = 2
	uc.manifest_url = BASE + "/update.json"
	_last_check = ""
	uc.check_for_update(true)
	await _wait_check()
	_check("older version detects update",
		_last_check == "update" and uc.is_popup_visible()
		and uc._latest_version == "0.3" and uc._latest_code == 3
		and uc._notes == "Versi tes update.",
		"status=%s popup=%s latest=%s/%d" % [_last_check,
			uc.is_popup_visible(), uc._latest_version, uc._latest_code])

	# 2) Unduh APK dari manifest -> selesai, ukuran + MD5 sama persis.
	_last_download = null
	uc.start_download()
	await _wait_download()
	var got_path: String = uc.DOWNLOAD_PATH
	var got_size := FileAccess.get_file_as_bytes(got_path).size() \
		if FileAccess.file_exists(got_path) else -1
	var want_md5 := FileAccess.get_md5(
		"res://tests/fixtures_update/stickman-duel.apk")
	var got_md5 := FileAccess.get_md5(got_path)
	_check("download completes, size+md5 match",
		_last_download == true and got_size == 300000
		and got_md5 == want_md5,
		"ok=%s size=%d md5=%s want=%s" % [_last_download, got_size,
			got_md5, want_md5])
	uc.dismiss_popup()

	# 3) Sudah terbaru (manifest code 2 = terpasang) -> tanpa popup.
	uc.manifest_url = BASE + "/update_uptodate.json"
	_last_check = ""
	uc.check_for_update(true)
	await _wait_check()
	_check("up-to-date shows no popup",
		_last_check == "uptodate" and not uc.is_popup_visible(),
		"status=%s popup=%s" % [_last_check, uc.is_popup_visible()])

	# 4) Manifest rusak (HTML) -> gagal tenang, tanpa popup.
	uc.manifest_url = BASE + "/update_bad.json"
	_last_check = ""
	uc.check_for_update(true)
	await _wait_check()
	_check("bad manifest fails gracefully",
		_last_check == "error" and not uc.is_popup_visible(),
		"status=%s popup=%s" % [_last_check, uc.is_popup_visible()])

	# 5) Offline (port tertutup) -> gagal tenang, tanpa popup.
	uc.manifest_url = "http://127.0.0.1:18766/update.json"
	_last_check = ""
	uc.check_for_update(true)
	await _wait_check()
	_check("offline fails gracefully",
		_last_check == "error" and not uc.is_popup_visible(),
		"status=%s popup=%s" % [_last_check, uc.is_popup_visible()])

	if _server_pid > 0:
		OS.kill(_server_pid)
	print("TEST RESULT: %s (%d failures)"
		% ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _wait_check() -> void:
	for i in range(60 * 20):
		if _last_check != "":
			return
		await get_tree().process_frame


func _wait_download() -> void:
	for i in range(60 * 30):
		if _last_download != null:
			return
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _check(name: String, ok: bool, detail: String) -> void:
	print("%s %s — %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1
