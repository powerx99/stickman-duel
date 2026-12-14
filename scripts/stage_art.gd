extends RefCounted
## Gambar latar tempat (v0.5) digambar dari kode di ruang desain
## 1920x1080, dipakai arena (layar penuh, scripts/stage.gd) dan
## pratinjau PILIH LATAR di menu. Empat latar mode normal:
## arena gelap (bawaan), desa Jepang sakura, kota China naga,
## kota senja. Arena turnamen TIDAK di sini (aturan kanzo: hanya
## VS ONLINE). Semua gambar adalah pilihan Muse mengikuti sheet
## latar yang sudah ada (torii/Fuji/kelopak; pagoda/paifang/lampion/
## naga; gedung/neon senja), disederhanakan supaya terbaca di HP
## dan petarung tetap kontras di depannya. Lantai selalu y=920.

const FLOOR_Y := 920.0
const ORDER := ["arena", "jepang", "china", "kota"]
const NAMES := {
	"arena": "ARENA GELAP",
	"jepang": "DESA JEPANG",
	"china": "KOTA CHINA",
	"kota": "KOTA SENJA",
}
const DESCS := {
	"arena": "Arena duel gelap. Musik phonk.",
	"jepang": "Desa sakura, torii dan Gunung Fuji. Musik phonk melodi Jepang.",
	"china": "Pagoda, lampion dan naga. Musik hip hop melodi China.",
	"kota": "Trotoar kota saat senja, lampu neon. Musik phonk.",
}

var _c: CanvasItem
var _rect: Rect2
var _sx := 1.0
var _sy := 1.0
var _t := 0.0
var _font: Font


static func draw_stage(c: CanvasItem, rect: Rect2, stage_id: String,
		t: float, font: Font = null) -> void:
	var art = load("res://scripts/stage_art.gd").new()
	art._c = c
	art._rect = rect
	art._sx = rect.size.x / 1920.0
	art._sy = rect.size.y / 1080.0
	art._t = t
	art._font = font
	match stage_id:
		"jepang": art._jepang()
		"china": art._china()
		"kota": art._kota()
		_: art._arena()


# --- pembantu koordinat -------------------------------------------------

func _p(x: float, y: float) -> Vector2:
	return _rect.position + Vector2(x * _sx, y * _sy)


func _w(width: float) -> float:
	return maxf(1.0, width * (_sx + _sy) * 0.5)


func _rect_d(x: float, y: float, w: float, h: float, col: Color) -> void:
	_c.draw_rect(Rect2(_p(x, y), Vector2(w * _sx, h * _sy)), col)


func _line(a: Vector2, b: Vector2, col: Color, width: float) -> void:
	_c.draw_line(_p(a.x, a.y), _p(b.x, b.y), col, _w(width), true)


func _circle(x: float, y: float, r: float, col: Color) -> void:
	_c.draw_circle(_p(x, y), r * (_sx + _sy) * 0.5, col)


func _poly(pts: Array, col: Color) -> void:
	var out := PackedVector2Array()
	for pt in pts:
		out.append(_p(pt.x, pt.y))
	_c.draw_colored_polygon(out, col)


func _sky_bands(top: Color, mid: Color, low: Color) -> void:
	# Gradasi kasar gaya pixel: pita-pita mendatar.
	for i in range(12):
		var u := float(i) / 11.0
		var col := top.lerp(mid, u * 2.0) if u < 0.5 \
			else mid.lerp(low, (u - 0.5) * 2.0)
		_rect_d(0, i * FLOOR_Y / 12.0, 1920, FLOOR_Y / 12.0 + 2, col)


func _floor(col: Color, line_col: Color) -> void:
	_rect_d(0, FLOOR_Y, 1920, 1080 - FLOOR_Y, col)
	_line(Vector2(0, FLOOR_Y), Vector2(1920, FLOOR_Y), line_col, 4)


func _posts() -> void:
	for x in [110.0, 1810.0]:
		_rect_d(x - 5, FLOOR_Y - 430, 10, 430, Color(0.16, 0.18, 0.24, 0.8))
		_circle(x, FLOOR_Y - 445, 13, Color(0.45, 0.20, 0.16))


# --- ARENA GELAP (bawaan, sama seperti v0.4) ----------------------------

func _arena() -> void:
	_rect_d(0, 0, 1920, 1080, Color(0.043, 0.047, 0.07))
	for i in range(24, 0, -1):
		_circle(960, 620, float(i) * 46.0, Color(0.10, 0.11, 0.16, 0.05))
	_floor(Color(0.09, 0.10, 0.13), Color(0.35, 0.39, 0.50))
	for x in range(120, 1920, 240):
		_line(Vector2(x, FLOOR_Y + 6), Vector2(x - 60, 1080),
			Color(0.13, 0.14, 0.18), 3)
	_posts()


# --- DESA JEPANG --------------------------------------------------------

func _jepang() -> void:
	_sky_bands(Color("#2b2a4a"), Color("#7a4a63"), Color("#d98a6a"))
	_circle(1560, 300, 92, Color(1.0, 0.72, 0.45, 0.35))  # halo matahari
	_circle(1560, 300, 62, Color("#ffb37a"))
	# Gunung Fuji bersalju di kiri-tengah.
	_poly([Vector2(120, 760), Vector2(560, 330), Vector2(1000, 760)],
		Color("#4a4468"))
	_poly([Vector2(452, 452), Vector2(560, 330), Vector2(668, 452),
		Vector2(612, 486), Vector2(560, 452), Vector2(508, 486)],
		Color("#e8e4f2"))
	# Bukit jauh.
	_poly([Vector2(0, 920), Vector2(0, 740), Vector2(480, 660),
		Vector2(1050, 760), Vector2(1500, 680), Vector2(1920, 780),
		Vector2(1920, 920)], Color("#33304f"))
	# Rumah-rumah desa: badan gelap, atap segitiga, jendela menyala.
	for house in [[150, 700, 260], [470, 740, 210], [1180, 730, 240],
			[1520, 700, 280]]:
		var x: float = house[0]
		var y: float = house[1]
		var w: float = house[2]
		_rect_d(x, y, w, FLOOR_Y - y, Color("#241f33"))
		_poly([Vector2(x - 26, y), Vector2(x + w / 2, y - 92),
			Vector2(x + w + 26, y)], Color("#17131f"))
		for i in range(3):
			_rect_d(x + 28 + i * (w - 70) / 2.0, y + 52, 34, 44,
				Color("#ffd98a"))
	# Torii merah di tengah belakang petarung.
	var torii := Color("#a83226")
	var torii_dark := Color("#7c241a")
	_rect_d(862, 470, 34, 450, torii_dark)
	_rect_d(1024, 470, 34, 450, torii_dark)
	_rect_d(790, 420, 340, 40, torii)
	_rect_d(822, 540, 276, 30, torii)
	_rect_d(946, 460, 28, 80, torii)
	# Pohon sakura kiri/kanan: batang + gumpalan merah muda.
	for tree_x in [300.0, 1660.0]:
		_line(Vector2(tree_x, 920), Vector2(tree_x - 30, 640),
			Color("#2a1d24"), 34)
		_line(Vector2(tree_x - 20, 700), Vector2(tree_x - 170, 560),
			Color("#2a1d24"), 20)
		_line(Vector2(tree_x - 24, 680), Vector2(tree_x + 150, 540),
			Color("#2a1d24"), 20)
		for blob in [[0, 500, 150], [-150, 560, 105], [140, 545, 110],
				[-60, 440, 95], [80, 450, 90]]:
			_circle(tree_x + blob[0], blob[1], blob[2],
				Color(0.92, 0.55, 0.68, 0.85))
			_circle(tree_x + blob[0] - 26, blob[1] - 26, blob[2] * 0.55,
				Color(0.98, 0.72, 0.82, 0.8))
	_floor(Color("#2e2438"), Color("#8a6a72"))
	# Jalan batu di tengah lantai.
	_poly([Vector2(760, 920), Vector2(1160, 920), Vector2(1300, 1080),
		Vector2(620, 1080)], Color("#3d3049"))
	# Kelopak jatuh (deterministik, bergerak dengan waktu).
	for i in range(36):
		var seed := float(i) * 137.5
		var px := fmod(seed + _t * (26.0 + fmod(seed, 30.0)), 1920.0)
		var py := fmod(seed * 1.7 + _t * (34.0 + fmod(seed, 26.0)), 900.0)
		px += sin(_t * 1.6 + seed) * 26.0
		_rect_d(px, py, 13, 9, Color(0.98, 0.70, 0.82, 0.85))
	_posts()


# --- KOTA CHINA ---------------------------------------------------------

func _china() -> void:
	_sky_bands(Color("#241f3d"), Color("#5e3350"), Color("#c96a4a"))
	_circle(330, 250, 54, Color("#ffd9a0"))  # bulan/matahari rendah
	_circle(330, 250, 86, Color(1.0, 0.75, 0.45, 0.25))
	# Puncak karst berlapis.
	_poly([Vector2(0, 920), Vector2(0, 620), Vector2(180, 380),
		Vector2(330, 640), Vector2(470, 460), Vector2(620, 920)],
		Color("#38304f"))
	_poly([Vector2(1300, 920), Vector2(1450, 420), Vector2(1600, 660),
		Vector2(1740, 470), Vector2(1920, 700), Vector2(1920, 920)],
		Color("#38304f"))
	# Naga siluet melayang (badan segmen mengikuti gelombang).
	var dragon := Color(0.10, 0.09, 0.16, 0.92)
	var prev := Vector2.ZERO
	for i in range(26):
		var u := float(i) / 25.0
		var dx := 480.0 + u * 980.0
		var dy := 300.0 + sin(u * 9.0 + _t * 0.9) * 54.0 - u * 40.0
		var r := 30.0 * (1.0 - u * 0.55)
		_circle(dx, dy, r, dragon)
		if i > 0:
			_line(prev, Vector2(dx, dy), dragon, r * 1.5)
		# Sirip punggung kecil.
		_poly([Vector2(dx - 12, dy - r * 0.7), Vector2(dx + 4, dy - r - 26),
			Vector2(dx + 16, dy - r * 0.6)], Color("#8a3324"))
		prev = Vector2(dx, dy)
	# Kepala naga di ujung kiri + mata menyala + tanduk.
	var head := Vector2(452, 300 + sin(_t * 0.9) * 54.0)
	_circle(head.x, head.y, 40, dragon)
	_poly([head + Vector2(-58, 6), head + Vector2(-6, -18),
		head + Vector2(-2, 24)], dragon)
	_line(head + Vector2(6, -34), head + Vector2(38, -78),
		Color("#c9973f"), 9)
	_circle(head.x - 16, head.y - 10, 7, Color("#ffd23f"))
	# Pagoda bertingkat di kiri.
	var px := 210.0
	for tier in range(4):
		var w := 300.0 - tier * 52.0
		var y := 800.0 - tier * 118.0
		_rect_d(px - w / 2 + 34, y - 84, w - 68, 84, Color("#2c2338"))
		_poly([Vector2(px - w / 2 - 22, y - 78), Vector2(px, y - 138),
			Vector2(px + w / 2 + 22, y - 78), Vector2(px + w / 2 - 30, y - 66),
			Vector2(px - w / 2 + 30, y - 66)], Color("#17131f"))
		_rect_d(px - 20, y - 62, 40, 48, Color("#ffd98a"))
	_line(Vector2(px, 800 - 4 * 118 + 40), Vector2(px, 800 - 4 * 118 - 30),
		Color("#c9973f"), 8)
	# Paifang (gerbang) di kanan.
	var gate := Color("#5e2a22")
	_rect_d(1562, 560, 40, 360, gate)
	_rect_d(1762, 560, 40, 360, gate)
	_rect_d(1480, 500, 404, 34, Color("#7c3628"))
	_poly([Vector2(1450, 500), Vector2(1682, 436), Vector2(1914, 500),
		Vector2(1850, 500), Vector2(1682, 462), Vector2(1514, 500)],
		Color("#17131f"))
	_rect_d(1520, 620, 324, 26, gate)
	# Rumah + lampion gantung menyala.
	for house in [[560, 760, 250], [880, 790, 220], [1150, 760, 250]]:
		var x: float = house[0]
		var y: float = house[1]
		var w: float = house[2]
		_rect_d(x, y, w, FLOOR_Y - y, Color("#241c30"))
		_poly([Vector2(x - 24, y), Vector2(x + w / 2, y - 76),
			Vector2(x + w + 24, y)], Color("#14101d"))
		for i in range(2):
			_rect_d(x + 36 + i * (w - 110), y + 44, 40, 50,
				Color("#ffd98a"))
	for i in range(9):
		var lx := 520.0 + i * 112.0
		var ly := 600.0 + sin(float(i) * 1.3) * 26.0
		_line(Vector2(lx, ly - 70), Vector2(lx, ly - 24),
			Color(0, 0, 0, 0.5), 4)
		_circle(lx, ly, 30, Color(1.0, 0.45, 0.20, 0.30))
		_circle(lx, ly, 21, Color("#e2542e"))
		_rect_d(lx - 13, ly - 26, 26, 8, Color("#c9973f"))
		_rect_d(lx - 13, ly + 18, 26, 8, Color("#c9973f"))
	_floor(Color("#2c2233"), Color("#96705a"))
	# Jalan batu di tengah lantai.
	_poly([Vector2(760, 920), Vector2(1160, 920), Vector2(1300, 1080),
		Vector2(620, 1080)], Color("#3d2c40"))
	_posts()


# --- KOTA SENJA ---------------------------------------------------------

func _kota() -> void:
	_sky_bands(Color("#232946"), Color("#6a3d5e"), Color("#e07a4a"))
	_circle(1620, 240, 48, Color("#f2ead8"))  # bulan
	_circle(1598, 226, 42, Color("#3a3560"))
	# Gedung jauh + jendela menyala (deterministik).
	var buildings := [[0, 420, 240], [250, 300, 200], [460, 500, 260],
		[730, 350, 210], [950, 460, 250], [1210, 320, 200],
		[1420, 520, 260], [1690, 390, 230]]
	for b in buildings:
		var x: float = b[0]
		var top: float = b[1]
		var w: float = b[2]
		_rect_d(x, top, w, FLOOR_Y - top, Color("#1d1f33"))
		for row in range(6):
			for col in range(4):
				var seed := int(x) * 7 + row * 31 + col * 17
				if seed % 3 != 0:
					_rect_d(x + 24 + col * (w - 60) / 3.0,
						top + 36 + row * 74, 30, 40,
						Color(1.0, 0.82, 0.52, 0.85))
	# Papan neon.
	_neon(120, 560, 300, 92, Color("#ff3dc8"), "DUEL")
	_neon(1500, 600, 320, 92, Color("#35e0ff"), "POWER X99")
	_neon(790, 520, 340, 84, Color("#ffd23f"), "STICKMAN")
	# Toko di kaki gedung + lampu jalan.
	_rect_d(0, 800, 1920, 120, Color("#171a2a"))
	for x in range(60, 1920, 240):
		_rect_d(x, 824, 150, 96, Color(1.0, 0.78, 0.48, 0.28))
	for lamp_x in [340.0, 960.0, 1580.0]:
		_line(Vector2(lamp_x, 920), Vector2(lamp_x, 640),
			Color("#0f1120"), 12)
		_circle(lamp_x, 622, 44, Color(1.0, 0.80, 0.45, 0.28))
		_circle(lamp_x, 622, 17, Color("#ffd98a"))
	_floor(Color("#23263a"), Color("#7a8099"))
	# Garis trotoar/jalan.
	for x in range(0, 1920, 160):
		_rect_d(x + 20, 1006, 84, 12, Color(1, 1, 1, 0.35))
	_posts()


func _neon(x: float, y: float, w: float, h: float, col: Color,
		text: String) -> void:
	_rect_d(x, y, w, h, Color(0.05, 0.05, 0.10, 0.88))
	_c.draw_rect(Rect2(_p(x, y), Vector2(w * _sx, h * _sy)), col, false,
		_w(6))
	if _font != null:
		var size := int(h * 0.52 * _sy)
		var tw := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT,
			-1, size).x
		_c.draw_string(_font,
			_p(x + w / 2, y + h / 2) + Vector2(-tw / 2, size * 0.36),
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
