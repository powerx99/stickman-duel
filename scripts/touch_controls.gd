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
##   bottom-right: LOMPAT (big), JONGKOK (smaller, lower-left of it);
##                 space above JONGKOK is left free for future attack
##                 buttons (none invented yet)
##   top-right   : small VFX demo buttons under the COM HUD plate
##                 (temporary, until combat)
##   top-left    : MENU below CEK UPDATE, MUSIK toggle below MENU
##                 (phones have no M key; HUD plates own the top row)
## Sizes/positions/labels are Muse's choices for kanzo to judge.

signal vfx_requested(which: StringName)
signal music_requested
signal menu_requested

const MOUSE_INDEX := -999
const HIT_PAD := 1.18  # forgiving hit area, slightly larger than the drawing

var player: CharacterBody2D

# Each button: id, kind ("hold" sets a player flag, "action" fires a
# signal on press), shape ("circle" center+radius, "rect"), label.
var _buttons: Array[Dictionary] = []
var _touches: Dictionary = {}  # touch index (or MOUSE_INDEX) -> button id
var _font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()
	_buttons = [
		{"id": "left", "kind": "hold", "shape": "circle",
			"center": Vector2(185, 875), "radius": 118.0, "label": ""},
		{"id": "right", "kind": "hold", "shape": "circle",
			"center": Vector2(455, 875), "radius": 118.0, "label": ""},
		{"id": "crouch", "kind": "hold", "shape": "circle",
			"center": Vector2(1455, 905), "radius": 102.0, "label": "JONGKOK"},
		{"id": "jump", "kind": "hold", "shape": "circle",
			"center": Vector2(1735, 845), "radius": 128.0, "label": "LOMPAT"},
		{"id": "music", "kind": "action", "shape": "rect",
			"rect": Rect2(48, 388, 170, 64), "label": "MUSIK"},
		{"id": "menu", "kind": "action", "shape": "rect",
			"rect": Rect2(48, 308, 170, 64), "label": "MENU"},
		{"id": "vfx_flash", "kind": "action", "shape": "rect",
			"rect": Rect2(1160, 158, 160, 76), "label": "FLASH"},
		{"id": "vfx_impact", "kind": "action", "shape": "rect",
			"rect": Rect2(1340, 158, 170, 76), "label": "IMPACT"},
		{"id": "vfx_shock", "kind": "action", "shape": "rect",
			"rect": Rect2(1530, 158, 160, 76), "label": "SHOCK"},
		{"id": "vfx_heavy", "kind": "action", "shape": "rect",
			"rect": Rect2(1710, 158, 160, 76), "label": "HEAVY"},
	]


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
			else:
				vfx_requested.emit(StringName(id))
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
			return b.id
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
	var fill := Color(1, 1, 1, 0.30) if pressed else Color(0.05, 0.06, 0.10, 0.42)
	var ring := Color(1, 1, 1, 0.95) if pressed else Color(1, 1, 1, 0.45)
	draw_rect(rect, fill)
	draw_rect(rect, ring, false, 4.0)
	_draw_label(b.label, rect.get_center(), 30,
		Color(1, 1, 1, 0.98) if pressed else Color(1, 1, 1, 0.75))


func _draw_label(text: String, center: Vector2, size: int, ink: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(_font, center + Vector2(-w / 2.0, size * 0.36), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
