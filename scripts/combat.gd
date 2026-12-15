extends RefCounted
## Data kombat per karakter (v0.6). Damage, waktu serangan, HP,
## tangkis/hindar, dan jangkauan dari combat sheet yang disetujui
## kanzo (stickman_combat/references/combat.md) — jangan diubah
## tanpa persetujuan. Jangkauan sheet diukur pada figur ~420 px;
## figur Godot ~400 px, jadi dikali SCALE.
##
## Cooldown (arahan kanzo 2026-12-14 "Skill harus ada cooldown"):
## SEMUA serangan punya cooldown yang tampil di tombol. Serangan
## dasar: cooldown = waktu serangannya. Skill khusus: cooldown
## tambahan dihitung dari akhir serangan — nilai tambahannya
## pilihan Muse, BELUM disetujui kanzo, kecuali jurus utama
## 10 detik yang resmi dari combat sheet. Balasan Udin hanya
## terbuka 0,2 dtk setelah hindar berhasil (tunggu hindar 1,0 dtk
## adalah cooldown-nya). Tebasan Kilat Yui sekali per duel.
##
## Tiap serangan: hits = daftar pukulan {at: detik dari mulai,
## dmg, reach (px sheet), push (px sheet), flags}. Flags per
## serangan: half_block (tangkis hanya separuh), unblockable,
## breath (tangkis selalu separuh damage), ground (hanya kena
## lawan di tanah), basic (serangan dasar; Tenang Yui), jurus,
## ultimate, counter (hanya jendela balasan), step (maju px sheet
## saat mulai), pose (pose prosedural di figure.gd), color (VFX).

const SCALE := 0.95  # figur Godot ~400 px vs sheet ~420 px

# Tangkis berhenti / hindar lama / hindar jarak px / tunggu hindar.
const DEFENSE := {
	"kaji": {"block": 0.80, "dodge_time": 0.5, "dodge_dist": 140.0,
		"dodge_wait": 1.5},
	"udin": {"block": 0.40, "dodge_time": 0.3, "dodge_dist": 110.0,
		"dodge_wait": 1.0},
	"zeno": {"block": 0.60, "dodge_time": 0.7, "dodge_dist": 170.0,
		"dodge_wait": 2.0},
	"yui": {"block": 0.70, "dodge_time": 0.4, "dodge_dist": 130.0,
		"dodge_wait": 1.5},
	"zeton": {"block": 0.85, "dodge_time": 0.6, "dodge_dist": 120.0,
		"dodge_wait": 2.0},
}

const MOVES := {
	"kaji": [
		{"id": "tebas", "label": "TEBAS", "dmg_label": "50",
			"total": 0.5, "cooldown": 0.0, "basic": true, "pose": "slash",
			"color": Color("#7fd8ff"),
			"hits": [{"at": 0.22, "dmg": 50, "reach": 336.0}]},
		{"id": "tusuk", "label": "TUSUK", "dmg_label": "30",
			"total": 0.4, "cooldown": 2.0, "pose": "thrust",
			"color": Color("#7fd8ff"),
			"hits": [{"at": 0.18, "dmg": 30, "reach": 462.0}]},
		{"id": "tebas_berat", "label": "TEBAS BERAT", "dmg_label": "110",
			"total": 1.2, "cooldown": 4.0, "half_block": true,
			"pose": "heavy_slash", "color": Color("#ffb03a"),
			"hits": [{"at": 0.62, "dmg": 110, "reach": 336.0,
				"push": 90.0}]},
		{"id": "kombo", "label": "KOMBO", "dmg_label": "40+40+70",
			"total": 1.5, "cooldown": 6.0, "pose": "slash",
			"color": Color("#7fd8ff"),
			"hits": [{"at": 0.25, "dmg": 40, "reach": 336.0},
				{"at": 0.70, "dmg": 40, "reach": 336.0},
				{"at": 1.12, "dmg": 70, "reach": 336.0,
					"push": 120.0}]},
	],
	"udin": [
		{"id": "pukul", "label": "PUKUL", "dmg_label": "30",
			"total": 0.3, "cooldown": 0.0, "basic": true, "pose": "punch",
			"color": Color("#ffd166"),
			"hits": [{"at": 0.13, "dmg": 30, "reach": 215.0}]},
		{"id": "beruntun", "label": "BERUNTUN", "dmg_label": "5x20",
			"total": 1.0, "cooldown": 4.0, "pose": "flurry",
			"color": Color("#ffd166"),
			"hits": [{"at": 0.14, "dmg": 20, "reach": 215.0},
				{"at": 0.31, "dmg": 20, "reach": 215.0},
				{"at": 0.48, "dmg": 20, "reach": 215.0},
				{"at": 0.65, "dmg": 20, "reach": 215.0},
				{"at": 0.82, "dmg": 20, "reach": 215.0}]},
		{"id": "uppercut", "label": "UPPERCUT", "dmg_label": "80",
			"total": 0.9, "cooldown": 3.0, "half_block": true,
			"pose": "uppercut", "color": Color("#ff9a3a"),
			"hits": [{"at": 0.42, "dmg": 80, "reach": 200.0,
				"push": 70.0}]},
		{"id": "balasan", "label": "BALASAN", "dmg_label": "60",
			"total": 0.3, "cooldown": 0.0, "counter": true, "step": 110.0,
			"pose": "punch", "color": Color("#ffe98a"),
			"hits": [{"at": 0.13, "dmg": 60, "reach": 215.0}]},
	],
	"zeno": [
		{"id": "pukul_api", "label": "PUKUL API", "dmg_label": "50",
			"total": 0.9, "cooldown": 0.0, "basic": true,
			"pose": "fire_punch", "color": Color("#ff3b30"),
			"hits": [{"at": 0.42, "dmg": 50, "reach": 215.0}]},
		{"id": "hantaman_bara", "label": "HANTAMAN BARA",
			"dmg_label": "120", "total": 2.0, "cooldown": 5.0,
			"half_block": true, "pose": "smash",
			"color": Color("#ff5a2a"),
			"hits": [{"at": 1.05, "dmg": 120, "reach": 192.0,
				"push": 110.0}]},
		{"id": "cengkeraman_api", "label": "CENGKERAMAN",
			"dmg_label": "3x30", "total": 1.8, "cooldown": 6.0,
			"unblockable": true, "pose": "grab",
			"color": Color("#b02a33"),
			"hits": [{"at": 0.60, "dmg": 30, "reach": 340.0},
				{"at": 0.95, "dmg": 30, "reach": 340.0},
				{"at": 1.30, "dmg": 30, "reach": 340.0,
					"push": 80.0}]},
		{"id": "injakan_api", "label": "INJAKAN API", "dmg_label": "60",
			"total": 1.4, "cooldown": 4.0, "ground": true,
			"pose": "stomp", "color": Color("#ff7a1a"),
			"hits": [{"at": 0.65, "dmg": 60, "reach": 630.0,
				"push": 150.0}]},
		{"id": "semburan_api", "label": "SEMBURAN API",
			"dmg_label": "300", "total": 2.6, "cooldown": 10.0,
			"jurus": true, "breath": true, "pose": "breath",
			"color": Color("#ff2a1a"),
			"hits": [{"at": 1.15, "dmg": 300, "reach": 840.0,
				"push": 130.0}]},
	],
	"yui": [
		# Jangkauan katana belum diputuskan di sheet; nilai di sini
		# pilihan Muse (lebih jauh dari tebas Kaji 336).
		{"id": "kirioroshi", "label": "KIRIOROSHI", "dmg_label": "60",
			"total": 0.7, "cooldown": 0.0, "basic": true,
			"pose": "katana_down", "color": Color("#ff7a1a"),
			"hits": [{"at": 0.32, "dmg": 60, "reach": 380.0}]},
		{"id": "kesagiri", "label": "KESAGIRI", "dmg_label": "45",
			"total": 0.5, "cooldown": 2.0, "basic": true,
			"pose": "katana_diag", "color": Color("#ff9a3a"),
			"hits": [{"at": 0.22, "dmg": 45, "reach": 400.0}]},
		{"id": "tsuki", "label": "TSUKI", "dmg_label": "40",
			"total": 0.6, "cooldown": 2.5, "basic": true,
			"pose": "katana_thrust", "color": Color("#ffb03a"),
			"hits": [{"at": 0.27, "dmg": 40, "reach": 470.0}]},
		{"id": "nukitsuke", "label": "NUKITSUKE", "dmg_label": "200",
			"total": 1.6, "cooldown": 10.0, "jurus": true,
			"pose": "nukitsuke", "color": Color("#ff5a1a"),
			"hits": [{"at": 0.85, "dmg": 200, "reach": 430.0,
				"push": 100.0}]},
		{"id": "tebasan_kilat", "label": "TEBASAN KILAT",
			"dmg_label": "300", "total": 4.6, "cooldown": 0.0,
			"ultimate": true, "unblockable": true, "pose": "ultimate",
			"color": Color("#ffd23f"),
			"hits": [{"at": 3.85, "dmg": 300, "reach": 9999.0,
				"push": 160.0}]},
	],
	"zeton": [
		{"id": "tinju_berat", "label": "TINJU BERAT", "dmg_label": "45",
			"total": 0.8, "cooldown": 0.0, "basic": true,
			"pose": "heavy_punch", "color": Color("#35a2ff"),
			"hits": [{"at": 0.42, "dmg": 45, "reach": 311.0}]},
		{"id": "sapuan_lengan", "label": "SAPUAN LENGAN",
			"dmg_label": "60", "total": 1.1, "cooldown": 3.0,
			"pose": "sweep", "color": Color("#35a2ff"),
			"hits": [{"at": 0.62, "dmg": 60, "reach": 319.0,
				"push": 60.0}]},
		{"id": "bantingan", "label": "BANTINGAN", "dmg_label": "90",
			"total": 1.6, "cooldown": 5.0, "unblockable": true,
			"pose": "slam", "color": Color("#7fd8ff"),
			"hits": [{"at": 0.88, "dmg": 90, "reach": 257.0,
				"push": 120.0}]},
		{"id": "hantaman_tanah", "label": "HANTAMAN TANAH",
			"dmg_label": "180", "total": 2.0, "cooldown": 10.0,
			"jurus": true, "ground": true, "pose": "ground_slam",
			"color": Color("#ffb03a"),
			"hits": [{"at": 1.25, "dmg": 180, "reach": 560.0,
				"push": 180.0}]},
	],
}


static func moves(char_id: String) -> Array:
	return MOVES.get(char_id, MOVES["kaji"])


static func move_by_id(char_id: String, move_id: String) -> Dictionary:
	for m in moves(char_id):
		if m["id"] == move_id:
			return m
	return {}


static func defense(char_id: String) -> Dictionary:
	return DEFENSE.get(char_id, DEFENSE["kaji"])
