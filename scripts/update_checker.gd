extends Control
## In-game update checker (permintaan kanzo 2026-12-14: "Buatkan cek
## update di dalam game").
##
## Cara kerja: saat game mulai (dan lewat tombol CEK UPDATE kiri atas)
## game mengambil file manifest JSON kecil dari MANIFEST_URL. Kalau
## version_code di manifest lebih besar dari versi terpasang, muncul
## popup "Update tersedia" dengan tombol UPDATE / NANTI. UPDATE
## mengunduh APK baru (ada bar kemajuan) lalu memicu pemasangan Android;
## Android selalu minta konfirmasi pasang dari pengguna (di luar Play
## Store tidak bisa diam-diam). Semua kegagalan (tidak ada internet,
## manifest rusak, unduhan gagal) ditampilkan singkat dalam Bahasa
## Indonesia dan tidak pernah menghalangi permainan.
##
## Manifest contoh (template-nya ada di update.json akar proyek):
##   {"version": "0.3", "version_code": 3,
##    "apk_url": "https://.../stickman-duel-android.apk",
##    "notes": "Catatan rilis singkat."}

signal check_finished(status: String)  # "update", "uptodate", "error"
signal download_finished(ok: bool)

# =====================================================================
# GANTI BARIS INI SAJA saat hosting manifest+APK sudah dipilih kanzo.
# URL harus menunjuk langsung ke file update.json (JSON mentah, bukan
# halaman web). Selama masih placeholder, cek update akan gagal dengan
# tenang (tidak ada popup, game jalan seperti biasa).
const MANIFEST_URL := "https://raw.githubusercontent.com/powerx99/stickman-duel/main/update.json"
# =====================================================================

const VERSION := "0.8"       # harus sama dengan version/name di preset
const VERSION_CODE := 8      # harus sama dengan version/code di preset
const DOWNLOAD_PATH := "user://stickman-duel-update.apk"

# Bisa ditimpa tes / alat capture.
var manifest_url := MANIFEST_URL
var current_version := VERSION
var current_version_code := VERSION_CODE
var auto_check := true
var install_on_download := true

var _state := "idle"  # idle, checking, popup, downloading, downloaded
var _latest_version := ""
var _latest_code := 0
var _apk_url := ""
var _notes := ""
var _status_text := ""   # toast singkat (hasil cek manual / error)
var _status_until := 0.0
var _progress := -1.0    # 0..1, -1 = ukuran belum diketahui
var _downloaded_mb := 0.0
var _manual := false
var _font: Font
var _http_manifest: HTTPRequest
var _http_download: HTTPRequest

const BTN_CHECK := Rect2(48, 184, 248, 64)
const PANEL := Rect2(460, 220, 1000, 600)
const BTN_UPDATE := Rect2(600, 660, 340, 96)
const BTN_LATER := Rect2(980, 660, 340, 96)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()
	_http_manifest = HTTPRequest.new()
	_http_manifest.timeout = 15.0
	add_child(_http_manifest)
	_http_manifest.request_completed.connect(_on_manifest_completed)
	_http_download = HTTPRequest.new()
	_http_download.timeout = 0.0  # unduhan APK besar, jangan diputus waktu
	_http_download.download_chunk_size = 262144
	add_child(_http_download)
	_http_download.request_completed.connect(_on_download_completed)
	if auto_check and DisplayServer.get_name() != "headless":
		# Cek otomatis sesaat setelah game mulai; gagal = diam saja.
		get_tree().create_timer(1.5).timeout.connect(
			func() -> void: check_for_update(false))


func _process(_delta: float) -> void:
	if _state == "downloading":
		var got := _http_download.get_downloaded_bytes()
		var total := _http_download.get_body_size()
		_downloaded_mb = got / 1048576.0
		_progress = float(got) / float(total) if total > 0 else -1.0
		queue_redraw()
	elif _status_text != "" and Time.get_ticks_msec() / 1000.0 > _status_until:
		_status_text = ""
		queue_redraw()


func is_popup_visible() -> bool:
	return _state in ["popup", "downloading", "downloaded"]


# --- Cek manifest -----------------------------------------------------

func check_for_update(manual: bool) -> void:
	if _state in ["checking", "downloading"]:
		return
	_manual = manual
	_state = "checking"
	if manual:
		_show_status("Mengecek update...")
	var url := manifest_url
	url += ("&" if "?" in url else "?") + "t=%d" % int(Time.get_unix_time_from_system())
	var err := _http_manifest.request(url)
	if err != OK:
		_state = "idle"
		_fail("Tidak bisa mengecek update. Coba lagi nanti.")


func _on_manifest_completed(result: int, code: int, _headers: PackedStringArray,
		body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_state = "idle"
		_fail("Tidak bisa mengecek update. Periksa internet, lalu coba lagi.")
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY \
			or not data.has("version_code") or not data.has("apk_url") \
			or not String(data.apk_url).begins_with("http"):
		_state = "idle"
		_fail("Data update tidak terbaca. Coba lagi nanti.")
		return
	_latest_code = int(data.version_code)
	_latest_version = String(data.get("version", str(_latest_code)))
	_apk_url = String(data.apk_url)
	_notes = String(data.get("notes", ""))
	if _latest_code > current_version_code:
		_state = "popup"
		_status_text = ""
		queue_redraw()
		check_finished.emit("update")
	else:
		_state = "idle"
		if _manual:
			_show_status("Sudah versi terbaru (v%s)." % current_version)
		check_finished.emit("uptodate")


func _fail(message: String) -> void:
	# Cek otomatis gagal diam-diam; cek manual diberi tahu singkat.
	if _manual:
		_show_status(message)
	queue_redraw()
	check_finished.emit("error")


func _show_status(text: String) -> void:
	_status_text = text
	_status_until = Time.get_ticks_msec() / 1000.0 + 4.0
	queue_redraw()


# --- Unduh + pasang ---------------------------------------------------

func start_download() -> void:
	if _state != "popup" or _apk_url == "":
		return
	_state = "downloading"
	_progress = -1.0
	_downloaded_mb = 0.0
	_http_download.download_file = DOWNLOAD_PATH
	var err := _http_download.request(_apk_url)
	if err != OK:
		_state = "popup"
		_show_status("Unduhan gagal dimulai. Coba lagi.")
		download_finished.emit(false)
	queue_redraw()


func _on_download_completed(result: int, code: int, _headers: PackedStringArray,
		_body: PackedByteArray) -> void:
	var size := 0
	if FileAccess.file_exists(DOWNLOAD_PATH):
		size = FileAccess.get_file_as_bytes(DOWNLOAD_PATH).size()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or size == 0:
		_state = "popup"
		_show_status("Unduhan gagal. Periksa internet, lalu coba lagi.")
		queue_redraw()
		download_finished.emit(false)
		return
	_state = "downloaded"
	queue_redraw()
	download_finished.emit(true)
	if install_on_download:
		install_downloaded()


func install_downloaded() -> void:
	# Android akan menampilkan konfirmasi pasang; itu wajib dari sistem.
	# Pengguna mungkin juga harus mengizinkan "pasang aplikasi tidak
	# dikenal" untuk game ini sekali saja.
	var path := ProjectSettings.globalize_path(DOWNLOAD_PATH)
	var err := OS.shell_open(path)
	if err != OK:
		_show_status("Tidak bisa membuka pemasang. File ada di: " + path)


func dismiss_popup() -> void:
	if _state in ["popup", "downloaded"]:
		_state = "idle"
		queue_redraw()


## Untuk capture/tes: tampilkan popup dengan data contoh.
func show_update_popup(version: String, notes: String) -> void:
	_latest_version = version
	_notes = notes
	_state = "popup"
	queue_redraw()


# --- Input ------------------------------------------------------------

func _input(event: InputEvent) -> void:
	var pos := Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	if pos == Vector2.INF:
		return
	if is_popup_visible():
		if _state == "popup" and BTN_UPDATE.grow(8).has_point(pos):
			start_download()
		elif _state == "downloaded" and BTN_UPDATE.grow(8).has_point(pos):
			install_downloaded()
		elif _state != "downloading" and BTN_LATER.grow(8).has_point(pos):
			dismiss_popup()
	elif BTN_CHECK.grow(8).has_point(pos):
		check_for_update(true)


# --- Gambar: gaya pixel semi-transparan seperti kontrol sentuh --------

func _draw() -> void:
	_draw_rect_button(BTN_CHECK, "CEK UPDATE", 28)
	_draw_label("v" + current_version, Vector2(72, 286), 26,
		Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_LEFT)
	if _status_text != "" and not is_popup_visible():
		var w := _font.get_string_size(_status_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var rect := Rect2(960 - w / 2 - 28, 120, w + 56, 68)
		draw_rect(rect, Color(0.05, 0.06, 0.10, 0.78))
		draw_rect(rect, Color(1, 1, 1, 0.45), false, 4.0)
		_draw_label(_status_text, rect.get_center(), 30,
			Color(1, 1, 1, 0.92))
	if is_popup_visible():
		_draw_popup()


func _draw_popup() -> void:
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0, 0, 0, 0.55))
	draw_rect(PANEL, Color(0.05, 0.06, 0.10, 0.94))
	draw_rect(PANEL, Color(1, 1, 1, 0.85), false, 6.0)
	draw_rect(PANEL.grow(-14), Color(1, 1, 1, 0.18), false, 3.0)
	_draw_label("UPDATE TERSEDIA", Vector2(960, 320), 56,
		Color(1, 0.85, 0.35, 1))
	_draw_label("Versi %s  (sekarang v%s)" % [_latest_version, current_version],
		Vector2(960, 392), 38, Color(1, 1, 1, 0.95))
	if _notes != "":
		draw_multiline_string(_font, Vector2(560, 452), _notes,
			HORIZONTAL_ALIGNMENT_CENTER, 800, 30, -1, Color(1, 1, 1, 0.78))
	match _state:
		"popup":
			_draw_label("Android akan minta konfirmasi pasang sekali.",
				Vector2(960, 622), 27, Color(1, 1, 1, 0.6))
			_draw_rect_button(BTN_UPDATE, "UPDATE", 40, true)
			_draw_rect_button(BTN_LATER, "NANTI", 40)
		"downloading":
			var bar := Rect2(560, 560, 800, 44)
			draw_rect(bar, Color(1, 1, 1, 0.15))
			if _progress >= 0.0:
				draw_rect(Rect2(bar.position,
					Vector2(bar.size.x * _progress, bar.size.y)),
					Color(1, 0.85, 0.35, 0.95))
				_draw_label("Mengunduh... %d%%" % int(_progress * 100),
					Vector2(960, 652), 32, Color(1, 1, 1, 0.92))
			else:
				_draw_label("Mengunduh... %.1f MB" % _downloaded_mb,
					Vector2(960, 652), 32, Color(1, 1, 1, 0.92))
		"downloaded":
			_draw_label("Unduhan selesai. Android akan minta konfirmasi pasang.",
				Vector2(960, 590), 30, Color(1, 1, 1, 0.92))
			_draw_rect_button(BTN_UPDATE, "PASANG", 40, true)
			_draw_rect_button(BTN_LATER, "NANTI", 40)


func _draw_rect_button(rect: Rect2, label: String, size: int,
		accent := false) -> void:
	var fill := Color(1, 0.85, 0.35, 0.28) if accent \
		else Color(0.05, 0.06, 0.10, 0.42)
	var ring := Color(1, 0.85, 0.35, 0.95) if accent \
		else Color(1, 1, 1, 0.45)
	draw_rect(rect, fill)
	draw_rect(rect, ring, false, 4.0)
	_draw_label(label, rect.get_center(), size, Color(1, 1, 1, 0.92))


func _draw_label(text: String, center: Vector2, size: int, ink: Color,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := center.x - w / 2.0 if align == HORIZONTAL_ALIGNMENT_CENTER else center.x
	draw_string(_font, Vector2(x, center.y + size * 0.36), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
