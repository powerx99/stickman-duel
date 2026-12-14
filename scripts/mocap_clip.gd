extends RefCounted
## One motion-capture clip exported from the Remotion motion library
## (data/<name>_clip.json, made by tools/export_walk_clip.py from CMU
## mocap data). Mirrors samplePose() in src/motion/motion.ts: linear
## interpolation between frames, then bone lengths restored.
##
## Pose joints are Vector3(x, y, z): x screen-right (direction of
## travel), y up with ground = 0, z toward the viewer, relative to the
## root x. Units are px at scale 1 (figure about 420 px tall).

var clip_name := ""
var fps := 30.0
var frames := 0
var loop := true
var speed := 0.0  # root speed, px per clip frame at scale 1
var contacts := {}
var support := {}  # "R"/"L" -> String of 'F' (foot down) / '-' per frame

var _joints: Array = []       # joint names, index = pose slot
var _bones: Array = []        # [parent_idx, child_idx, length]
var _poses: Array = []        # frames x joints x [x, y, z]


func _init(path: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	var d: Dictionary = JSON.parse_string(text)
	clip_name = d["name"]
	fps = float(d["fps"])
	frames = int(d["frames"])
	loop = bool(d["loop"])
	speed = float(d["speed"])
	contacts = d["contacts"]
	support = d["support"]
	_joints = d["joints"]
	_poses = d["poses"]
	var index := {}
	for i in _joints.size():
		index[_joints[i]] = i
	for b in d["bones"]:
		_bones.append([index[b[0]], index[b[1]], float(b[2])])


## Pose at clip time t (frames, may be fractional; loops wrap).
## Returns Dictionary joint_name -> Vector3.
func sample(t: float) -> Dictionary:
	var n := frames
	var u: float
	if loop:
		u = fposmod(t, float(n))
	else:
		u = clampf(t, 0.0, float(n - 1))
	var i0 := int(floor(u))
	var fr := u - float(i0)
	var i1 := (i0 + 1) % n if loop else mini(i0 + 1, n - 1)
	var pts: Array = []
	for j in _joints.size():
		var a: Array = _poses[i0][j]
		var b: Array = _poses[i1][j]
		pts.append(Vector3(
			lerpf(float(a[0]), float(b[0]), fr),
			lerpf(float(a[1]), float(b[1]), fr),
			lerpf(float(a[2]), float(b[2]), fr)))
	if fr != 0.0:
		_renorm(pts)
	var out := {}
	for j in _joints.size():
		out[_joints[j]] = pts[j]
	return out


## Is this foot ("R"/"L") planted at clip time t?
func foot_down(foot: String, t: float) -> bool:
	var s: String = support.get(foot, "")
	if s.is_empty():
		return false
	return s[int(floor(fposmod(t, float(frames))))] == "F"


func _renorm(pts: Array) -> void:
	for b in _bones:
		var a: int = b[0]
		var c: int = b[1]
		var delta: Vector3 = pts[c] - pts[a]
		var len := delta.length()
		if len > 0.001:
			pts[c] = pts[a] + delta / len * float(b[2])
