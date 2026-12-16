extends Node2D
## Efek kombat v0.9: disamakan dengan video promosi per karakter.
## Jejak bilah transparan seperti trail pedang/katana promosi, popup
## damage "-angka" yang membesar lalu naik, pixel burst, ghost
## afterimage, api hitam pixel Zeno, gelombang tanah, retakan,
## debu, charge aura jurus, dan flash layar pukulan berat.
## Satu node memegang daftar efek berumur pendek (dibatasi MAX_FX)
## dan menggambar semuanya dengan kotak pixel tersnap grid 4 px;
## main.gd memanggil spawn_* dari resolusi serangan. Whiff hanya
## memanggil efek jejak, dampak hanya dari _apply_damage.

const MAX_FX := 96
const SNAP := 4.0

var _fx: Array[Dictionary] = []
var _font: Font
var _seed_counter := 0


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


func fx_count() -> int:
    return _fx.size()


func fx_kinds() -> Array:
    var out: Array = []
    for fx in _fx:
        out.append(String(fx["kind"]))
    return out


func _add(fx: Dictionary) -> void:
    _seed_counter += 1
    fx["seed"] = _seed_counter * 7919
    fx["age"] = 0.0
    _fx.append(fx)
    # Batas performa HP: buang efek tertua yang bukan popup/flash.
    while _fx.size() > MAX_FX:
        var dropped := false
        for i in range(_fx.size()):
            if String(_fx[i]["kind"]) not in ["dmg", "flash"]:
                _fx.remove_at(i)
                dropped = true
                break
        if not dropped:
            _fx.remove_at(0)
    queue_redraw()


## Popup damage gaya promosi: "-50", membesar sebentar, naik, memudar.
func damage_number(pos: Vector2, amount: int, col: Color,
        big: bool = false) -> void:
    _add({"kind": "dmg",
        "pos": pos + Vector2(randf_range(-24, 24), 0),
        "dur": 0.85, "text": "-%d" % amount, "color": col,
        "size": 76 if big else 52})


func label_pop(pos: Vector2, text: String, col: Color) -> void:
    _add({"kind": "dmg", "pos": pos, "dur": 0.9, "text": text,
        "color": col, "size": 40})


## Jejak tebasan: bidang transparan antara dua radius menyapu dari
## sudut a0 ke a1 (ruang hadap kanan, dicerminkan untuk kiri),
## seperti trail bilah di promosi (opacity ~0,42) + tepi pixel.
func slash_arc(pos: Vector2, facing: int, col: Color,
        radius: float = 250.0, a0: float = -1.2, a1: float = 0.8,
        dur: float = 0.30, width: float = 46.0) -> void:
    _add({"kind": "arc", "pos": pos, "dur": dur, "facing": facing,
        "color": col, "radius": radius, "a0": a0, "a1": a1,
        "width": width})


## Garis kecepatan tusukan/dash: beberapa streak sejajar meruncing.
func streak(pos: Vector2, dir: Vector2, col: Color,
        length: float = 320.0, dur: float = 0.24,
        lines: int = 5, width: float = 13.0) -> void:
    _add({"kind": "streak", "pos": pos, "dur": dur, "dir": dir,
        "color": col, "length": length, "lines": lines,
        "width": width})


## Afterimage kepalan Udin: lingkaran memudar di belakang tinju.
func fist_trail(pos: Vector2, facing: int, col: Color) -> void:
    _add({"kind": "fists", "pos": pos, "dur": 0.26,
        "facing": facing, "color": col})


## Ledakan kotak pixel: spark/ember/dust/rock/flame.
func burst(pos: Vector2, col: Color, count: int = 18,
        speed: float = 650.0, style: String = "spark",
        dir: Vector2 = Vector2.ZERO, dur: float = 0.45,
        size: float = 15.0) -> void:
    _add({"kind": "burst", "pos": pos, "dur": dur, "color": col,
        "count": mini(count, 34), "speed": speed, "style": style,
        "dir": dir, "size": size})


func dust(pos: Vector2, facing: int, amount: int = 14) -> void:
    burst(pos + Vector2(0, -8), Color("#b8a88f"), amount, 420.0,
        "dust", Vector2(float(facing), -0.25), 0.55, 16.0)


## Cincin pixel mengembang (udara atau elips tanah).
func ring(pos: Vector2, col: Color, radius: float = 160.0,
        ground: bool = false, dur: float = 0.45) -> void:
    _add({"kind": "ring", "pos": pos, "dur": dur, "color": col,
        "radius": radius, "ground": ground})


## Ghost afterimage figur stickman dari titik awal ke titik akhir
## (hindar, dash Nukitsuke/Balasan, flicker Tebasan Kilat).
func ghost_trail(from_pos: Vector2, to_pos: Vector2, facing: int,
        col: Color, count: int = 4, dur: float = 0.40) -> void:
    _add({"kind": "ghost", "pos": from_pos, "to": to_pos,
        "dur": dur, "facing": facing, "color": col,
        "count": clampi(count, 2, 6)})


## Api pixel memeluk badan target (cengkeraman, bakar pasif,
## semburan kena). pos = titik kaki target.
func flames(pos: Vector2, col: Color, dur: float = 0.65,
        scale_k: float = 1.0) -> void:
    _add({"kind": "flames", "pos": pos, "dur": dur, "color": col,
        "scale": scale_k})


## Aura charge aba-aba jurus: pixel naik mengelilingi badan.
## pos = titik kaki penyerang (diam selama aba-aba).
func charge(pos: Vector2, facing: int, col: Color,
        dur: float = 1.0) -> void:
    _add({"kind": "charge", "pos": pos, "dur": dur,
        "facing": facing, "color": col})


## Kilau bintang kecil (sarung katana Nukitsuke, klik Tebasan Kilat).
func glint(pos: Vector2, col: Color) -> void:
    _add({"kind": "glint", "pos": pos, "dur": 0.34, "color": col})


## Garis tebasan terang tunggal (Nukitsuke/Tebasan Kilat).
func slash_line(pos: Vector2, facing: int, col: Color,
        length: float = 520.0, angle: float = -0.08,
        width: float = 54.0, dur: float = 0.38) -> void:
    _add({"kind": "line", "pos": pos, "dur": dur, "facing": facing,
        "color": col, "length": length, "angle": angle,
        "width": width})


## Retakan + kawah tanah (bantingan, hantaman tanah/bara).
func crack(pos: Vector2, facing: int, col: Color,
        radius: float = 240.0) -> void:
    _add({"kind": "crack", "pos": pos, "dur": 0.85,
        "facing": facing, "color": col, "radius": radius})


## Gelombang tanah berjalan: style "fire" (Injakan Api) atau
## "dust" (Hantaman Tanah, debu + batu + retakan).
func ground_wave(pos: Vector2, facing: int, col: Color,
        distance: float, style: String = "dust") -> void:
    _add({"kind": "wave", "pos": pos, "dur": 0.60,
        "facing": facing, "color": col, "distance": distance,
        "style": style})


## Kerucut semburan api hitam-merah dari mulut Zeno.
func fire_breath(pos: Vector2, facing: int, length: float) -> void:
    _add({"kind": "breath", "pos": pos, "dur": 0.8,
        "facing": facing, "color": Color("#ff2a1a"),
        "distance": length})


## Perisai tangkis + percikan di titik kontak.
func block_shield(pos: Vector2, facing: int, col: Color) -> void:
    _add({"kind": "shield", "pos": pos, "dur": 0.34,
        "facing": facing, "color": col})


## Flash layar singkat pukulan berat/K.O. seperti promosi.
func screen_flash(col: Color, alpha: float = 0.16) -> void:
    _add({"kind": "flash", "pos": Vector2.ZERO, "dur": 0.22,
        "color": col, "alpha": alpha})


func _draw() -> void:
    for fx in _fx:
        var t := clampf(float(fx["age"]) / float(fx["dur"]), 0.0, 1.0)
        match String(fx["kind"]):
            "dmg":
                _draw_damage(fx, t)
            "arc":
                _draw_arc_fx(fx, t)
            "streak":
                _draw_streak_fx(fx, t)
            "fists":
                _draw_fists(fx, t)
            "burst":
                _draw_burst(fx, t)
            "ring":
                _draw_ring_fx(fx, t)
            "ghost":
                _draw_ghost(fx, t)
            "flames":
                _draw_flames(fx, t)
            "charge":
                _draw_charge(fx, t)
            "glint":
                _draw_glint(fx, t)
            "line":
                _draw_line_fx(fx, t)
            "crack":
                _draw_crack(fx, t)
            "wave":
                _draw_wave(fx, t)
            "breath":
                _draw_breath(fx, t)
            "shield":
                _draw_shield(fx, t)
            "flash":
                var c: Color = fx["color"]
                c.a = float(fx["alpha"]) * (1.0 - t)
                draw_rect(Rect2(-160, -160, 2240, 1400), c)


func _hash01(seed_v: int, i: int) -> float:
    var x := (seed_v + i * 2654435761) & 0xffffffff
    x = (x ^ (x >> 13)) & 0xffffffff
    x = (x * 1274126177) & 0xffffffff
    return float((x >> 8) & 0xffffff) / 16777215.0


func _px(center: Vector2, size: float, col: Color) -> void:
    var p := center.snapped(Vector2(SNAP, SNAP))
    draw_rect(Rect2(p - Vector2(size, size) * 0.5,
        Vector2(size, size)), col)


func _draw_damage(fx: Dictionary, t: float) -> void:
    var age := float(fx["age"])
    var bump := sin(clampf(age / 0.20, 0.0, 1.0) * PI)
    var size := int(round(float(fx["size"]) * (1.0 + 0.45 * bump)))
    var rise := 84.0 * (1.0 - pow(1.0 - t, 2.0))
    var pos: Vector2 = fx["pos"] + Vector2(0, -rise)
    var col: Color = fx["color"]
    col.a = 1.0 - t * t * t
    var text := String(fx["text"])
    var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT,
        -1, size).x
    var at := pos + Vector2(-w / 2.0, 0)
    var outline := Color(0.03, 0.03, 0.06, col.a * 0.92)
    for off in [Vector2(-4, 0), Vector2(4, 0), Vector2(0, -4),
            Vector2(0, 4), Vector2(3, 3)]:
        draw_string(_font, at + off, text,
            HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline)
    draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1,
        size, col)


func _arc_point(center: Vector2, f: float, radius: float,
        a: float) -> Vector2:
    return center + Vector2(cos(a) * f, sin(a)) * radius


func _draw_arc_fx(fx: Dictionary, t: float) -> void:
    var center: Vector2 = fx["pos"]
    var f := float(fx["facing"])
    var col: Color = fx["color"]
    var radius := float(fx["radius"])
    var width := float(fx["width"])
    var a0 := float(fx["a0"])
    var sweep := clampf(t / 0.62, 0.0, 1.0)
    sweep = 1.0 - pow(1.0 - sweep, 2.0)
    var a1 := lerpf(a0, float(fx["a1"]), sweep)
    var fade := 1.0 - clampf((t - 0.55) / 0.45, 0.0, 1.0)
    # Bidang jejak transparan antara radius luar dan dalam.
    var steps := 20
    var outer := PackedVector2Array()
    var inner := PackedVector2Array()
    for i in range(steps + 1):
        var u := float(i) / float(steps)
        var a := lerpf(a0, a1, u)
        outer.append(_arc_point(center, f, radius, a))
        inner.append(_arc_point(center, f, radius - width * 1.7, a))
    inner.reverse()
    var fill := col
    fill = fill.lerp(Color.WHITE, 0.18)
    fill.a = 0.42 * fade
    draw_colored_polygon(outer + inner, fill)
    # Tepi pixel menyala di sepanjang sapuan, paling terang di ujung.
    for i in range(steps + 1):
        var u := float(i) / float(steps)
        var a := lerpf(a0, a1, u)
        var p := _arc_point(center, f, radius - width * 0.35, a)
        var c := col.lerp(Color.WHITE, u * 0.55)
        c.a = (0.25 + 0.75 * u) * fade
        _px(p, lerpf(9.0, width * 0.62, u), c)
    var tip := _arc_point(center, f, radius, a1)
    draw_circle(tip, width * 0.27 * fade + 2.0,
        Color(1, 1, 1, 0.92 * fade))


func _draw_streak_fx(fx: Dictionary, t: float) -> void:
    var pos: Vector2 = fx["pos"]
    var dir: Vector2 = fx["dir"]
    if dir.length() < 0.01:
        dir = Vector2.RIGHT
    dir = dir.normalized()
    var perp := Vector2(-dir.y, dir.x)
    var col: Color = fx["color"]
    var length := float(fx["length"]) * (0.55 + 0.45 * t)
    var lines := int(fx["lines"])
    var seed_v := int(fx["seed"])
    for i in range(lines):
        var u := 0.0 if lines == 1 else \
            float(i) / float(lines - 1) - 0.5
        var off := perp * u * 118.0
        var len_i := length * (1.0 - absf(u) * 0.55) \
            * (0.8 + 0.35 * _hash01(seed_v, i))
        var start := pos + off - dir * len_i * (0.25 + 0.55 * t)
        var end := start + dir * len_i
        var w := float(fx["width"]) * (1.0 - absf(u) * 0.6) \
            * (1.0 - t * 0.55)
        var c := col.lerp(Color.WHITE, 0.35)
        c.a = (0.95 - absf(u) * 0.7) * (1.0 - t)
        draw_colored_polygon(PackedVector2Array([
            start - perp * w * 0.5, end,
            start + perp * w * 0.5]), c)


func _draw_fists(fx: Dictionary, t: float) -> void:
    var pos: Vector2 = fx["pos"]
    var f := float(fx["facing"])
    var col: Color = fx["color"]
    for i in range(4):
        var back := float(i) * 52.0
        var p := pos + Vector2(-f * back,
            sin(float(i) * 2.1) * 26.0)
        var c := col
        c.a = (0.55 - float(i) * 0.12) * (1.0 - t)
        draw_circle(p, 25.0 - float(i) * 3.0, c)
        draw_arc(p, 25.0 - float(i) * 3.0, 0.0, TAU, 20,
            Color(1, 1, 1, c.a * 0.8), 5.0, true)


func _burst_color(style: String, col: Color, h: float) -> Color:
    match style:
        "ember":
            if h < 0.34:
                return Color("#0a0a0e")
            if h < 0.62:
                return Color("#b02a33")
            if h < 0.86:
                return Color("#ff6a1a")
            return Color("#ffd166")
        "dust":
            return Color("#8f8574") if h < 0.5 else Color("#c9bda6")
        "rock":
            return Color("#5a6c8f") if h < 0.5 else Color("#d9ecff")
        "flame":
            if h < 0.3:
                return Color("#0a0a0e")
            return Color("#ff7a1a") if h < 0.7 else Color("#ffd166")
        _:
            return Color.WHITE if h < 0.3 else col


func _draw_burst(fx: Dictionary, t: float) -> void:
    var pos: Vector2 = fx["pos"]
    var col: Color = fx["color"]
    var style := String(fx["style"])
    var dir: Vector2 = fx["dir"]
    var age := float(fx["age"])
    var seed_v := int(fx["seed"])
    var count := int(fx["count"])
    for i in range(count):
        var h1 := _hash01(seed_v, i * 3)
        var h2 := _hash01(seed_v, i * 3 + 1)
        var h3 := _hash01(seed_v, i * 3 + 2)
        var ang := h1 * TAU
        if dir.length() > 0.01:
            ang = dir.angle() + (h1 - 0.5) * 1.9
        if style == "dust":
            ang = dir.angle() + (h1 - 0.5) * 1.1
        var speed := float(fx["speed"]) * (0.35 + 0.85 * h2)
        var vel := Vector2(cos(ang), sin(ang)) * speed
        var grav := 260.0 if style in ["ember", "flame"] else 880.0
        if style == "dust":
            grav = 240.0
        var p := pos + vel * age + Vector2(0, grav) * age * age * 0.5
        var c := _burst_color(style, col, h3)
        c.a = (1.0 - t) * (0.65 + 0.35 * h2)
        _px(p, float(fx["size"]) * (0.55 + h3) * (1.0 - t * 0.45), c)
    var core_a := clampf(1.0 - t * 3.0, 0.0, 1.0)
    if core_a > 0.05 and style != "dust":
        draw_circle(pos, 30.0 * (1.0 - t * 0.6),
            Color(1, 1, 1, core_a * 0.85))


func _draw_ring_fx(fx: Dictionary, t: float) -> void:
    var pos: Vector2 = fx["pos"]
    var col: Color = fx["color"]
    var grow := 1.0 - pow(1.0 - t, 3.0)
    var radius := lerpf(24.0, float(fx["radius"]), grow)
    var ry := radius * 0.20 if bool(fx["ground"]) else radius
    var count := 30
    for i in range(count):
        var a := TAU * float(i) / float(count)
        var p := pos + Vector2(cos(a) * radius, sin(a) * ry)
        var c := col.lerp(Color.WHITE, 0.3)
        c.a = pow(1.0 - t, 1.3)
        _px(p, lerpf(17.0, 8.0, t), c)


func _draw_ghost(fx: Dictionary, t: float) -> void:
    var from_pos: Vector2 = fx["pos"]
    var to_pos: Vector2 = fx["to"]
    var f := float(fx["facing"])
    var col: Color = fx["color"]
    var count := int(fx["count"])
    for i in range(count):
        var u := float(i) / float(maxi(count - 1, 1))
        var feet := from_pos.lerp(to_pos, u)
        var c := col
        c.a = (0.16 + 0.34 * u) * (1.0 - t)
        var head := feet + Vector2(f * 8.0, -362.0)
        var neck := feet + Vector2(0, -326.0)
        var hip := feet + Vector2(-f * 6.0, -184.0)
        draw_arc(head, 31.0, 0.0, TAU, 24, c, 11.0, true)
        draw_line(neck, hip, c, 13.0, true)
        draw_line(neck, neck + Vector2(f * 104.0, 42.0), c, 12.0, true)
        draw_line(neck, neck + Vector2(f * 62.0, 84.0), c, 12.0, true)
        draw_line(hip, feet + Vector2(f * 74.0, 0), c, 13.0, true)
        draw_line(hip, feet + Vector2(-f * 66.0, 0), c, 13.0, true)


func _draw_flames(fx: Dictionary, t: float) -> void:
    var feet: Vector2 = fx["pos"]
    var age := float(fx["age"])
    var seed_v := int(fx["seed"])
    var scale_k := float(fx["scale"])
    var fade := sin(clampf(t, 0.0, 1.0) * PI)
    for i in range(30):
        var h1 := _hash01(seed_v, i * 2)
        var h2 := _hash01(seed_v, i * 2 + 1)
        var cycle := fmod(age * (1.5 + h2) + h1, 1.0)
        var x := (h1 - 0.5) * 140.0 * scale_k \
            + sin(age * 9.0 + float(i)) * 9.0
        var y := -cycle * 372.0 * scale_k
        var size := (26.0 - cycle * 10.0) * scale_k
        var edge := Color("#b02a33") if cycle < 0.72 \
            else Color("#ff6a1a")
        edge.a = 0.9 * fade
        _px(feet + Vector2(x, y), size + 9.0, edge)
        var core := Color("#0a0a0e") if h2 < 0.62 \
            else Color("#ff7a1a")
        core.a = 0.96 * fade
        _px(feet + Vector2(x, y), size, core)


func _draw_charge(fx: Dictionary, t: float) -> void:
    var feet: Vector2 = fx["pos"]
    var col: Color = fx["color"]
    var age := float(fx["age"])
    var seed_v := int(fx["seed"])
    var strength := 0.35 + 0.65 * t
    for i in range(30):
        var h1 := _hash01(seed_v, i * 2)
        var h2 := _hash01(seed_v, i * 2 + 1)
        var cycle := fmod(age * (1.1 + h2 * 0.9) + h1, 1.0)
        var ang := h1 * TAU + age * 2.4
        var rad := lerpf(118.0, 46.0, cycle)
        var p := feet + Vector2(cos(ang) * rad,
            -cycle * 392.0 + sin(ang) * 18.0)
        var c := col.lerp(Color.WHITE, h2 * 0.35)
        if col == Color("#ff3b30") and h2 < 0.45:
            c = Color("#0a0a0e")
        c.a = strength * (1.0 - cycle * 0.55)
        _px(p, lerpf(22.0, 10.0, cycle), c)
    var ring_r := lerpf(150.0, 92.0, t)
    for i in range(24):
        var a := TAU * float(i) / 24.0
        var c := col
        c.a = 0.75 * strength
        _px(feet + Vector2(cos(a) * ring_r, sin(a) * ring_r * 0.18),
            13.0, c)


func _draw_glint(fx: Dictionary, t: float) -> void:
    var pos: Vector2 = fx["pos"]
    var col: Color = fx["color"]
    var grow := sin(clampf(t, 0.0, 1.0) * PI)
    var len_i := 74.0 * grow + 6.0
    for i in range(4):
        var a := float(i) * PI * 0.5 + 0.4
        var dir := Vector2(cos(a), sin(a))
        var perp := Vector2(-dir.y, dir.x)
        var c := col.lerp(Color.WHITE, 0.65)
        c.a = 0.95 * (1.0 - t)
        draw_colored_polygon(PackedVector2Array([
            pos - perp * 7.0, pos + dir * len_i,
            pos + perp * 7.0]), c)
    draw_circle(pos, 13.0 * grow + 2.0,
        Color(1, 1, 1, 0.95 * (1.0 - t)))


func _draw_line_fx(fx: Dictionary, t: float) -> void:
    var pos: Vector2 = fx["pos"]
    var f := float(fx["facing"])
    var col: Color = fx["color"]
    var dir := Vector2(cos(float(fx["angle"])) * f,
        sin(float(fx["angle"])))
    var perp := Vector2(-dir.y, dir.x)
    var grow := clampf(t / 0.30, 0.0, 1.0)
    var length := float(fx["length"]) * (0.35 + 0.65 * grow)
    var width := float(fx["width"]) * (1.0 - t * 0.55)
    var fade := 1.0 - clampf((t - 0.45) / 0.55, 0.0, 1.0)
    var start := pos - dir * length * 0.28
    var end := pos + dir * length * 0.72
    var outer := col
    outer.a = 0.5 * fade
    draw_colored_polygon(PackedVector2Array([
        start - perp * width * 0.5, end,
        start + perp * width * 0.5]), outer)
    var core := col.lerp(Color.WHITE, 0.72)
    core.a = 0.96 * fade
    draw_colored_polygon(PackedVector2Array([
        start - perp * width * 0.16, end,
        start + perp * width * 0.16]), core)
    for i in range(16):
        var u := float(i) / 15.0
        var p := start.lerp(end, u) + perp \
            * sin(u * 19.0 + float(fx["seed"])) * width * 0.42
        var c := col.lerp(Color("#ffd166"), u)
        c.a = fade
        _px(p, lerpf(10.0, 22.0, u), c)


func _draw_crack(fx: Dictionary, t: float) -> void:
    var pos: Vector2 = fx["pos"]
    var f := float(fx["facing"])
    var col: Color = fx["color"]
    var radius := float(fx["radius"]) * clampf(t / 0.3, 0.0, 1.0)
    var fade := 1.0 - clampf((t - 0.55) / 0.45, 0.0, 1.0)
    var crater := PackedVector2Array()
    for i in range(25):
        var a := TAU * float(i) / 24.0
        crater.append(pos + Vector2(cos(a) * radius * 0.55,
            sin(a) * radius * 0.10 + 6.0))
    draw_colored_polygon(crater, Color(0.02, 0.02, 0.04,
        0.62 * fade))
    var seed_v := int(fx["seed"])
    for i in range(7):
        var side := 1.0 if i % 2 == 0 else -1.0
        var len_i := radius * (0.45 + 0.55 * _hash01(seed_v, i))
        var pts := PackedVector2Array()
        for k in range(5):
            var u := float(k) / 4.0
            pts.append(pos + Vector2(
                side * f * len_i * u,
                4.0 + sin(u * 9.0 + float(i * 3)) * 9.0 * u
                + u * 16.0))
        var c := col.lerp(Color("#5a6c8f"), 0.55)
        c.a = 0.9 * fade
        draw_polyline(pts, c, 6.0, true)
    for i in range(14):
        var h1 := _hash01(seed_v, 40 + i)
        var p := pos + Vector2((h1 - 0.5) * radius * 1.5,
            -sin(clampf(t, 0.0, 1.0) * PI) * (34.0 + h1 * 86.0))
        var c := Color("#8fa8c8") if i % 3 else Color("#d9ecff")
        c.a = fade
        _px(p, 11.0 + h1 * 12.0, c)


func _draw_wave(fx: Dictionary, t: float) -> void:
    var origin: Vector2 = fx["pos"]
    var f := float(fx["facing"])
    var col: Color = fx["color"]
    var style := String(fx["style"])
    var head := float(fx["distance"]) * clampf(t / 0.82, 0.0, 1.0)
    var fade := 1.0 - clampf((t - 0.72) / 0.28, 0.0, 1.0)
    for i in range(18):
        var back := float(i) * 36.0
        var x := head - back
        if x < 0.0:
            continue
        var h := (104.0 - back * 0.11) * (1.0 - t * 0.30)
        if h <= 5.0:
            continue
        var wob := sin(float(i * 5) + float(fx["age"]) * 18.0) * 12.0
        var base := origin + Vector2(f * x, 0)
        if style == "fire":
            var edge := Color("#b02a33")
            edge.a = fade * (0.95 - float(i) * 0.04)
            draw_rect(Rect2(base + Vector2(-19, -h + wob),
                Vector2(38, h - wob)), edge)
            var core := Color("#0a0a0e") if i % 3 else Color("#ff6a1a")
            core.a = edge.a
            draw_rect(Rect2(base + Vector2(-13, -h * 0.82 + wob),
                Vector2(26, h * 0.82 - wob)), core)
            _px(base + Vector2(0, -h - 14.0 + wob), 17.0,
                Color("#ffd166", fade))
        else:
            var c := Color("#8fa8c8") if i % 3 else Color("#c9bda6")
            c.a = fade * (0.92 - float(i) * 0.04)
            draw_rect(Rect2(base + Vector2(-17, -h + wob),
                Vector2(34, h - wob)), c)
            _px(base + Vector2(f * 8.0, -h - 16.0 + wob),
                15.0 + float(i % 4) * 3.0,
                Color("#d9ecff", fade * 0.9))
            if i % 4 == 0:
                var crack_c := Color("#5a6c8f", fade * 0.8)
                draw_polyline(PackedVector2Array([
                    base + Vector2(0, 5),
                    base + Vector2(f * 34.0, 12),
                    base + Vector2(f * 66.0, 18)]), crack_c, 5.0, true)


func _draw_breath(fx: Dictionary, t: float) -> void:
    var mouth: Vector2 = fx["pos"]
    var f := float(fx["facing"])
    var grow := clampf(t / 0.16, 0.0, 1.0)
    var length := float(fx["distance"]) * grow
    var fade := 1.0 - clampf((t - 0.74) / 0.26, 0.0, 1.0)
    var age := float(fx["age"])
    # Kerucut api hitam: tepi merah/oranye, inti hitam di pangkal
    # lalu putih-kuning di tengah, kotak pixel membesar ke ujung.
    for i in range(38):
        var u := float(i) / 37.0
        var x := length * u
        var spread := 12.0 + 152.0 * u
        for k in range(3):
            var off := sin(float(i * 7 + k * 13) * 2.39
                + age * 24.0) * spread * 0.66
            var size := lerpf(21.0, 54.0, u)
            var edge := Color("#b02a33") if u < 0.55 \
                else Color("#ff6a1a")
            edge.a = fade * (0.95 - u * 0.30)
            var p := mouth + Vector2(f * x, off + 34.0 * u)
            _px(p, size + 13.0, edge)
            var core := Color("#0a0a0e") if u < 0.42 else \
                (Color("#ff7a1a") if k != 1 else Color("#ffd166"))
            core.a = edge.a
            _px(p, size, core)
    draw_circle(mouth, 34.0 * grow,
        Color(1.0, 0.62, 0.18, fade))
    draw_circle(mouth, 17.0 * grow, Color(1, 1, 1, fade))


func _draw_shield(fx: Dictionary, t: float) -> void:
    var center: Vector2 = fx["pos"]
    var f := float(fx["facing"])
    var col: Color = fx["color"]
    col.a = 0.95 * (1.0 - t)
    var a0 := -1.18
    var a1 := 1.18
    if f < 0:
        a0 = PI - 1.18
        a1 = PI + 1.18
    draw_arc(center, 124.0, a0, a1, 30, col, 14.0, true)
    draw_arc(center, 100.0, a0, a1, 30,
        Color(1, 1, 1, col.a * 0.7), 6.0, true)
    # Percikan memantul dari perisai ke arah penyerang.
    var seed_v := int(fx["seed"])
    for i in range(10):
        var a := lerpf(-0.95, 0.95, _hash01(seed_v, i))
        var dir := Vector2(cos(a) * f, sin(a))
        var p := center + dir * (124.0 + t * 130.0)
        var c := Color.WHITE if i % 3 == 0 else col
        c.a = 1.0 - t
        _px(p, 13.0 - t * 5.0, c)
