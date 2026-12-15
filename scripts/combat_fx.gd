extends Node2D
## Efek kombat v0.6 di atas VFX dasar (scripts/vfx.gd): angka
## damage melayang, lengkung tebasan pedang/katana, gelombang
## tanah, semburan api Zeno, dan perisai tangkis. Satu node
## memegang daftar efek berumur pendek dan menggambar semuanya;
## main.gd memanggil spawn_* saat serangan mengenai/tertangkis.

var _fx: Array[Dictionary] = []
var _font: Font


func _ready() -> void:
	z_index = 60
	_font = ThemeDB.fallback_font


func _process(delta: float) -> void:
	if _fx.is_empty():
		return
	for i in range(_fx.size() - 1, -1, -1):
		_fx[i]["age"] = float(_fx[i]["age"]) + delta
		if float(_fx[i]["age"]) >= float(_fx[i]["dur"]):
			_fx.remove_at(i)
	queue_redraw()


func clear_all() -> void:
	_fx.clear()
	queue_redraw()


func damage_number(pos: Vector2, amount: int, col: Color,
		big: bool = false) -> void:
	_fx.append({"kind": "dmg", "pos": pos + Vector2(randf_range(-24, 24), 0),
		"age": 0.0, "dur": 0.95, "text": str(amount), "color": col,
		"size": 64 if big else 46})


func label_pop(pos: Vector2, text: String, col: Color) -> void:
	_fx.append({"kind": "dmg", "pos": pos, "age": 0.0, "dur": 0.8,
		"text": text, "color": col, "size": 36})


## Lengkung tebasan: busur tebal menyapu di depan penyerang.
func slash_arc(pos: Vector2, facing: int, col: Color,
		radius: float = 240.0) -> void:
	_fx.append({"kind": "arc", "pos": pos, "age": 0.0, "dur": 0.28,
		"facing": facing, "color": col, "radius": radius})


## Gelombang tanah berjalan searah hadap (Injakan Api/Hantaman Tanah).
func ground_wave(pos: Vector2, facing: int, col: Color,
		distance: float) -> void:
	_fx.append({"kind": "wave", "pos": pos, "age": 0.0, "dur": 0.55,
		"facing": facing, "color": col, "distance": distance})


## Kerucut semburan api hitam-merah dari mulut Zeno.
func fire_breath(pos: Vector2, facing: int, length: float) -> void:
	_fx.append({"kind": "breath", "pos": pos, "age": 0.0, "dur": 0.8,
		"facing": facing, "color": Color("#ff2a1a"), "distance": length})


## Perisai tangkis: busur vertikal di depan petarung yang menangkis.
func block_shield(pos: Vector2, facing: int, col: Color) -> void:
	_fx.append({"kind": "shield", "pos": pos, "age": 0.0, "dur": 0.30,
		"facing": facing, "color": col})


func _draw() -> void:
	for fx in _fx:
		var t := clampf(float(fx["age"]) / float(fx["dur"]), 0.0, 1.0)
		match String(fx["kind"]):
			"dmg":
				_draw_damage(fx, t)
			"arc":
				_draw_arc_fx(fx, t)
			"wave":
				_draw_wave(fx, t)
			"breath":
				_draw_breath(fx, t)
			"shield":
				_draw_shield(fx, t)


func _draw_damage(fx: Dictionary, t: float) -> void:
	var pos: Vector2 = fx["pos"] + Vector2(0, -120.0 * t)
	var size := int(fx["size"])
	var col: Color = fx["color"]
	col.a = 1.0 - t * t
	var text := String(fx["text"])
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		size).x
	var at := pos + Vector2(-w / 2.0, 0)
	draw_string(_font, at + Vector2(3, 3), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, col.a * 0.85))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _draw_arc_fx(fx: Dictionary, t: float) -> void:
	var center: Vector2 = fx["pos"]
	var f := float(fx["facing"])
	var col: Color = fx["color"]
	var radius := float(fx["radius"]) * (0.75 + 0.35 * t)
	# Sapuan dari atas ke bawah (arah hadap kanan); cermin untuk kiri.
	var a0 := -1.25
	var a1 := lerpf(-1.25, 0.85, t)
	var steps := 18
	for i in range(steps):
		var u := float(i) / float(steps - 1)
		var a := lerpf(a0, a1, u)
		var p := center + Vector2(cos(a) * f, sin(a)) * radius
		var s := lerpf(10.0, 30.0, u) * (1.0 - t * 0.55)
		var c := col
		c.a = (0.25 + 0.75 * u) * (1.0 - t * 0.7)
		draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), c)
	# Inti putih di ujung sapuan.
	var tip := center + Vector2(cos(a1) * f, sin(a1)) * radius
	draw_circle(tip, 17.0 * (1.0 - t * 0.5),
		Color(1, 1, 1, 0.9 * (1.0 - t)))


func _draw_wave(fx: Dictionary, t: float) -> void:
	var origin: Vector2 = fx["pos"]
	var f := float(fx["facing"])
	var col: Color = fx["color"]
	var head := float(fx["distance"]) * t
	for i in range(16):
		var back := float(i) * 34.0
		var x := head - back
		if x < 0.0:
			continue
		var h := (86.0 - back * 0.10) * (1.0 - t * 0.35)
		if h <= 4.0:
			continue
		var c := col if i % 2 == 0 else Color("#3a2a20")
		c.a = 0.92 - float(i) * 0.045
		draw_rect(Rect2(origin + Vector2(f * x - 15.0, -h),
			Vector2(30.0, h)), c)
		var tip := origin + Vector2(f * x, -h - 12.0)
		draw_rect(Rect2(tip - Vector2(9, 9), Vector2(18, 18)),
			Color(1.0, 0.72, 0.25, c.a))


func _draw_breath(fx: Dictionary, t: float) -> void:
	var mouth: Vector2 = fx["pos"]
	var f := float(fx["facing"])
	var grow := clampf(t / 0.18, 0.0, 1.0)
	var length := float(fx["distance"]) * grow
	var fade := 1.0 - clampf((t - 0.72) / 0.28, 0.0, 1.0)
	# Kerucut api: kotak pixel membesar menjauhi mulut, hitam di
	# pangkal, merah-oranye di ujung (api hitam Zeno).
	for i in range(26):
		var u := float(i) / 25.0
		var x := length * u
		var spread := 16.0 + 150.0 * u
		for k in range(3):
			var off := sin(float(i * 7 + k * 13) * 2.39
				+ float(fx["age"]) * 22.0) * spread * 0.62
			var size := lerpf(22.0, 58.0, u)
			var c := Color("#0a0a0e") if u < 0.30 else \
				(Color("#b02a33") if u < 0.62 else Color("#ff6a1a"))
			c.a = fade * (0.95 - u * 0.35)
			var p := mouth + Vector2(f * x, off + 26.0 * u)
			draw_rect(Rect2(p - Vector2(size, size) * 0.5,
				Vector2(size, size)), c)
	draw_circle(mouth, 26.0 * grow, Color(1.0, 0.55, 0.15, fade))


func _draw_shield(fx: Dictionary, t: float) -> void:
	var center: Vector2 = fx["pos"]
	var f := float(fx["facing"])
	var col: Color = fx["color"]
	col.a = 0.95 * (1.0 - t)
	# Busur vertikal menghadap penyerang.
	var a0 := -1.15
	var a1 := 1.15
	if f < 0:
		a0 = PI - 1.15
		a1 = PI + 1.15
	draw_arc(center, 118.0, a0, a1, 28, col, 13.0, true)
	draw_arc(center, 96.0, a0, a1, 28,
		Color(1, 1, 1, col.a * 0.65), 6.0, true)
