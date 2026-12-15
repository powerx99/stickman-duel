extends Node
## Design test (v0.7): desain karakter game = desain resmi promosi.
## Potret pixel 20x20 kelima petarung ada dan lengkap, warna resmi
## sheet karakter terpasang di data, figur tiap karakter bisa
## digambar tanpa error di kedua arah hadap.
## Run: godot --headless --path . res://tests/test_design.tscn

const Characters := preload("res://scripts/characters.gd")
const Portraits := preload("res://scripts/portraits.gd")
const Figure := preload("res://scripts/figure.gd")

var failures := 0


func _ready() -> void:
	# Potret resmi: 20 baris x 20 kolom, semua huruf ada di palet.
	for id in Characters.REAL:
		_check("portrait exists " + id, Portraits.has(id), "")
		var art: Array = Portraits.ART[id]
		var pal: Dictionary = Portraits.PAL[id]
		var ok := art.size() == 20
		for row in art:
			ok = ok and String(row).length() == 20
			for ch in String(row):
				ok = ok and pal.has(ch)
		_check("portrait grid+palette " + id, ok,
			"rows=%d pal=%d" % [art.size(), pal.size()])
	_check("acak has no portrait", not Portraits.has("acak"), "")

	# Warna resmi sheet karakter.
	_check("kaji off-white", Characters.data("kaji")["near"]
		== Color("#f4f4f0"), "")
	_check("udin orange-red", Characters.data("udin")["near"]
		== Color("#ff5a36"), "")
	_check("zeton blue/far/head", Characters.data("zeton")["near"]
		== Color("#35a2ff") and Characters.data("zeton")["far"]
		== Color("#1f6fb8") and Characters.data("zeton")["head_fill"]
		== Color("#35a2ff"), "")
	_check("zeno black", Characters.data("zeno")["near"]
		== Color("#08080b") and Characters.data("zeno")["far"]
		== Color("#0d0d12"), "")
	_check("yui skin", Characters.data("yui")["near"]
		== Color("#f0cdb2"), "")

	# Konstanta badan persis sheet promosi (unit dunia x K).
	_check("head radius sheet", is_equal_approx(Figure.HEAD_R,
		30.0 * Figure.K), str(Figure.HEAD_R))
	_check("line width sheet", is_equal_approx(Figure.LINE_W,
		13.0 * Figure.K), str(Figure.LINE_W))
	_check("zeno cell promo", is_equal_approx(Figure.ZENO_CELL,
		10.0 / 1.8 * Figure.K), str(Figure.ZENO_CELL))
	_check("yui cell promo", is_equal_approx(Figure.YUI_CELL,
		10.0 / 2.18 * Figure.K), str(Figure.YUI_CELL))
	_check("zeno flame colours", Figure.ZENO_FLAME == Color("#050507")
		and Figure.ZENO_EDGE == Color("#4a1830")
		and Figure.ZENO_HOT == Color("#b02a33"), "")

	# Figur tiap karakter menggambar pose idle + kombat tanpa error,
	# menghadap kanan dan kiri (termasuk baju pixel Yui, aura Zeno,
	# lengan otot Zeton).
	var main = preload("res://scenes/main.tscn").instantiate()
	main.settings_path = "user://test_design_settings.cfg"
	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(main.settings_path))
	add_child(main)
	await _frames(5)
	for id in Characters.REAL:
		main.p1_id = id
		main.com_id = "kaji" if id != "kaji" else "udin"
		main.show_arena()
		main.ai_enabled = false
		if main.music != null:
			main.music.stop()
		await _frames(10)
		_check("figure draws " + id,
			main.player.get_node("Figure").character_id == id, "")
		main.player.facing = -1
		await _frames(5)
		var fig = main.player.get_node("Figure")
		fig.blocking = true
		await _frames(3)
		fig.blocking = false
		fig.dodging = true
		await _frames(3)
		fig.dodging = false
		fig.ko_amount = 1.0
		await _frames(3)
		fig.ko_amount = 0.0
		main.player.facing = 1

	print("RESULT: %s (%d failures)"
		% ["ALL PASS" if failures == 0 else "FAILED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _check(name: String, ok: bool, detail: String) -> void:
	print("%s %s — %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1
