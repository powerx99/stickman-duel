extends Node
## Combat test (v0.6): tombol kombat per karakter, damage eksak
## combat sheet, whiff, tangkis, hindar + balasan Udin, cooldown
## semua skill (tidak bisa dipakai ulang, tombol menampilkan sisa
## waktu, bisa lagi setelah selesai), jurus 10 dtk, pasif api hitam
## Zeno, Tenang Yui, Tebasan Kilat sekali per duel, K.O. lanjut
## ronde, timeout pemenang, COM AI menyerang pemain.
## Run: godot --headless --path . res://tests/test_combat.tscn

var failures := 0
var main: Node2D


func _ready() -> void:
	main = preload("res://scenes/main.tscn").instantiate()
	main.settings_path = "user://test_combat_settings.cfg"
	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(main.settings_path))
	add_child(main)
	await _frames(5)

	# Tombol berbeda per karakter.
	_setup("kaji", "udin")
	var ids: Array = main.touch_controls.button_ids()
	_check("Kaji buttons", "move:tebas" in ids and "move:kombo" in ids
		and "move:pukul_api" not in ids and "block" in ids
		and "dodge" in ids, "ids=%s" % str(ids))
	_setup("zeno", "kaji")
	ids = main.touch_controls.button_ids()
	_check("Zeno buttons differ", "move:semburan_api" in ids
		and "move:tebas" not in ids, "ids=%s" % str(ids))
	_setup("yui", "kaji")
	ids = main.touch_controls.button_ids()
	_check("Yui buttons incl ultimate", "move:tebasan_kilat" in ids
		and "move:nukitsuke" in ids, "ids=%s" % str(ids))

	# Serangan masuk: damage eksak sheet (Tebas Kaji 50).
	_setup("kaji", "udin")
	_check("tebas starts", main.start_attack("p1", "tebas"), "")
	_check("cannot spam during attack/cooldown",
		not main.start_attack("p1", "tebas")
		and main.cooldown_left("p1", "tebas") > 0.3,
		"cd=%.2f" % main.cooldown_left("p1", "tebas"))
	await _sec(0.30)
	_check("tebas fx arc + popup damage",
		"arc" in main.combat_fx.fx_kinds()
		and "dmg" in main.combat_fx.fx_kinds(),
		"kinds=%s" % str(main.combat_fx.fx_kinds()))
	await _sec(0.35)
	_check("tebas damage 50", main.hp["com"] == 850,
		"hp=%d" % main.hp["com"])
	_check("basic cooldown done after attack time",
		main.cooldown_left("p1", "tebas") <= 0.0, "")

	# Cooldown skill khusus: Tusuk 2 dtk dari akhir serangan.
	_place(300.0)
	_check("tusuk starts", main.start_attack("p1", "tusuk"), "")
	await _sec(0.55)
	_check("tusuk damage 30", main.hp["com"] == 820,
		"hp=%d" % main.hp["com"])
	_check("tusuk on cooldown, button shows time left",
		not main.start_attack("p1", "tusuk")
		and main.cooldown_left("p1", "tusuk") > 1.4
		and float(main.touch_controls.combat_state["tusuk"]["left"]) > 1.4,
		"cd=%.2f" % main.cooldown_left("p1", "tusuk"))
	main._fight_time += 2.1
	_place(300.0)
	_check("tusuk usable again after cooldown",
		main.start_attack("p1", "tusuk"), "")
	await _sec(0.55)

	# Whiff di luar jangkauan: tidak ada damage.
	_setup("kaji", "udin")
	_place(950.0)
	main.start_attack("p1", "tebas")
	await _sec(0.30)
	_check("whiff trail only, no popup",
		"arc" in main.combat_fx.fx_kinds()
		and "dmg" not in main.combat_fx.fx_kinds(),
		"kinds=%s" % str(main.combat_fx.fx_kinds()))
	await _sec(0.35)
	_check("whiff no damage", main.hp["com"] == 900,
		"hp=%d" % main.hp["com"])

	# Tangkis eksak: Tebas 50 ke tangkis Udin 40% -> 30 masuk.
	_setup("kaji", "udin")
	main._ai["block_until"] = main._fight_time + 5.0
	main.start_attack("p1", "tebas")
	await _sec(0.30)
	_check("block shield fx", "shield" in main.combat_fx.fx_kinds(),
		"kinds=%s" % str(main.combat_fx.fx_kinds()))
	await _sec(0.35)
	_check("block reduction exact 50->30", main.hp["com"] == 870,
		"hp=%d" % main.hp["com"])

	# Hindar kebal + jendela Balasan Udin.
	_setup("udin", "kaji")
	_place(230.0)
	_check("balasan locked before dodge",
		not main.start_attack("p1", "balasan"), "")
	_check("dodge starts", main.start_dodge("p1"), "")
	_check("dodge ghost fx", "ghost" in main.combat_fx.fx_kinds(),
		"kinds=%s" % str(main.combat_fx.fx_kinds()))
	main.start_attack("com", "tebas")
	await _sec(0.38)
	_check("dodge invulnerable", main.hp["p1"] == 900,
		"hp=%d" % main.hp["p1"])
	_check("balasan opens after successful dodge",
		main.start_attack("p1", "balasan"), "")
	await _sec(0.45)
	_check("balasan damage 60", main.hp["com"] == 940,
		"hp=%d" % main.hp["com"])

	# Jurus Semburan Api 300 + cooldown resmi 10 dtk.
	_setup("zeno", "kaji")
	_place(600.0)
	_check("semburan starts", main.start_attack("p1", "semburan_api"), "")
	_check("semburan charge fx",
		"charge" in main.combat_fx.fx_kinds(),
		"kinds=%s" % str(main.combat_fx.fx_kinds()))
	await _sec(1.30)
	_check("semburan breath + flames fx",
		"breath" in main.combat_fx.fx_kinds()
		and "flames" in main.combat_fx.fx_kinds(),
		"kinds=%s" % str(main.combat_fx.fx_kinds()))
	await _sec(1.55)
	_check("semburan damage 300", main.hp["com"] == 700,
		"hp=%d" % main.hp["com"])
	_check("jurus cooldown 10s blocks reuse",
		not main.start_attack("p1", "semburan_api")
		and main.cooldown_left("p1", "semburan_api") > 9.0,
		"cd=%.2f" % main.cooldown_left("p1", "semburan_api"))
	main._fight_time += 10.1
	_place(600.0)
	_check("jurus usable after 10s",
		main.start_attack("p1", "semburan_api"), "")
	await _sec(0.2)

	# Pasif api hitam: 5 pukulan bersih -> bakar 20 total.
	_setup("zeno", "kaji")
	for i in range(5):
		_place(200.0)
		main.start_attack("p1", "pukul_api")
		await _sec(0.95)
	_check("5 clean punches 250 (+burn mulai)", main.hp["com"] <= 750,
		"hp=%d" % main.hp["com"])
	await _sec(2.3)
	_check("burn drains 20 more", main.hp["com"] == 730,
		"hp=%d" % main.hp["com"])

	# Tenang Yui: tebasan dasar pertama bersih walau ditangkis.
	_setup("yui", "kaji")
	_place(320.0)
	main._ai["block_until"] = main._fight_time + 5.0
	main.start_attack("p1", "kirioroshi")
	await _sec(0.85)
	_check("Tenang first cut clean 60 through block",
		main.hp["com"] == 940, "hp=%d" % main.hp["com"])
	_place(320.0)
	main._ai["block_until"] = main._fight_time + 5.0
	main.start_attack("p1", "kirioroshi")
	await _sec(0.85)
	_check("second cut blocked 60->12", main.hp["com"] == 928,
		"hp=%d" % main.hp["com"])

	# Tebasan Kilat: 300, berakhir di belakang lawan, sekali per duel.
	_setup("yui", "kaji")
	_place(500.0)
	_check("ultimate starts", main.start_attack("p1", "tebasan_kilat"),
		"")
	await _sec(3.20)
	_check("ultimate flicker ghost fx",
		"ghost" in main.combat_fx.fx_kinds(),
		"kinds=%s" % str(main.combat_fx.fx_kinds()))
	await _sec(1.75)
	_check("ultimate damage 300 + behind enemy",
		main.hp["com"] == 700
		and main.player.position.x > main.opponent.position.x,
		"hp=%d p1x=%.0f comx=%.0f" % [main.hp["com"],
			main.player.position.x, main.opponent.position.x])
	_check("ultimate once per duel",
		not main.start_attack("p1", "tebasan_kilat")
		and bool(main.touch_controls.combat_state["tebasan_kilat"]
			["disabled"]), "")

	# K.O. -> banner, pip kemenangan, ronde berikut HP penuh.
	_setup("kaji", "udin")
	main.hp["com"] = 40
	_place(300.0)
	main.start_attack("p1", "tebas")
	await _sec(0.65)
	_check("K.O. round end + win pip", main.match_phase == "round_end"
		and main.wins["p1"] == 1 and main.match_hud.banner_big == "K.O.",
		"phase=%s wins=%d" % [main.match_phase, main.wins["p1"]])
	await _sec(2.7)
	_check("next round full HP", main.match_phase == "fight"
		and main.current_round == 2 and main.hp["com"] == 900
		and main.hp["p1"] == 1000,
		"round=%d hp=%d/%d" % [main.current_round, main.hp["p1"],
			main.hp["com"]])

	# Timeout: sisa HP persen lebih besar menang ronde.
	_setup("kaji", "udin")
	main.hp["p1"] = 500   # 50%
	main.hp["com"] = 800  # 89%
	main.time_left = 0.05
	await _sec(0.3)
	_check("timeout winner by HP share", main.wins["com"] == 1
		and main.match_hud.banner_big == "WAKTU HABIS",
		"wins=%s" % str(main.wins))

	# COM AI menyerang pemain.
	_setup("kaji", "udin")
	main.ai_enabled = true
	_place(520.0)
	var hurt := false
	for i in range(60 * 7):
		await _frames(1)
		if main.hp["p1"] < 1000:
			hurt = true
			break
	_check("COM AI attacks player", hurt, "hp=%d" % main.hp["p1"])

	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(main.settings_path))
	print("TEST RESULT: %s (%d failures)"
		% ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _setup(p1: String, com: String) -> void:
	main.p1_id = p1
	main.com_id = com
	main.round_time = 60
	main.round_count = 3
	main.show_arena()
	main.ai_enabled = false
	_place(300.0)


func _place(dist: float) -> void:
	main.player.position = Vector2(760.0, main.FLOOR_Y)
	main.player.velocity = Vector2.ZERO
	main.player.facing = 1
	main.opponent.position = Vector2(760.0 + dist, main.FLOOR_Y)
	main.opponent.standalone_facing = -1
	main.opponent_label.position.x = main.opponent.position.x - 52.0


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _sec(s: float) -> void:
	await _frames(int(round(s * 60.0)))


func _check(name: String, ok: bool, detail: String) -> void:
	print("%s %s — %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1
