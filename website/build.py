#!/usr/bin/env python3
"""Builds docs/index.html (GitHub Pages) from one source.
Run: python3 website/build.py   (from the repo root, or anywhere)
Edit the data blocks below (CHARS, PRE_REGISTER, KABAR, HOME) then rebuild,
commit, and push to main. GitHub Pages serves docs/ at
https://powerx99.github.io/stickman-duel/
Moved from Blogger (power-x99.blogspot.com) on 2026-12-14 at kanzo's request.
"""
import html, pathlib, urllib.parse

HERE = pathlib.Path(__file__).parent
ROOT = HERE.parent


def svg_uri_file(name):
    svg = (HERE / "portraits" / name).read_text(encoding="utf-8")
    return "data:image/svg+xml," + urllib.parse.quote(svg, safe="/:=' ")


PT_KAJI = svg_uri_file("kaji.svg")
PT_UDIN = svg_uri_file("udin.svg")
PT_ZENO = svg_uri_file("zeno.svg")
PT_YUI = svg_uri_file("yui.svg")
PT_ZETON = svg_uri_file("zeton.svg")


# ---------------------------------------------------------------------------
# LIBRARY GEAR: 9 item x 4 tingkat. Angka dari stickman_combat references/combat.md
# ("Gear bonuses"), aturan dari stickman_item references/rules.md dan tiers.md.
# Gambar: gear/gear-<tingkat>-<item>.png|gif, dibuat oleh gear/make_gifs.py dari
# komposisi Remotion GearBlogSheet (src/gearblog/ di proyek stickman-duel).
# RARE = PNG diam tanpa aura. EPIC, LEGENDARIS, GOD = GIF dengan aura per item.
# ---------------------------------------------------------------------------
import base64
GEAR_DIR = HERE / "gear"
# (id, label, HP per item pelindung, HP set 8 item, damage pedang pixel)
GEAR_TIERS = [
    ("rare", "RARE", 10, 80, 55),
    ("epic", "EPIC", 20, 160, 60),
    ("legendaris", "LEGENDARIS", 40, 320, 70),
    ("god", "GOD", 60, 480, 80),
]
GEAR_ITEMS = ["PEDANG", "PERISAI", "HELM", "ZIRAH", "BAHU", "SARUNG", "LUTUT", "BETIS", "BOT"]
GEAR_CSS = []
GEAR_HTML = []
for tid, tlabel, hp, hpset, dmg in GEAR_TIERS:
    ext, mime = ("png", "image/png") if tid == "rare" else ("gif", "image/gif")
    aura = "TANPA AURA" if tid == "rare" else "AURA"
    cards = []
    for it in GEAR_ITEMS:
        f = GEAR_DIR / ("gear-%s-%s.%s" % (tid, it.lower(), ext))
        GEAR_CSS.append(".g-%s-%s{background-image:url(data:%s;base64,%s)}" % (tid, it.lower(), mime, base64.b64encode(f.read_bytes()).decode()))
        val = "DMG %d" % dmg if it == "PEDANG" else "+%d HP" % hp
        cards.append("<div class='gcard'><div class='gimg g-%s-%s' title='%s %s'></div><div class='gn'>%s</div><div class='gv'>%s</div></div>"
                     % (tid, it.lower(), it, tlabel, it, val))
    GEAR_HTML.append("""  <div class='tier t-%s'>
    <div class='thead'><span class='tname'>%s</span><span class='taura'>%s</span></div>
    <div class='tdata'>Pelindung +%d HP per item<br/>Set 8 pelindung +%d HP<br/>Pedang %d damage</div>
    <div class='ggrid'>
      %s
    </div>
  </div>""" % (tid, tlabel, aura, hp, hpset, dmg, "\n      ".join(cards)))
GEAR_CSS = "\n".join(GEAR_CSS)
GEAR_HTML = "\n".join(GEAR_HTML)

# ---------------------------------------------------------------------------
# KARTU KARAKTER: kartu pratinjau dengan figur beranimasi (gerakan HOVER dari menu pilih karakter).
# GIF: karakter/kartu-<nama>.gif, dibuat oleh karakter/make_gifs.py dari komposisi Remotion
# CharBlogKaji / CharBlogUdin / CharBlogZeno / CharBlogYui / CharBlogZeton (src/charblog/ di proyek stickman-duel).
# Semua angka dari stickman_combat references/combat.md (HP dasar, damage dan kecepatan,
# pasif dan jurus Zeno); aturan gear dari stickman_item references/rules.md. Jangan mengarang angka.
# (id, nama, deskripsi, HP, [(label, isi), ...])
# ---------------------------------------------------------------------------
CHAR_DIR = HERE / "karakter"
CHARS = [
    ("kaji", "KAJI", "Stickman putih", 1000, [
        ("TINJU", "20 damage, lambat (0,9 detik per pukulan)"),
        ("PEDANG", "50 damage, normal (0,5 detik per tebasan)"),
        ("GEAR", "Bisa pakai gear"),
    ]),
    ("udin", "UDIN", "Stickman merah-oranye", 900, [
        ("TINJU", "30 damage, cepat (0,3 detik per pukulan)"),
        ("PEDANG", "50 damage, lambat (0,9 detik per tebasan)"),
        ("GEAR", "Bisa pakai gear"),
    ]),
    ("zeno", "ZENO", "Stickman hitam, aura api hitam", 1200, [
        ("TINJU API HITAM", "50 damage, lambat (0,9 detik per pukulan)"),
        ("PASIF: API HITAM", "Tiap 5 pukulan bersih, lawan terbakar 10 HP per detik selama 2 detik"),
        ("JURUS: SEMBURAN API", "300 damage, ancang-ancang 1 detik, jeda 10 detik"),
        ("GEAR", "Tidak bisa pakai gear"),
    ]),
    ("yui", "YUI", "Samurai perempuan, katana aura oranye", 950, [
        ("KIRIOROSHI", "60 damage (0,7 detik per tebasan)"),
        ("PASIF: TENANG", "Serangan pertama tiap ronde selalu bersih"),
        ("JURUS: NUKITSUKE", "200 damage, ancang-ancang 0,8 detik, jeda 10 detik"),
        ("ULTIMATE: TEBASAN KILAT", "300 damage, aba-aba 3 detik lalu menebas dari belakang lawan"),
        ("GEAR", "Tidak bisa pakai gear"),
    ]),
    ("zeton", "ZETON", "Stickman biru, lengan besar berotot", 1100, [
        ("TINJU BERAT", "45 damage, lambat (0,8 detik per pukulan), jangkauan panjang"),
        ("SAPUAN LENGAN", "60 damage (1,1 detik), jangkauan lebar"),
        ("BANTINGAN DUA TANGAN", "90 damage (1,6 detik), tidak bisa ditangkis, hanya bisa dihindari"),
        ("PASIF: OTOT BAJA", "Tangkisan terkuat: menahan 85% damage"),
        ("JURUS: HANTAMAN TANAH", "180 damage, ancang-ancang 1 detik, jeda 10 detik, gelombang tanah mendorong lawan"),
        ("GEAR", "Bisa pakai gear"),
    ]),
]
CHAR_CSS = []
CHAR_HTML = []
for cid, cname, cdesc, chp, cstats in CHARS:
    gif = (CHAR_DIR / ("kartu-%s.gif" % cid)).read_bytes()
    CHAR_CSS.append(".fig-%s{background-image:url(data:image/gif;base64,%s)}" % (cid, base64.b64encode(gif).decode()))
    rows = "\n".join("        <div class='st%s'><span class='k'>%s</span><span class='v'>%s</span></div>"
                     % (" no" if v.startswith("Tidak") else "", k, v) for k, v in cstats)
    CHAR_HTML.append("""    <div class='char %(id)s'>
      <div class='stage'><div class='fig fig-%(id)s' title='%(name)s'></div></div>
      <div class='head'>
        <div class='idrow'><div class='pt pt-%(id)s'></div><div class='nm'>%(name)s</div></div>
        <div class='ds'>%(desc)s</div>
        <div class='hp'><span>HP</span><span class='bar'><i style='width:100%%'></i></span><span class='num'>%(hp)d</span></div>
      </div>
      <div class='stats'>
%(rows)s
      </div>
    </div>""" % dict(id=cid, name=cname, desc=cdesc, hp=chp, rows=rows))
CHAR_CSS = "\n".join(CHAR_CSS)
CHAR_HTML = "\n".join(CHAR_HTML)

# ---------------------------------------------------------------------------
# PRE REGISTER (EDIT TIAP ADA ENTRI BARU): akun yang sudah komen nama karakter
# (Kaji/Udin/Zeno/Yui/Zeton) di Instagram atau YouTube sebelum pendaftaran dibuka.
# Aturan kanzo: satu akun satu entri; spam tidak dicatat.
# Sumber daftar: ~/workspace/goals/vs-online-stickman-tournament/hidden_files/pre-register.md
# Belum diputuskan apakah pre register otomatis jadi peserta: jangan tulis begitu.
# (platform, akun, karakter) ; platform: "YouTube" atau "Instagram" ; karakter: Kaji, Udin, Zeno, Yui, Zeton
# ---------------------------------------------------------------------------
import html
PRE_REGISTER = [
    ("YouTube", "@elpasha.r.b", "Zeno"),
]
_seen = set()
for _pf, _ac, _ch in PRE_REGISTER:
    assert _pf in ("YouTube", "Instagram"), _pf
    assert _ch in ("Kaji", "Udin", "Zeno", "Yui", "Zeton"), _ch
    assert (_pf, _ac.lower()) not in _seen, "satu akun satu entri: %s" % _ac
    _seen.add((_pf, _ac.lower()))
if PRE_REGISTER:
    PRE_ROWS = "\n".join(
        "        <tr><td>%d</td><td class='ac'>%s</td><td class='p-%s'>%s</td><td class='c-%s'>%s</td></tr>"
        % (i, html.escape(ac), "yt" if pf == "YouTube" else "ig", pf.upper(), ch.lower(), ch.upper())
        for i, (pf, ac, ch) in enumerate(PRE_REGISTER, 1))
else:
    PRE_ROWS = "        <tr><td class='empty' colspan='4'>Belum ada pre register</td></tr>"
PRE_HTML = """<div class='sec' id='pre-register'>
  <h2>PRE REGISTER</h2>
  <div class='panel'>
    <p style='margin:0 0 12px'>Pre register = akun yang sudah komen nama karakter (Kaji, Udin, Zeno, Yui, atau Zeton) sebelum pendaftaran dibuka.</p>
    <ul class='rules'>
      <li>Satu akun satu entri.</li>
    </ul>
    <p class='precount'>JUMLAH PRE REGISTER: <span class='gold'>%d</span></p>
  </div>
  <div class='panel pretbl'>
    <table class='tbl'>
      <thead><tr><th class='w-no'>NO</th><th>AKUN</th><th class='w-pf'>PLATFORM</th><th class='w-pf'>KARAKTER</th></tr></thead>
      <tbody>
%s
      </tbody>
    </table>
  </div>
</div>""" % (len(PRE_REGISTER), PRE_ROWS)

CSS = r"""
/* ===== Power X99 - tema turnamen duel stickman (pixel UI) ===== */
*{box-sizing:border-box}
html{-webkit-text-size-adjust:100%}
body{margin:0;background:#0c0d12;color:#e8ebf2;font-family:'Press Start 2P','Courier New',monospace;font-size:10px;line-height:1.9;-webkit-font-smoothing:none}
a{color:#7fd8ff;text-decoration:none}
a:hover{color:#ffd23f}
img{max-width:100%;height:auto}
.wrap{max-width:960px;margin:0 auto;padding:10px}
.frame{position:relative;border:3px solid;border-color:#8089a0 #4a5063 #4a5063 #8089a0;padding:14px 12px 18px}
.stud{position:absolute;width:9px;height:9px;background:#ffd23f}
.stud.a{left:-6px;top:-6px}.stud.b{right:-6px;top:-6px}.stud.c{left:-6px;bottom:-6px}.stud.d{right:-6px;bottom:-6px}

/* header */
.hd{text-align:center;padding:18px 0 6px}
.hd .brand{color:#7fd8ff;font-size:11px;letter-spacing:2px}
.hd .t1{margin:12px 0 0;font-size:24px;line-height:1.2;color:#fff;text-shadow:3px 3px 0 #2a6fd0}
.hd .streak{height:12px;margin:10px auto 8px;max-width:420px;background:#ff3b2e;border-top:3px solid #ffd23f;border-bottom:3px solid #a01d16}
.hd .t2{margin:0;font-size:38px;line-height:1.1;color:#ffb347;text-shadow:4px 4px 0 #7a1810}
.hd .t2 b{color:#fff;font-weight:normal}
.hd .sub{margin:14px 0 0;color:#8089a0;font-size:9px}
.nav{display:flex;gap:10px;justify-content:center;flex-wrap:wrap;margin:16px 0 4px}
.btn{display:inline-block;min-width:132px;padding:11px 10px 9px;background:#2a6fd0;color:#fff;border-top:3px solid #7fd8ff;border-left:6px solid #ffd23f;border-right:6px solid #ffd23f;text-align:center;font-size:10px}
.btn:hover{color:#fff;background:#3b82e6}
.btn.red{background:#c2331f;border-top-color:#ff8a6b}
.btn.red:hover{background:#dd4429}

/* sections */
.sec{margin-top:26px}
.sec h2{margin:0 0 12px;font-size:13px;font-weight:normal;color:#ffd23f;line-height:1.5}
.sec h2:before{content:'';display:inline-block;width:9px;height:9px;background:#ff3b2e;margin-right:9px}
.panel{background:#12151f;border:3px solid #4a5063;padding:14px 12px}
.muted{color:#8089a0}
.gold{color:#ffd23f}

/* status badge: ganti kelas st-belum / st-buka / st-jalan / st-selesai */
.status{display:block;text-align:center;padding:16px 8px 13px;font-size:12px;line-height:1.7;border:3px solid;background:#161a26}
.st-belum{color:#c9ced9;border-color:#8089a0}
.st-buka{color:#0c0d12;background:#58d66b;border-color:#b9f5c2}
.st-jalan{color:#0c0d12;background:#ffd23f;border-color:#fff1b0}
.st-selesai{color:#fff;background:#c2331f;border-color:#ff8a6b}
.status-note{margin:10px 0 0;text-align:center}

/* cara ikut */
.steps{list-style:none;margin:0;padding:0;counter-reset:s}
.steps li{position:relative;min-height:38px;padding:0 0 12px 38px;counter-increment:s}
.steps li:last-child{padding-bottom:0}
.steps li:before{content:counter(s);position:absolute;left:0;top:-3px;width:26px;height:26px;line-height:27px;text-align:center;background:#2a6fd0;color:#fff;border-top:3px solid #7fd8ff}
.code{display:inline-block;margin:6px 0 2px;padding:7px 8px 5px;background:#0c0d12;border:2px solid #ffd23f;color:#ffd23f;word-break:break-word}

/* karakter: kartu pratinjau (figur beranimasi, potret, nama, HP, data combat) */
.chars{display:grid;grid-template-columns:1fr;gap:12px}
.char{display:grid;grid-template-columns:144px minmax(0,1fr);grid-template-areas:'stage head' 'stats stats';gap:10px 12px;background:#12151f;border:3px solid #4a5063;padding:10px}
.char.kaji{border-color:#2a6fd0}.char.udin{border-color:#c2331f}.char.zeno{border-color:#6a4f96}.char.yui{border-color:#b85c1e}.char.zeton{border-color:#1f6fb8}
.stage{grid-area:stage;background:#262b3a;border-bottom:4px solid #343a4c}
.fig{width:144px;height:192px;margin:0 auto;background-size:144px 192px;background-repeat:no-repeat;image-rendering:pixelated;image-rendering:crisp-edges}
__CHAR_CSS__
.char .head{grid-area:head;min-width:0;align-self:center}
.idrow{display:flex;align-items:center;gap:10px}
.pt{flex:0 0 auto;width:48px;height:48px;background-size:100% 100%;background-repeat:no-repeat;image-rendering:pixelated;image-rendering:crisp-edges;border:3px solid #0c0d12;outline:2px solid #8089a0}
.pt-kaji{background-image:url("__PT_KAJI__")}
.pt-udin{background-image:url("__PT_UDIN__")}
.pt-zeno{background-image:url("__PT_ZENO__")}
.pt-yui{background-image:url("__PT_YUI__")}
.pt-zeton{background-image:url("__PT_ZETON__")}
.char .nm{font-size:15px;line-height:1.3;color:#fff}
.char.kaji .nm{color:#7fd8ff}.char.udin .nm{color:#ff8a6b}.char.zeno .nm{color:#c9a8ff}.char.yui .nm{color:#ffb03a}.char.zeton .nm{color:#7fc4ff}
.char .ds{margin:12px 0 10px;color:#c9ced9;font-size:9px}
.hp{display:flex;align-items:center;gap:6px;font-size:9px}
.hp .bar{flex:1 1 auto;height:14px;background:#0c0d12;border:2px solid #8089a0;padding:2px}
.hp .bar i{display:block;height:100%;background:#58d66b}
.hp .num{color:#ffd23f;min-width:4.2em;text-align:right}
.stats{grid-area:stats;border-top:2px solid #252a3a;padding-top:8px}
.st{padding:0 0 8px;font-size:9px}
.st:last-child{padding-bottom:0}
.st .k{display:block;color:#ffd23f;font-size:8px}
.st .v{display:block;color:#e8ebf2}
.st.no .v{color:#ff6b5a}
@media (max-width:359px){
  .char{grid-template-columns:1fr;grid-template-areas:'stage' 'head' 'stats'}
}

/* library gear */
.rules{list-style:none;margin:0;padding:0}
.rules li{position:relative;padding:0 0 10px 18px}
.rules li:last-child{padding-bottom:0}
.rules li:before{content:'';position:absolute;left:0;top:5px;width:8px;height:8px;background:#ffd23f}
.tier{margin-top:14px;border:3px solid #4a5063;background:#12151f}
.thead{display:flex;justify-content:space-between;align-items:center;gap:8px;padding:10px 10px 8px;color:#fff;font-size:12px;line-height:1.4}
.taura{font-size:8px;padding:5px 6px 3px;background:#0c0d12}
.tdata{padding:10px 10px 4px;color:#c9ced9;font-size:9px}
.ggrid{display:flex;flex-wrap:wrap;justify-content:center;gap:10px 6px;padding:10px 4px 12px;background:#0c0d12}
.gcard{width:88px;text-align:center}
.gimg{width:88px;height:88px;background-size:88px 88px;background-repeat:no-repeat;image-rendering:pixelated;image-rendering:crisp-edges}
.gn{margin-top:6px;font-size:8px;line-height:1.4;color:#e8ebf2}
.gv{font-size:8px;line-height:1.6;color:#ffd23f}
.t-rare{border-color:#2f6fd6}.t-rare .thead{background:#1f3f7a}.t-rare .taura{color:#8089a0}.t-rare .tname{color:#d6ecff}
.t-epic{border-color:#7a3fd0}.t-epic .thead{background:#3d1f73}.t-epic .taura{color:#b684ff}.t-epic .tname{color:#efdcff}
.t-legendaris{border-color:#e08a12}.t-legendaris .thead{background:#8a4a08}.t-legendaris .taura{color:#ffc83a}.t-legendaris .tname{color:#fff3b8}
.t-god{border-color:#d81e2c}.t-god .thead{background:#7a0c18}.t-god .taura{color:#ff6a5a}.t-god .tname{color:#ffffff}
__GEAR_CSS__

/* tabel peserta */
.tbl{width:100%;border-collapse:collapse;font-size:9px}
.tbl th{background:#2a6fd0;color:#fff;font-weight:normal;text-align:left;padding:9px 6px 7px;border-top:3px solid #7fd8ff}
.tbl td{padding:9px 6px 7px;border-bottom:2px solid #252a3a;word-break:break-word}
.tbl td.empty{text-align:center;color:#8089a0;padding:22px 6px}
.s-ok{color:#58d66b}.s-out{color:#ff6b5a}
.c-kaji{color:#7fd8ff}.c-udin{color:#ff8a6b}.c-zeno{color:#c9a8ff}.c-yui{color:#ffb03a}.c-zeton{color:#7fc4ff}

/* pre register */
.precount{margin:14px 0 0;color:#fff}
.panel.pretbl{padding:0;margin-top:10px}
.p-yt{color:#ff8a6b}.p-ig{color:#ff9ad5}
.pretbl .tbl th,.pretbl .tbl td{white-space:nowrap}
.pretbl .tbl td.ac{white-space:normal}
.pretbl .w-no,.pretbl .w-pf{width:1%}

/* bagan / hasil */
.empty-box{text-align:center;color:#8089a0;padding:22px 8px}
.match{display:flex;flex-wrap:wrap;align-items:center;gap:6px 10px;padding:10px 0;border-bottom:2px solid #252a3a}
.match:last-child{border-bottom:0}
.match .rd{flex:1 1 100%;color:#ffd23f;font-size:9px}
.match .win{color:#58d66b}.match .lose{color:#8089a0;text-decoration:line-through}
.match .vs{color:#ff3b2e}

/* kabar (postingan Blogger) dan halaman */
.blogsec .post,.blogsec .post-outer{margin:0 0 18px}
.blogsec h3.post-title,.blogsec .post-title{margin:0 0 8px;font-size:12px;font-weight:normal;line-height:1.6;color:#fff}
.blogsec .post-title a{color:#fff}
.blogsec .date-header{margin:0 0 6px;font-size:9px;font-weight:normal;color:#8089a0}
.blogsec .post-body{font-family:'Courier New',monospace;font-size:15px;line-height:1.6;color:#e8ebf2;word-wrap:break-word}
.blogsec .post-footer,.blogsec .blog-feeds,.blogsec .feed-links{display:none}
.blogsec .blog-pager{margin:12px 0 0;text-align:center;font-size:9px}
.blogsec .blog-pager a{display:inline-block;margin:4px;padding:8px 8px 6px;border:2px solid #4a5063}
.blogsec .status-msg-wrap,.blogsec .status-msg-body,.blogsec .status-msg-border{color:#8089a0;background:transparent;border:0;text-align:center;position:static;width:auto;opacity:1}
.blogsec .comments{margin-top:18px;font-family:'Courier New',monospace;font-size:14px}
.blogsec .widget{margin:0}
.blogsec .widget:not(.Blog){display:none!important}
.blogsec .status-msg-hidden,.blogsec .feed-links,.blogsec .blog-feeds{display:none!important}
.back{display:block;margin:0 0 14px}

/* footer */
.ft{margin:26px 0 8px;text-align:center;color:#8089a0;font-size:9px}
.ft span{color:#7fd8ff}

@media (min-width:720px){
  body{font-size:11px}
  .wrap{padding:24px}
  .frame{padding:26px 30px 30px}
  .hd .t1{font-size:40px}.hd .t2{font-size:64px}.hd .streak{height:16px;max-width:640px}
  .hd .brand{font-size:13px}.hd .sub{font-size:11px}
  .btn{min-width:190px;font-size:12px;padding:14px 12px 12px}
  .sec h2{font-size:16px}
  .status{font-size:16px;padding:22px 10px 19px}
  .chars{grid-template-columns:repeat(5,1fr)}
  .chars{align-items:start}
  .char{grid-template-columns:1fr;grid-template-areas:'stage' 'head' 'stats';padding:14px 12px}
  .pt{width:56px;height:56px}
  .char .nm{font-size:18px}.char .ds{font-size:10px}
  .hp{font-size:10px}
  .st{font-size:10px}.st .k{font-size:9px}
  .tbl{font-size:11px}.tbl th,.tbl td{padding:12px 10px 10px}
  .pretbl .w-no{width:11%}.pretbl .w-pf{width:27%}
  .panel{padding:20px}
  .thead{font-size:15px;padding:14px 14px 11px}.taura{font-size:10px}
  .tdata{font-size:10px;padding:12px 14px 4px}
  .ggrid{padding:14px 0 16px}
  .gn,.gv{font-size:9px}
}
""".replace("__PT_KAJI__", PT_KAJI).replace("__PT_UDIN__", PT_UDIN).replace("__PT_ZENO__", PT_ZENO).replace("__PT_YUI__", PT_YUI).replace("__PT_ZETON__", PT_ZETON).replace("__GEAR_CSS__", GEAR_CSS).replace("__CHAR_CSS__", CHAR_CSS)

# ---------------------------------------------------------------------------
# HOME: isi halaman depan. XHTML rapi (tag ditutup, & ditulis &amp;, < ditulis &lt;).
# Komentar tidak boleh berisi dua tanda hubung berurutan.
# ---------------------------------------------------------------------------
HOME = r"""
<!-- ============ STATUS TURNAMEN (EDIT) ============
     Ganti kelas dan teks di bawah. Pilihan:
       st-belum   : PENDAFTARAN BELUM DIBUKA
       st-buka    : PENDAFTARAN DIBUKA
       st-jalan   : TURNAMEN BERLANGSUNG
       st-selesai : TURNAMEN SELESAI
     ================================================ -->
<div class='sec' id='status'>
  <h2>STATUS TURNAMEN</h2>
  <div class='status st-belum'>PENDAFTARAN BELUM DIBUKA</div>
  <p class='status-note muted'>Pantau Instagram @pow.erx99 untuk kabar pembukaan.</p>
</div>

<!-- ============ CARA IKUT ============ -->
<div class='sec' id='cara-ikut'>
  <h2>CARA IKUT</h2>
  <div class='panel'>
    <ol class='steps'>
      <li>Buka postingan Instagram <a href='https://www.instagram.com/pow.erx99/'>@pow.erx99</a> atau video <a href='https://www.youtube.com/@pow.erx99'>YouTube Power X99</a>.</li>
      <li>Tulis di kolom komentar:<br/><span class='code'>join duel &lt;nama karakter&gt;</span><br/><span class='muted'>Contoh: join duel Zeno</span></li>
      <li>Pilih satu karakter: Kaji, Udin, Zeno, Yui, atau Zeton.</li>
      <li>Tonton video duel lengkap di <a href='https://www.youtube.com/@pow.erx99'>YouTube</a>. Yang lolos ke babak berikutnya diumumkan di Instagram.</li>
    </ol>
    <p class='muted' style='margin:14px 0 0'>Pendaftaran lewat komentar Instagram atau YouTube.</p>
  </div>
</div>

<!-- ============ KARAKTER: kartu pratinjau ============
     Dibuat otomatis dari CHARS di atas (angka dari data combat). GIF di folder karakter/.
     Ubah data di sana, jangan di sini. Bar HP sama panjang untuk kelimanya, seperti di game. -->
<div class='sec' id='karakter'>
  <h2>KARAKTER</h2>
  <div class='chars'>
__CHAR_HTML__
  </div>
</div>

<!-- ============ LIBRARY GEAR ============
     Dibuat otomatis dari GEAR_TIERS dan GEAR_ITEMS di atas (angka dari data combat).
     Gambar di folder gear/. Ubah data di sana, jangan di sini. -->
<div class='sec' id='gear'>
  <h2>LIBRARY GEAR</h2>
  <div class='panel'>
    <p style='margin:0 0 12px'>9 item x 4 tingkat = 36 gear duel stickman.</p>
    <ul class='rules'>
      <li>Gear hanya bisa dipakai Kaji, Udin, dan Zeton. Zeno dan Yui tidak bisa memakai gear.</li>
      <li>Tingkat boleh dicampur. Tiap item dihitung sesuai tingkatnya sendiri.</li>
      <li>8 item pelindung menambah HP. Pedang menambah damage.</li>
      <li>RARE tanpa aura. EPIC, LEGENDARIS, dan GOD punya aura.</li>
    </ul>
  </div>
__GEAR_HTML__
</div>

<!-- ============ PRE REGISTER ============
     Dibuat otomatis dari PRE_REGISTER di atas. Tambah entri di sana, jangan di sini. -->
__PRE_HTML__

<!-- ============ PESERTA (EDIT TIAP BABAK) ============
     Hapus baris "Belum ada peserta" lalu tambah satu baris per peserta.
     Contoh baris (salin, ganti isinya):
       <tr><td>1</td><td>@namaakun</td><td class='c-kaji'>KAJI</td><td class='s-ok'>BERTAHAN</td></tr>
       <tr><td>2</td><td>@namaakun</td><td class='c-zeno'>ZENO</td><td class='s-out'>GUGUR</td></tr>
     Kelas karakter: c-kaji, c-udin, c-zeno, c-yui, c-zeton. Kelas status: s-ok (BERTAHAN), s-out (GUGUR).
     =================================================== -->
<div class='sec' id='peserta'>
  <h2>PESERTA</h2>
  <div class='panel' style='padding:0'>
    <table class='tbl'>
      <thead><tr><th style='width:14%'>NO</th><th>NAMA AKUN</th><th style='width:24%'>KARAKTER</th><th style='width:26%'>STATUS</th></tr></thead>
      <tbody>
        <tr><td class='empty' colspan='4'>Belum ada peserta</td></tr>
      </tbody>
    </table>
  </div>
</div>

<!-- ============ BAGAN / HASIL TERBARU (EDIT TIAP BABAK) ============
     Ganti kotak "empty-box" dengan baris hasil. Contoh satu hasil (salin, ganti isinya):
       <div class='match'><span class='rd'>NAMA BABAK</span><span class='win'>@pemenang (KAJI)</span><span class='vs'>VS</span><span class='lose'>@kalah (UDIN)</span></div>
     ================================================================ -->
<div class='sec' id='bagan'>
  <h2>BAGAN / HASIL TERBARU</h2>
  <div class='panel'>
    <div class='empty-box'>Bagan muncul setelah pendaftaran ditutup</div>
  </div>
</div>
"""

HOME = HOME.replace("__GEAR_HTML__", GEAR_HTML).replace("__CHAR_HTML__", CHAR_HTML).replace("__PRE_HTML__", PRE_HTML)

HEADER = r"""
<div class='hd'>
  <div class='brand'>POWER X99</div>
  <h1 class='t1'>STICKMAN</h1>
  <div class='streak'></div>
  <p class='t2'>DUEL</p>
  <p class='sub'>Turnamen VS Online duel stickman</p>
  <div class='nav'>
    <a class='btn red' href='https://www.youtube.com/@pow.erx99'>YOUTUBE</a>
    <a class='btn' href='https://www.instagram.com/pow.erx99/'>INSTAGRAM</a>
  </div>
</div>
"""

FOOTER = ("<div class='ft'>Dibuat oleh <span>Power X99</span><br/>"
          "Gerakan karakter memakai data CMU Graphics Lab Motion Capture Database (mocap.cs.cmu.edu).</div>")

# ---------------------------------------------------------------------------
# KABAR (EDIT): catatan statis, terbaru di atas. (tanggal, judul, isi HTML)
# ---------------------------------------------------------------------------
KABAR = [
    ("14 Des 2026", "WEBSITE PINDAH KE GITHUB",
     "Website turnamen sekarang di <a href='https://powerx99.github.io/stickman-duel/'>powerx99.github.io/stickman-duel</a>. "
     "Alamat blog lama tidak dipakai lagi."),
    ("14 Des 2026", "GAME BISA UPDATE DARI DALAM GAME",
     "Stickman Duel versi Android sekarang bisa cek dan pasang update sendiri dari dalam game. "
     "Download APK terbarunya di bagian DOWNLOAD GAME di atas."),
    ("13 Des 2026", "ZETON, KARAKTER KELIMA",
     "Stickman biru berlengan besar. HP 1100, jurus Hantaman Tanah, dan bisa memakai gear. "
     "Kartu karakternya sudah ada di halaman ini, dan \"join duel Zeton\" sekarang tercatat sebagai pre register."),
]
KABAR_HTML = "<div class='sec' id='kabar'>\n  <h2>KABAR</h2>\n  <div class='panel'>\n" + "\n".join(
    "    <div class='kabar'><div class='kdate'>%s</div><div class='ktitle'>%s</div><p>%s</p></div>" % (d, t, b)
    for d, t, b in KABAR) + "\n  </div>\n</div>"

DOWNLOAD_HTML = """
<div class='sec' id='download'>
  <h2>DOWNLOAD GAME</h2>
  <div class='panel dl'>
    <p style='margin:0 0 12px'>Main Stickman Duel di HP Android. Versi terbaru: <span class='gold' id='game-version'>...</span></p>
    <a class='btn green' id='game-download' href='https://github.com/powerx99/stickman-duel/releases/latest'>DOWNLOAD APK</a>
    <p class='muted' style='margin:12px 0 0'>HP akan minta izin pasang dari sumber tidak dikenal sekali, itu normal karena game ini belum di Play Store. Versi berikutnya bisa update sendiri dari dalam game.</p>
  </div>
</div>
"""
HOME = HOME.replace("<!-- ============ CARA IKUT ============ -->",
                    DOWNLOAD_HTML + "\n<!-- ============ CARA IKUT ============ -->")

CSS += """
/* download + kabar (GitHub Pages) */
.btn.green{background:#1f7a3d;border-top-color:#58d66b}
.btn.green:hover{background:#27984d}
.dl{text-align:center}
.kabar{padding:10px 0;border-bottom:2px solid #252a3a}
.kabar:last-child{border-bottom:0}
.kdate{color:#8089a0;font-size:8px}
.ktitle{color:#fff;font-size:11px;margin:6px 0}
.kabar p{margin:0;color:#c9ced9}
"""

INDEX = """<!DOCTYPE html>
<html lang='id'><head><meta charset='utf-8'/>
<meta content='width=device-width, initial-scale=1' name='viewport'/>
<title>Stickman Duel - Power X99</title>
<meta name='description' content='Turnamen VS Online duel stickman gaya pixel oleh Power X99. Download game Android, lihat karakter, library gear, dan daftar peserta.'/>
<link rel='icon' href='icon.svg' type='image/svg+xml'/>
<link href='https://fonts.googleapis.com' rel='preconnect'/>
<link href='https://fonts.googleapis.com/css2?family=Press+Start+2P&amp;display=swap' rel='stylesheet'/>
<style>%(css)s</style></head>
<body><div class='wrap'><div class='frame'>
<span class='stud a'></span><span class='stud b'></span><span class='stud c'></span><span class='stud d'></span>
%(header)s
%(home)s
%(kabar)s
%(footer)s
</div></div>
<script>
fetch('https://raw.githubusercontent.com/powerx99/stickman-duel/main/update.json')
  .then(function(r){return r.json();})
  .then(function(m){
    document.getElementById('game-version').textContent = 'v' + m.version;
    document.getElementById('game-download').href = m.apk_url;
  })
  .catch(function(){ document.getElementById('game-version').textContent = 'terbaru'; });
</script>
</body></html>
""" % dict(css=CSS, header=HEADER, home=HOME, kabar=KABAR_HTML, footer=FOOTER)

out = ROOT / "docs" / "index.html"
out.parent.mkdir(exist_ok=True)
out.write_text(INDEX, encoding="utf-8")
print("ok", len(INDEX), "bytes ->", out)
