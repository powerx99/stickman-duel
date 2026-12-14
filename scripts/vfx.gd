extends Node2D
## Reusable one-shot combat effects, recreated natively in Godot in the
## spirit of StykAnimate's effect moments (hit flash, impact, shockwave)
## so they can react to gameplay. Spawn with the static functions:
##
##   const VFX := preload("res://scripts/vfx.gd")
##   VFX.hit_flash(parent, pos, color, intensity, figure)
##   VFX.impact(parent, pos, direction, color, intensity)
##   VFX.shockwave(parent, pos, color, intensity, ground)
##
## Every effect frees itself when done. Style: chunky pixel-ish squares
## and spikes, flat bright colours, snapped to a 4 px grid to match the
## pixel fight UI feel. Colours are parameters; default is Kaji yellow.

enum Kind { HIT_FLASH, IMPACT, SHOCKWAVE }

const DEFAULT_COLOR := Color(1.0, 0.85, 0.25)  # warm yellow
const CORE_COLOR := Color(1.0, 1.0, 1.0)
const SNAP := 4.0  # pixel grid the shapes snap to

var kind: int = Kind.HIT_FLASH
var color: Color = DEFAULT_COLOR
var intensity := 1.0
var direction := Vector2.RIGHT
var ground := true
var duration := 0.3
var age := 0.0

var _sparks: Array = []  # {vel: Vector2, size: float, life: float}
var _dust: Array = []    # {offset: float, rise: float, size: float, delay: float}
var _spin := 0.0


## Brief star burst at the hit point. If `figure` is given (a node with a
## flash(color, duration) method, e.g. scripts/figure.gd), the struck
## figure also flashes for a few frames.
static func hit_flash(parent: Node, pos: Vector2,
		fx_color: Color = DEFAULT_COLOR, fx_intensity := 1.0,
		figure: Node = null) -> Node2D:
	var fx = new()
	fx.kind = Kind.HIT_FLASH
	fx.position = pos
	fx.color = fx_color
	fx.intensity = fx_intensity
	fx.duration = 0.20
	fx._spin = randf() * TAU
	parent.add_child(fx)
	if figure != null and figure.has_method("flash"):
		figure.flash(fx_color, 0.14)
	return fx


## Directional burst of sparks plus a small ring at the hit point,
## oriented along `dir` (the way the blow travels), scaled by intensity.
static func impact(parent: Node, pos: Vector2, dir: Vector2,
		fx_color: Color = DEFAULT_COLOR, fx_intensity := 1.0) -> Node2D:
	var fx = new()
	fx.kind = Kind.IMPACT
	fx.position = pos
	fx.color = fx_color
	fx.intensity = fx_intensity
	fx.direction = dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT
	fx.duration = 0.38
	fx._make_sparks()
	parent.add_child(fx)
	return fx


## Expanding ring from an origin point that fades out. With ground=true
## the ring is a flat ellipse hugging the floor and kicks up dust squares;
## with ground=false it is a round air ring. Camera shake for heavy hits
## is the caller's choice (see main.gd demo), not built in here.
static func shockwave(parent: Node, pos: Vector2,
		fx_color: Color = DEFAULT_COLOR, fx_intensity := 1.0,
		on_ground := true) -> Node2D:
	var fx = new()
	fx.kind = Kind.SHOCKWAVE
	fx.position = pos
	fx.color = fx_color
	fx.intensity = fx_intensity
	fx.ground = on_ground
	fx.duration = 0.55 + 0.25 * clampf(fx_intensity - 1.0, 0.0, 1.5)
	fx._make_dust()
	parent.add_child(fx)
	return fx


func _ready() -> void:
	add_to_group("vfx")
	z_index = 50


func _process(delta: float) -> void:
	age += delta
	if age >= duration:
		queue_free()
		return
	queue_redraw()


func _make_sparks() -> void:
	var count := int(round(13.0 * clampf(intensity, 0.6, 2.0)))
	for i in range(count):
		var spread := randf_range(-0.85, 0.85)  # cone around direction
		var speed := randf_range(480.0, 1150.0) * intensity
		_sparks.append({
			"vel": direction.rotated(spread) * speed,
			"size": randf_range(9.0, 16.0),
			"life": randf_range(0.55, 1.0),  # fraction of duration
		})


func _make_dust() -> void:
	if not ground:
		return
	for i in range(16):
		_dust.append({
			"offset": randf_range(-1.0, 1.0),  # fraction of ring radius
			"rise": randf_range(60.0, 190.0) * intensity,
			"size": randf_range(10.0, 22.0),
			"delay": randf_range(0.0, 0.35),
		})


func _draw() -> void:
	var t := clampf(age / duration, 0.0, 1.0)
	match kind:
		Kind.HIT_FLASH:
			_draw_hit_flash(t)
		Kind.IMPACT:
			_draw_impact(t)
		Kind.SHOCKWAVE:
			_draw_shockwave(t)


# --- Hit flash: 8-point star burst, coloured spikes + white core ---

func _draw_hit_flash(t: float) -> void:
	var grow := 1.0 - pow(1.0 - t, 3.0)  # ease-out cubic
	var alpha := clampf(1.25 - t * 1.5, 0.0, 1.0)
	var spike_len := lerpf(46.0, 168.0, grow) * intensity
	_draw_star(spike_len, 30.0 * intensity, _spin, _with_alpha(color, alpha))
	_draw_star(spike_len * 0.58, 20.0 * intensity, _spin + PI / 8.0,
		_with_alpha(CORE_COLOR, alpha))
	var core_r := 44.0 * intensity * (1.0 - t * 0.45)
	_draw_diamond(Vector2.ZERO, core_r, _with_alpha(CORE_COLOR, alpha))
	_draw_diamond(Vector2.ZERO, core_r * 0.55, _with_alpha(color, alpha))


func _draw_star(length: float, width: float, rot: float, col: Color) -> void:
	for i in range(8):
		var a := rot + TAU * float(i) / 8.0
		var len_i := length if i % 2 == 0 else length * 0.62
		var dir := Vector2(cos(a), sin(a))
		var perp := Vector2(-dir.y, dir.x)
		var tip := (dir * len_i).snapped(Vector2(SNAP, SNAP))
		var base_l := perp * width * 0.5
		var base_r := -perp * width * 0.5
		draw_colored_polygon(PackedVector2Array([base_l, tip, base_r]), col)


# --- Impact: spark cone + expanding ring of squares ---

func _draw_impact(t: float) -> void:
	# Ring of chunky squares expanding from the hit point.
	var grow := 1.0 - pow(1.0 - t, 2.0)
	var ring_r := lerpf(18.0, 118.0, grow) * intensity
	var ring_alpha := clampf(1.0 - t * 1.15, 0.0, 1.0)
	var ring_col := _with_alpha(color, ring_alpha)
	var squares := 18
	for i in range(squares):
		var a := TAU * float(i) / float(squares)
		var p := (Vector2(cos(a), sin(a)) * ring_r).snapped(Vector2(SNAP, SNAP))
		var s := lerpf(15.0, 7.0, t) * clampf(intensity, 0.7, 1.6)
		_draw_square(p, s, a, ring_col)

	# Sparks flying along the hit direction, pulled down by gravity.
	for spark in _sparks:
		var life: float = spark.life
		if t > life:
			continue
		var st := age  # seconds since spawn
		var vel: Vector2 = spark.vel
		var p: Vector2 = vel * st + Vector2(0, 950.0) * st * st * 0.5
		var fade := 1.0 - t / life
		var col := _with_alpha(CORE_COLOR.lerp(color, 0.55), fade)
		var len_i := lerpf(52.0, 16.0, t / life) * clampf(intensity, 0.7, 1.6)
		_draw_streak(p.snapped(Vector2(SNAP, SNAP)),
			(vel + Vector2(0, 950.0) * st).normalized(),
			len_i, spark.size * fade + 3.0, col)

	# Small white core flash at the contact point (only while bright,
	# so it never lingers as a grey diamond).
	var core_alpha := clampf(1.0 - t * 3.2, 0.0, 1.0)
	if core_alpha > 0.4:
		_draw_diamond(Vector2.ZERO, 34.0 * intensity * (1.0 - t * 0.9),
			_with_alpha(CORE_COLOR, core_alpha))


# --- Shockwave: expanding ground ellipse (or air ring) + dust ---

func _draw_shockwave(t: float) -> void:
	var grow := 1.0 - pow(1.0 - t, 3.0)
	var radius := lerpf(50.0, 470.0, grow) * intensity
	var alpha := pow(1.0 - t, 1.4)
	_draw_ring(radius, alpha, color, 1.0)
	# Inner white ring trailing slightly behind.
	var t2 := clampf((age - 0.09) / duration, 0.0, 1.0)
	if t2 > 0.0:
		var grow2 := 1.0 - pow(1.0 - t2, 3.0)
		_draw_ring(lerpf(40.0, 380.0, grow2) * intensity,
			pow(1.0 - t2, 1.4) * 0.85, CORE_COLOR, 0.7)

	# Dust squares kicked up along the ground.
	for d in _dust:
		var dt := clampf((t - d.delay) / (1.0 - d.delay), 0.0, 1.0)
		if dt <= 0.0:
			continue
		var x: float = d.offset * radius * 0.92
		var y: float = -sin(dt * PI) * d.rise
		var col := _with_alpha(Color(0.62, 0.60, 0.58), (1.0 - dt) * 0.55)
		_draw_square(Vector2(x, y).snapped(Vector2(SNAP, SNAP)),
			d.size * (1.0 - dt * 0.4), d.offset * 1.2, col)


func _draw_ring(radius: float, alpha: float, col: Color, size_k: float) -> void:
	var ry := radius * 0.20 if ground else radius
	var count := 40
	var size := (lerpf(20.0, 8.0, clampf(age / duration, 0.0, 1.0))
		* size_k * clampf(intensity, 0.8, 1.5))
	for i in range(count):
		var a := TAU * float(i) / float(count)
		var p := Vector2(cos(a) * radius, sin(a) * ry)
		_draw_square(p.snapped(Vector2(SNAP, SNAP)), size, a,
			_with_alpha(col, alpha))


# --- Chunky shape helpers ---

func _draw_square(center: Vector2, size: float, rot: float, col: Color) -> void:
	var h := size * 0.5
	var pts := PackedVector2Array()
	for c in [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]:
		pts.append(center + c.rotated(rot))
	draw_colored_polygon(pts, col)


func _draw_diamond(center: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -r), center + Vector2(r, 0),
		center + Vector2(0, r), center + Vector2(-r, 0)]), col)


## Elongated chunky streak (spark) centred at `center`, pointing along dir.
func _draw_streak(center: Vector2, dir: Vector2, length: float,
		width: float, col: Color) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var hl := length * 0.5
	var hw := width * 0.5
	draw_colored_polygon(PackedVector2Array([
		center - dir * hl - perp * hw,
		center + dir * hl - perp * hw * 0.35,
		center + dir * hl + perp * hw * 0.35,
		center - dir * hl + perp * hw]), col)


func _with_alpha(col: Color, a: float) -> Color:
	return Color(col.r, col.g, col.b, clampf(a, 0.0, 1.0))
