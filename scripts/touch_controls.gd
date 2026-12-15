extends Control
## Android touch controller: on-screen buttons for the fighting game.
##
## True multi-touch: every finger (InputEventScreenTouch index) is tracked
## separately, so holding ◀ with one thumb while tapping LOMPAT with the
## other works. Sliding a thumb from ◀ to ▶ switches direction without
## lifting. The mouse acts as one extra "finger" so the layout is testable
## on desktop. Buttons are drawn in code (chunky pixel style, semi
## transparent, brighten + shrink slightly while pressed).
##
## Layout (1920x1080 design space, thumb zones):
##   bottom-left : ◀ ▶ movement, big holdable circles
##   right       : tombol kombat PER KARAKTER (v0.6) — grid 2x3
##                 serangan karakter terpilih (nama + damage),
##                 TANGKIS (tahan) + HINDAR di bawahnya, JONGKOK
##                 lingkaran, LOMPAT besar kanan bawah. Tiap tombol
##                 serangan menampilkan cooldown: menggelap, isian
##                 refill naik, angka hitung mundur detik.
##   top-left    : MENU below CEK UPDATE, MUSIK toggle below MENU
##                 (phones have no M key; HUD plates own the top row)
## Sizes/positions/labels are Muse's choices for kanzo to judge.

signal combat_requested(move_id: String)
signal dodge_requested
signal music_requested
signal menu_requested

const MOUSE_INDEX := -999
const HIT_PAD := 1.18  # forgiving hit area, slightly larger than the drawing

var player: CharacterBody2D
# Keadaan tombol kombat dari main.gd: move_id -> {left, total,
# disabled, note}. left>0 = cooldown berjalan (refill + angka).
var combat_state: Dictionary = {}
var combat_char := "kaji"

# Each button: id, kind ("hold" sets a player flag, "action" fires a
# signal on press), shape ("circle" center+radius, "rect"), label.
var _buttons: Array[Dictionary] = []
var _touches: Dictionary = {}  # touch index (or MOUSE_INDEX) -> button id
var _font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()
	_rebuild_buttons()


## Susun tombol untuk karakter terpilih (serangan berbeda per
## karakter). Dipanggil main.gd saat masuk arena.
func set_character(char_id: String, moves: Array) -> void:
	combat_char = char_id
	_rebuild_buttons(moves)
	queue_redraw()


func _rebuild_buttons(moves: Array = []) -> void:
	_buttons = [
		{"id": "left", "kind": "hold", "shape": "circle",
			"center": Vector2(185, 875), "radius": 118.0, "label": ""},
		{"id": "right", "kind": "hold", "shape": "circle",
			"center": Vector2(455, 875), "radius": 118.0, "label": ""},
		{"id": "crouch", "kind": "hold", "shape": "circle",
			"center": Vector2(1610, 600), "radius": 90.0,
			"label": "JONGKOK"},
		{"id": "jump", "kind": "hold", "shape": "circle",
			"center": Vector2(1745, 850), "radius": 125.0,
			"label": "LOMPAT"},
		{"id": "music", "kind": "action", "shape": "rect",
			"rect": Rect2(48, 388, 170, 64), "label": "MUSIK"},
		{"id": "menu", "kind": "action", "shape": "rect",
			"rect": Rect2(48, 308, 170, 64), "label": "MENU"},
	]
	# Grid serangan 2 kolom x 3 baris di kanan-tengah.
	for i in range(moves.size()):
		var m: Dictionary = moves[i]
		var col := i % 2
		var row := i / 2
		_buttons.append({
			"id": "move:" + String(m["id"]), "kind": "action",
			"shape": "rect",
			"rect": Rect2(1075 + col * 220, 430 + row * 105, 205, 90),
			"label": String(m["label"]),
			"sub": String(m["dmg_label"]),
			"jurus": bool(m.get("jurus", false))
				or bool(m.get("ultimate", false)),
			"color": m.get("color", Color.WHITE),
		})
	_buttons.append({"id": "block", "kind": "hold", "shape": "rect",
		"rect": Rect2(1075, 745, 205, 95), "label": "TANGKIS",
		"sub": "tahan"})
	_buttons.append({"id": "dodge", "kind": "action", "shape": "rect",
		"rect": Rect2(1295, 745, 205, 95), "label": "HINDAR",
		"sub": "Spasi"})


func button_ids() -> Array:
	var out := []
	for b in _buttons:
		out.append(b.id)
	return out


func move_button_rect(move_id: String) -> Rect2:
	var b := _button("move:" + move_id)
	return b.get("rect", Rect2())


func is_pressed(id: String) -> bool:
	return id in _touches.values()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_assign(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		_assign(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_assign(MOUSE_INDEX, event.position)
		else:
			_release(MOUSE_INDEX)
	elif event is InputEventMouseMotion and _touches.has(MOUSE_INDEX):
		_assign(MOUSE_INDEX, event.position)


func _assign(index: int, pos: Vector2) -> void:
	var id := _hit(pos)
	var prev: String = _touches.get(index, "")
	if id == prev:
		return
	if id == "":
		_touches.erase(index)
	else:
		_touches[index] = id
		# Action buttons fire once, on the press edge (not while sliding
		# around inside them, and not again when sliding back in is fine:
		# re-entering counts as a new press, like lifting and tapping).
		var b := _button(id)
		if b.kind == "action":
			if id == "music":
				music_requested.emit()
			elif id == "menu":
				menu_requested.emit()
			elif id == "dodge":
				dodge_requested.emit()
			elif id.begins_with("move:"):
				combat_requested.emit(id.trim_prefix("move:"))
	_sync_player()
	queue_redraw()


func _release(index: int) -> void:
	if _touches.erase(index):
		_sync_player()
		queue_redraw()


func _sync_player() -> void:
	if player == null:
		return
	player.touch_left = is_pressed("left")
	player.touch_right = is_pressed("right")
	player.touch_jump = is_pressed("jump")
	player.touch_crouch = is_pressed("crouch")


func _button(id: String) -> Dictionary:
	for b in _buttons:
		if b.id == id:
			return b
	return {}


func _hit(pos: Vector2) -> String:
	# Nearest centre wins if padded hit areas overlap.
	var best := ""
	var best_d := INF
	for b in _buttons:
		if b.shape == "circle":
			var d: float = pos.distance_to(b.center)
			if d <= b.radius * HIT_PAD and d < best_d:
				best = b.id
				best_d = d
		elif (b.rect as Rect2).grow(10.0).has_point(pos):
			var d2: float = pos.distance_to((b.rect as Rect2).get_center())
			if d2 < best_d:
				best = b.id
				best_d = d2
	return best


# --- Drawing: chunky semi-transparent pixel style. ---

func _draw() -> void:
	for b in _buttons:
		if b.shape == "circle":
			_draw_circle_button(b)
		else:
			_draw_rect_button(b)


func _draw_circle_button(b: Dictionary) -> void:
	var pressed := is_pressed(b.id)
	var center: Vector2 = b.center
	var r: float = b.radius * (0.94 if pressed else 1.0)
	var fill := Color(1, 1, 1, 0.30) if pressed else Color(0.05, 0.06, 0.10, 0.42)
	var ring := Color(1, 1, 1, 0.95) if pressed else Color(1, 1, 1, 0.55)
	draw_circle(center, r, fill)
	# Chunky ring: two arcs, snapped look.
	draw_arc(center, r - 4.0, 0, TAU, 48, ring, 8.0)
	draw_arc(center, r - 16.0, 0, TAU, 48, Color(1, 1, 1, 0.18), 4.0)
	var ink := Color(1, 1, 1, 0.98) if pressed else Color(1, 1, 1, 0.80)
	if b.id == "left" or b.id == "right":
		var dir := -1.0 if b.id == "left" else 1.0
		var tip := center + Vector2(dir * r * 0.42, 0)
		var back := center + Vector2(-dir * r * 0.30, 0)
		draw_colored_polygon(PackedVector2Array([
			tip, back + Vector2(0, -r * 0.40), back + Vector2(0, r * 0.40)]), ink)
	else:
		_draw_label(b.label, center, 34 if b.id == "jump" else 28, ink)


func _draw_rect_button(b: Dictionary) -> void:
	var pressed := is_pressed(b.id)
	var rect: Rect2 = b.rect
	if pressed:
		rect = rect.grow(-3.0)
	var is_move: bool = String(b.id).begins_with("move:")
	var state: Dictionary = {}
	if is_move:
		state = combat_state.get(String(b.id).trim_prefix("move:"), {})
	elif b.id == "dodge":
		state = combat_state.get("dodge", {})
	var cd_left := float(state.get("left", 0.0))
	var cd_total := maxf(float(state.get("total", 0.0)), 0.001)
	var disabled := bool(state.get("disabled", false)) or cd_left > 0.0
	var accent: Color = b.get("color", Color.WHITE)
	var fill := Color(1, 1, 1, 0.30) if pressed else Color(0.05, 0.06, 0.10, 0.52)
	if disabled and not pressed:
		fill = Color(0.04, 0.04, 0.06, 0.62)
	draw_rect(rect, fill)
	if is_move or b.id in ["block", "dodge"]:
		# Garis aksen warna serangan di atas tombol.
		var top := accent
		top.a = 0.35 if disabled else 0.95
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, 7)), top)
	if cd_left > 0.0:
		# Isian refill naik dari bawah selama cooldown.
		var frac := clampf(1.0 - cd_left / cd_total, 0.0, 1.0)
		var fill_h := rect.size.y * frac
		var refill := accent
		refill.a = 0.34
		draw_rect(Rect2(Vector2(rect.position.x, rect.end.y - fill_h),
			Vector2(rect.size.x, fill_h)), refill)
	var ring := Color(1, 1, 1, 0.95) if pressed else Color(1, 1, 1, 0.45)
	if bool(b.get("jurus", false)) and not disabled:
		ring = Color("#ffd23f")
	draw_rect(rect, ring, false, 4.0)
	var ink := Color(1, 1, 1, 0.98) if pressed else Color(1, 1, 1, 0.82)
	if disabled:
		ink = Color(1, 1, 1, 0.42)
	if is_move or b.id in ["block", "dodge"]:
		var label_len := String(b.label).length()
		_draw_label(b.label, rect.get_center() + Vector2(0, -13),
			23 if label_len > 12 else (25 if label_len > 10 else 30), ink)
		var sub := String(b.get("sub", ""))
		if cd_left > 0.0:
			sub = "%.1f dtk" % cd_left
		elif String(state.get("note", "")) != "":
			sub = String(state["note"])
		if sub != "":
			_draw_label(sub, rect.get_center() + Vector2(0, 24), 26,
				Color("#ffd23f") if cd_left > 0.0 else
				Color(1, 1, 1, 0.62))
	else:
		_draw_label(b.label, rect.get_center(), 30, ink)


func _draw_label(text: String, center: Vector2, size: int, ink: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(_font, center + Vector2(-w / 2.0, size * 0.36), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
