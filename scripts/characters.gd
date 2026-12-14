extends RefCounted
## Data petarung untuk menu pilih karakter + arena (v0.5).
##
## Urutan roster mengikuti menu pilih karakter v6 (UI Stickman):
## Kaji, Udin, Zeton, Acak, Zeno, Yui. HP dari combat sheet
## (Kaji 1000, Udin 900, Zeno 1200, Yui 950, Zeton 1100).
## Warna/tampilan dari stickman_character sheet. Kata GAYA/SENJATA
## mengikuti menu v2/v4/v5/v6 (pilihan Muse, belum disetujui kanzo);
## tinggi/berat sengaja tidak ditampilkan supaya tidak mengarang data.
## Gear TIDAK dipilih di update ini (menyusul).

const ORDER := ["kaji", "udin", "zeton", "acak", "zeno", "yui"]
const REAL := ["kaji", "udin", "zeton", "zeno", "yui"]

const DATA := {
	"kaji": {
		"name": "KAJI", "hp": 1000, "gaya": "BEBAS", "senjata": "PEDANG",
		"near": Color("#f4f4f0"), "far": Color("#8b909c"),
		"head_fill": Color(0.07, 0.08, 0.11), "accent": Color("#7fd8ff"),
	},
	"udin": {
		"name": "UDIN", "hp": 900, "gaya": "BEBAS", "senjata": "TINJU",
		"near": Color("#ff5a36"), "far": Color("#a83a24"),
		"head_fill": Color(0.10, 0.05, 0.04), "accent": Color("#ffd166"),
	},
	"zeton": {
		"name": "ZETON", "hp": 1100, "gaya": "OTOT", "senjata": "TINJU",
		"near": Color("#35a2ff"), "far": Color("#1f639e"),
		"head_fill": Color(0.04, 0.07, 0.12), "accent": Color("#35a2ff"),
	},
	"acak": {
		"name": "ACAK", "hp": 0, "gaya": "?", "senjata": "?",
		"near": Color("#ffd23f"), "far": Color("#b8860b"),
		"head_fill": Color(0.08, 0.07, 0.03), "accent": Color("#ffd23f"),
	},
	"zeno": {
		"name": "ZENO", "hp": 1200, "gaya": "GELAP", "senjata": "API HITAM",
		"near": Color("#15151c"), "far": Color("#0d0d12"),
		"head_fill": Color("#08080b"), "accent": Color("#ff3b30"),
	},
	"yui": {
		"name": "YUI", "hp": 950, "gaya": "SAMURAI", "senjata": "KATANA",
		"near": Color("#f0cdb2"), "far": Color("#c99a7d"),
		"head_fill": Color("#f0cdb2"), "accent": Color("#ff7a1a"),
	},
}


static func is_valid(id: String) -> bool:
	return id in ORDER


static func data(id: String) -> Dictionary:
	return DATA.get(id, DATA["kaji"])


static func display_name(id: String) -> String:
	return String(data(id)["name"])


## ACAK -> petarung sungguhan acak; id lain kembali apa adanya.
static func resolve(id: String) -> String:
	if id == "acak":
		return REAL[randi() % REAL.size()]
	return id if id in REAL else "kaji"
