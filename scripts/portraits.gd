extends RefCounted
## Potret pixel resmi 20x20 (v0.7), disalin persis dari data
## Remotion: src/portraits/{zeno,yui,zeton}Portrait.ts dan
## STICK_ART + PAL_STICK_L/R (Kaji/Udin) dari menu pilih
## karakter. "." = latar ubin potret. Digambar menghadap kanan;
## sisi COM dicerminkan.

const ART := {
	"kaji": [
		"....................",
		".......HHHHHH.......",
		".....HHHHHHHHHH.....",
		"....HHHHHHHHHHHH....",
		"...HHHHHHHHHHHHHH...",
		"..BBBBBBBBBBBBBBBB..",
		"bbBBBBBBBBBBBBBBBB..",
		"b.HHHHHHHHHHHHHHHH..",
		"bbHHHHHHHHEEHHEEHH..",
		".bHHHHHHHHEEHHEEHH..",
		"..HHHHHHHHHHHHHHHH..",
		"...HHHHHHHHHHHHHH...",
		"....HHHHHHHHHHHH....",
		".....HHHHHHHHHH.....",
		".......HHHHHH.......",
		".........HH.........",
		".........HH.........",
		"...HHHHHHHHHHHHHH...",
		"..HHH....HH....HHH..",
		"..HH.....HH.....HH..",
	],
	"udin": [
		"....................",
		".......HHHHHH.......",
		".....HHHHHHHHHH.....",
		"....HHHHHHHHHHHH....",
		"...HHHHHHHHHHHHHH...",
		"..BBBBBBBBBBBBBBBB..",
		"bbBBBBBBBBBBBBBBBB..",
		"b.HHHHHHHHHHHHHHHH..",
		"bbHHHHHHHHEEHHEEHH..",
		".bHHHHHHHHEEHHEEHH..",
		"..HHHHHHHHHHHHHHHH..",
		"...HHHHHHHHHHHHHH...",
		"....HHHHHHHHHHHH....",
		".....HHHHHHHHHH.....",
		".......HHHHHH.......",
		".........HH.........",
		".........HH.........",
		"...HHHHHHHHHHHHHH...",
		"..HHH....HH....HHH..",
		"..HH.....HH.....HH..",
	],
	"zeton": [
		"........BBBB........",
		".......BHHHHB.......",
		".BBB..BHHHHHHB..BBB.",
		"BBBB..BBBHHHHB..BBBB",
		"BBBB..BBBBBBHB..BBBB",
		".BBB..BBBBBBBB..BBB.",
		".BbBB..BBBBBB..BBbB.",
		".BbBB...BBBB...BBbB.",
		"BBBBB....BB....BBBBB",
		".BBBBbBBBBBBBBbBBBB.",
		"..BBbBBbBBBBbBBbBB..",
		"..BBbBBbBBBBbBBbBB..",
		"...BBBBbBBBBbBBBB...",
		"....bbbbBBBBbbbb....",
		"........BBBB........",
		"........BBBB........",
		".......BBBBBB.......",
		"......BB....BB......",
		".....BB......BB.....",
		"....BBB......BBB....",
	],
	"zeno": [
		"......M.............",
		"...M.eFe....M.......",
		".....eFe.M.eFe..M...",
		"..M.eFFeeFeeFFe.....",
		".eFeeFfFeFFeFfFe.M..",
		".eFfeFFFFRRRRFFFeFe.",
		"..eFFFFRRKKKKRRFfFe.",
		"..eFFFFRKKKKKKRFFFe.",
		".efFFFRKKKKKKKKRFfe.",
		".eFFFFRKKYKKKYKRFe..",
		"..efFFRKKYWKWYKRFe..",
		"..eFFFRKKKKKKKKRFe..",
		"...efFFRKKKKKKRFe.M.",
		".MeeFFFRRKKKKRRfee..",
		".eFeeFFFFRRRRFeeeFe.",
		"eFFe.eeeRRKKRR.eFFe.",
		"eFFe..RRKKKKKKRReFFe",
		".eFeRRKK..KK..KKRRFe",
		"..RRKK....KK....KKRR",
		"..KK......KK......KK",
	],
	"yui": [
		"...P.G..............",
		"..PPP.GHHHHHHH......",
		"..PP..HHhhhhhHH..a..",
		".HHH.HHHHHHHHHHH....",
		".HHH.HHHHHHHHHHH..A.",
		".HHH.HHHHHHHHHHH....",
		".HhH.HHHHHHSSSSH.Y..",
		".HhH.HHSSSSSSSSH....",
		".HhH.HHSSSSEESSH....",
		".HhH.HHSSSSESSS.....",
		".HhH.HHSSSSSSS......",
		".HhH.HHSSSSBBS......",
		".HhH.HH.SSSSm.......",
		".HHH.H...SSS........",
		".HHHTTTTCTSTCTTTT...",
		".HhTTtTTTCSCTTTttt..",
		".HHTTtTTTTCTTTTttt..",
		".HTTTtTTTTTTTTTttt..",
		"..OOOOOOooooOOOOOO..",
		"..OooOOOOOGOOOOOOO..",
	],
}

const PAL := {
	"kaji": {".": Color("#16233f"), "H": Color("#f4f4f0"), "E": Color("#14161c"), "B": Color("#4aa8ff"), "b": Color("#2a6fd0")},
	"udin": {".": Color("#3a1414"), "H": Color("#ff5a36"), "E": Color("#14161c"), "B": Color("#ffd166"), "b": Color("#d99a1c")},
	"zeton": {".": Color("#37402a"), "B": Color("#35a2ff"), "b": Color("#1f6fb8"), "d": Color("#14507f"), "H": Color("#17120f")},
	"zeno": {".": Color("#54426e"), "K": Color("#08080b"), "R": Color("#7a2436"), "F": Color("#050507"), "f": Color("#15101c"), "e": Color("#4a1830"), "M": Color("#b02a33"), "Y": Color("#ff3b30"), "W": Color("#ffd0c0")},
	"yui": {".": Color("#6e4a3a"), "H": Color("#2a1d24"), "h": Color("#54384a"), "S": Color("#f0cdb2"), "E": Color("#1c1218"), "m": Color("#a8505e"), "B": Color("#e89aa0"), "P": Color("#e56b8c"), "G": Color("#c9973f"), "T": Color("#17635f"), "t": Color("#0f4748"), "C": Color("#f3e5cf"), "O": Color("#7a3b5e"), "o": Color("#9a4a72"), "A": Color("#ff7a1a"), "a": Color("#ffb03a"), "Y": Color("#ffd166")},
}

static func has(id: String) -> bool:
	return ART.has(id)


## Gambar potret memenuhi rect (sel persegi, run sewarna digabung
## supaya jumlah draw_rect tetap kecil). mirror = cerminkan kolom
## untuk petarung sisi kanan (COM).
static func draw_portrait(canvas: CanvasItem, id: String, rect: Rect2,
		mirror: bool = false) -> void:
	if not ART.has(id):
		return
	var art: Array = ART[id]
	var pal: Dictionary = PAL[id]
	var cell := minf(rect.size.x, rect.size.y) / 20.0
	var origin := rect.position + (rect.size - Vector2(cell, cell) * 20.0) * 0.5
	for row in range(20):
		var line: String = art[row]
		var col := 0
		while col < 20:
			var ch := line[col]
			var end := col + 1
			while end < 20 and line[end] == ch:
				end += 1
			if pal.has(ch):
				var x0 := 19 - (end - 1) if mirror else col
				canvas.draw_rect(Rect2(
					origin + Vector2(x0 * cell, row * cell),
					Vector2((end - col) * cell + 0.5, cell + 0.5)),
					pal[ch])
			col = end

