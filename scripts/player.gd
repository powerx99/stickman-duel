extends CharacterBody2D
## Kaji character controller: run left/right, jump, crouch.
## CharacterBody2D so later combat (pushback, hitboxes, floor/walls) builds on
## Godot's kinematic physics instead of hand-rolled collision.

# Movement values are Muse's first-pass choices, tuned for a fighting-game feel.
const SPEED := 540.0          # px/s top run speed
const ACCEL := 3400.0         # px/s^2 reaching top speed (~0.16 s)
const DECEL := 3800.0         # px/s^2 stopping (~0.14 s, no sliding)
const AIR_ACCEL := 2200.0     # px/s^2 steering while airborne
const GRAVITY := 2700.0       # px/s^2, snappy fall
const JUMP_VELOCITY := -1180.0  # ~258 px jump height, ~0.44 s to apex
const MAX_FALL := 1600.0

var facing := 1               # 1 = right, -1 = left
var crouching := false
var walk_phase := 0.0         # advances with ground speed, drives leg swing
var idle_time := 0.0          # drives the agile idle footwork
var air_time := 0.0

# Set by on-screen touch buttons (main.gd); OR-ed with keyboard actions.
var touch_left := false
var touch_right := false
var touch_jump := false
var touch_crouch := false
var _touch_jump_prev := false
# Set by main.gd when START was chosen with Space still held, so Kaji
# does not jump the moment the arena appears; clears on release.
var jump_suppressed := false
# Kombat (v0.6): main.gd mengunci gerak selama menyerang/tangkis/
# hindar/kena pukul/K.O.; knockback_x = dorongan dari pukulan lawan.
var combat_lock := false
var knockback_x := 0.0

@onready var figure: Node2D = $Figure


func _physics_process(delta: float) -> void:
	var dir := 0.0
	if not combat_lock:
		if Input.is_action_pressed("move_left") or touch_left:
			dir -= 1.0
		if Input.is_action_pressed("move_right") or touch_right:
			dir += 1.0

	var grounded := is_on_floor()
	crouching = grounded and not combat_lock and \
		(Input.is_action_pressed("crouch") or touch_crouch)

	if dir != 0.0 and not crouching:
		facing = 1 if dir > 0.0 else -1

	# Horizontal movement. Crouching plants the feet: no movement.
	var target := 0.0
	if not crouching:
		target = dir * SPEED
	var rate := DECEL
	if dir != 0.0 and not crouching:
		rate = ACCEL if grounded else AIR_ACCEL
	velocity.x = move_toward(velocity.x, target, rate * delta)
	if absf(knockback_x) > 1.0:
		velocity.x += knockback_x
		knockback_x = move_toward(knockback_x, 0.0, 2600.0 * delta)

	# Gravity and jump (single jump only, from the ground).
	if grounded:
		air_time = 0.0
		if velocity.y > 0.0:
			velocity.y = 0.0
	else:
		air_time += delta
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)

	var jump_pressed := Input.is_action_just_pressed("jump") \
		or (touch_jump and not _touch_jump_prev)
	_touch_jump_prev = touch_jump
	if jump_suppressed:
		jump_pressed = false
		if not Input.is_action_pressed("jump") and not touch_jump:
			jump_suppressed = false
	if grounded and not crouching and not combat_lock and jump_pressed:
		velocity.y = JUMP_VELOCITY

	move_and_slide()

	# Animation drivers.
	idle_time += delta
	if grounded and absf(velocity.x) > 20.0:
		walk_phase += absf(velocity.x) * delta / 95.0  # stride length ~95 px
	figure.queue_redraw()
