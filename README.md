# Stickman Duel (Godot)

Game duel stickman gaya pixel oleh **Power X99**, dibangun di Godot 4.8.

Website turnamen: https://powerx99.github.io/stickman-duel/
(sumbernya di `website/`, hasil build di `docs/`, diterbitkan GitHub Pages).

## Download (Android)

Ambil APK terbaru dari halaman
[Releases](https://github.com/powerx99/stickman-duel/releases), pasang di
HP Android, main. HP akan minta izin pasang dari sumber tidak dikenal
sekali, itu normal karena game ini belum di Play Store. Kalau sudah punya
versi sebelumnya, game bisa update sendiri dari dalam game (tombol
**CEK UPDATE**).

Download the latest APK from the
[Releases](https://github.com/powerx99/stickman-duel/releases) page and
install it on your Android phone. If you already have an earlier version,
the game can update itself in-game.

## Rilis otomatis

Setiap push ke `main`, GitHub Actions (`.github/workflows/build.yml`)
build, menjalankan tes, mengekspor APK Android, dan menerbitkan rilis
kalau versinya naik. Versi tinggal di satu file, `version.txt`. Cara
rilis versi baru: naikkan `version` + `version_code` + `notes` di
`version.txt`, jalankan `python3 tools/release_version.py apply`, commit,
push ke `main`. Rilis `v<versi>` terbit sendiri dan `update.json` (yang
dibaca cek update di dalam game) diperbarui paling akhir oleh workflow.

Catatan pengembangan di bawah ini adalah riwayat pembangunan game-nya.
Tahap pertama (2026-12-13): **kontroler karakter** — Kaji di arena gelap.
Tahap kedua (2026-12-13): **paket VFX pertama** — hit flash, impact, shockwave
(gaya efek sekali main StykAnimate, dibuat ulang native di Godot).
Tahap keempat (2026-12-13): **musik latar** — phonk bass boosted dari chat
Music (demo online ACE Music, salinan bass-boosted), diputar berulang dari
awal scene di `audio/musik-latar-phonk.mp3`, volume -8 dB (pilihan Muse,
supaya di bawah suara pertarungan nanti), tombol **M** untuk mati/nyala.
Tahap ketiga (2026-12-13): **jalan motion-capture** — jalan prosedural diganti
clip walk CMU dari library gerakan stickman kita, seperti orang sungguhan
berjalan (tumit/jari kaki, ayunan tangan berlawanan, bob badan).
Tahap keempat (2026-12-13, permintaan kanzo "semua animasi jalan, berdiri,
lompat ambil dari data stickman yang jalan di kota"): **berdiri dan lompat
juga motion-capture** dari library yang sama — idle CMU 77_02 (104 frame
loop, berdiri santai bergoyang halus, dimainkan real time) dan lompat di
tempat CMU 16_01 (66 frame; fase udara disinkronkan ke lengkung fisika
lewat kecepatan vertikal, jadi puncak clip ketemu puncak lompatan dan kaki
clip menyentuh tanah saat badan mendarat, lalu pose serap/recover mendarat
dimainkan real time). Semua pose blend beberapa frame di antara keadaan.
Tahap kelima (2026-12-13, kanzo: jongkok prosedural "aneh", lalu memilih
"Pasang jongkok dalam"): **jongkok juga motion-capture** — clip crouch
CMU 77_09 (25 frame loop @30fps, jongkok dalam ditahan, subjek/yaw sama
dengan idle jadi blend dari berdiri mulus), dimainkan real time. Sekarang
berdiri/jalan/lompat/jongkok semuanya dari data mocap.

## Cara menjalankan

Godot terpasang di `~/workspace/tools/godot/Godot_v4.8-stable_linux.x86_64`.

```sh
~/workspace/tools/godot/Godot_v4.8-stable_linux.x86_64 --path ~/workspace/godot/stickman-duel
```

Tes otomatis (tanpa layar):

```sh
~/workspace/tools/godot/Godot_v4.8-stable_linux.x86_64 --headless \
  --path ~/workspace/godot/stickman-duel res://tests/test_controller.tscn
~/workspace/tools/godot/Godot_v4.8-stable_linux.x86_64 --headless \
  --path ~/workspace/godot/stickman-duel res://tests/test_vfx.tscn
~/workspace/tools/godot/Godot_v4.8-stable_linux.x86_64 --headless \
  --path ~/workspace/godot/stickman-duel res://tests/test_walk.tscn
~/workspace/tools/godot/Godot_v4.8-stable_linux.x86_64 --headless \
  --path ~/workspace/godot/stickman-duel res://tests/test_idle_jump.tscn
~/workspace/tools/godot/Godot_v4.8-stable_linux.x86_64 --headless \
  --path ~/workspace/godot/stickman-duel res://tests/test_music.tscn
~/workspace/tools/godot/Godot_v4.8-stable_linux.x86_64 --headless \
  --path ~/workspace/godot/stickman-duel res://tests/test_touch.tscn
~/workspace/tools/godot/Godot_v4.8-stable_linux.x86_64 --headless \
  --path ~/workspace/godot/stickman-duel res://tests/test_update.tscn
~/workspace/tools/godot/Godot_v4.8-stable_linux.x86_64 --headless \
  --path ~/workspace/godot/stickman-duel res://tests/test_menu.tscn
~/workspace/tools/godot/Godot_v4.8-stable_linux.x86_64 --headless \
  --path ~/workspace/godot/stickman-duel res://tests/test_match_setup.tscn
~/workspace/tools/godot/Godot_v4.8-stable_linux.x86_64 --headless \
  --path ~/workspace/godot/stickman-duel res://tests/test_combat.tscn
```

## Kontrol

Game membuka di **menu utama** (START, VS ONLINE, SETTING, ABOUT).
Sentuh/klik tombolnya, atau panah/WASD + Enter/Spasi; Esc/KEMBALI
mundur selangkah di semua layar. START masuk alur pertandingan:
**PILIH PETARUNG** (P1 lalu COM; Kaji, Udin, Zeton, Acak, Zeno,
Yui) -> **PILIH LATAR** (Arena Gelap, Desa Jepang, Kota China, Kota
Senja; musik pratinjau berganti mengikuti latar) -> **ATUR
PERTANDINGAN** (waktu ronde 30/60/90 detik, jumlah ronde 1/3/5;
bawaan 60 detik/3 ronde) -> arena dengan HUD nama/HP/timer/ronde.
Di arena sekarang ada **kombat sungguhan** (v0.6): tombol serangan
berbeda per karakter dengan nama + damage, **semua skill punya
cooldown** yang tampil di tombol (menggelap, isian refill, angka
hitung mundur), tombol TANGKIS (tahan) dan HINDAR, lawan COM
bertarung dengan AI sederhana, HP berkurang, K.O. lanjut ronde,
dan layar pemenang menampilkan nama karakter lalu WINNER. Menu
gear belum dipilih di versi ini. Pilihan petarung/latar/aturan
terakhir diingat game.
Tombol sentuh **MENU** atau **Esc** kembali ke menu utama. VS ONLINE
belum bisa dimainkan (panel "SEGERA HADIR" + alamat website
turnamen). SETTING mengatur musik nyala/mati, volume musik, waktu
ronde, dan jumlah ronde, tersimpan otomatis di HP.

Di arena:

- **A/D atau panah kiri/kanan** — jalan
- **W / panah atas** — lompat
- **S / panah bawah** — jongkok (tidak bisa jalan saat jongkok)
- **J/K/L/U/I** — serangan 1-5 sesuai urutan tombol karakter terpilih
- **H / Shift (tahan)** — tangkis; **Spasi** — hindar
- Tombol sentuh di layar: `<` `>` kiri bawah; kanan grid serangan
  per karakter (nama + damage + cooldown), `TANGKIS` (tahan),
  `HINDAR`, `JONGKOK`, `LOMPAT` (bisa juga diklik mouse).
  Tombol demo VFX lama (FLASH/IMPACT/SHOCK/HEAVY) sudah dihapus.
- **M** — musik latar mati/nyala (sama dengan SETTING di menu)
- **Esc / tombol MENU** — kembali ke menu utama

## Isi proyek

- `scenes/main.tscn` — scene utama (pohon node dibangun dari kode)
- `scripts/main.gd` — keadaan menu/arena, pertandingan (ronde +
  timer), musik per latar, pengaturan/pilihan tersimpan, input,
  arena, lantai/dinding, tombol sentuh, bayangan
- `scripts/main_menu.gd` — menu gaya layar awal v2 digambar dari
  kode: menu utama (START, VS ONLINE, SETTING, ABOUT), PILIH
  PETARUNG P1/COM dengan pratinjau figur mocap, PILIH LATAR dengan
  pratinjau besar, ATUR PERTANDINGAN, panel VS ONLINE/SETTING/ABOUT
- `scripts/characters.gd` — data petarung (urutan roster v6, HP
  combat sheet, warna/ciri khas, undi ACAK)
- `scripts/stage_art.gd` — gambar empat latar mode normal (arena
  gelap, desa Jepang, kota China, kota senja) untuk arena +
  pratinjau menu; `scripts/stage.gd` menggambarnya layar penuh
- `scripts/combat.gd` — data kombat per karakter dari combat
  sheet (damage/waktu/jangkauan/tangkis/hindar) + cooldown semua
  skill (dasar = waktu serangan; khusus tambahan dari akhir
  serangan, nilai Muse kecuali jurus 10 detik resmi)
- `scripts/combat_fx.gd` — efek kombat gaya promosi (v0.9):
  jejak bilah, popup damage, pixel burst, ghost afterimage,
  api hitam, gelombang/retakan tanah, charge jurus, flash layar
- `audio/combat/` — suara ayunan/pukulan/tangkis/K.O. dari proyek
  SFX stickman, volume mengikuti SETTING
- `scripts/match_hud.gd` — HUD pertandingan: nama P1/COM, bar HP
  sama panjang (angka di dalam bar), timer, pip kemenangan,
  banner K.O./WAKTU HABIS, layar nama pemenang + WINNER
- `scripts/player.gd` — kontroler petarung P1 (CharacterBody2D)
- `scripts/figure.gd` — gambar petarung terpilih (warna/ciri khas
  tiap karakter: lengan besar Zeton, aura+mata merah Zeno, rambut/
  kimono/katana Yui) + pose: berdiri/jalan/lompat/jongkok
  dari clip mocap (fase jalan mengikuti jarak tanah supaya kaki tertanam
  tidak meluncur, fase lompat mengikuti kecepatan vertikal)
- `scripts/mocap_clip.gd` — pemutar clip mocap (interpolasi + renorm tulang,
  sama seperti `samplePose` di library Remotion)
- `data/walk_clip.json` — clip walk (CMU 16_15, 34 frame loop @30fps)
- `data/idle_clip.json` — clip idle/berdiri (CMU 77_02, 104 frame loop)
- `data/jump_clip.json` — clip lompat di tempat (CMU 16_01, 66 frame)
- `data/crouch_clip.json` — clip jongkok dalam (CMU 77_09, 25 frame loop)
  semuanya diekspor dari `src/motion/clips.json` library Remotion
- `tools/export_walk_clip.py` — ekspor clip dari library ke `data/`;
  clip lain (idle, run, dst.) bisa menyusul lewat jalur yang sama:
  `python3 tools/export_walk_clip.py idle` lalu muat dengan `mocap_clip.gd`
- `scripts/stage.gd` — latar arena gelap
- `scripts/vfx.gd` — efek sekali main reusable: `VFX.hit_flash/impact/shockwave`
  (posisi, arah, warna, intensitas; menghapus diri sendiri)
- `tests/test_vfx.gd` — tes spawn/bersih VFX + flash figur
- `tools/capture_vfx.gd` — demo terjadwal VFX untuk screenshot/video
- `tests/test_controller.gd` — tes input otomatis dengan angka
- `tests/test_walk.gd` — tes blend jalan mocap, fase vs jarak, slide kaki
- `tests/test_idle_jump.gd` — tes idle mocap real time + sinkron lompat + jongkok mocap
- `tools/capture_idle_jump.gd` — demo v4 (berdiri mocap, lompat mocap)
- `tools/capture_crouch.gd` — demo v5 (jongkok mocap, screenshot jongkok)
- `audio/musik-latar-phonk.mp3` — musik menu/arena gelap/kota senja
  (phonk bass boosted), `audio/musik-desa-jepang.mp3` — phonk melodi
  Jepang, `audio/musik-kota-china.mp3` — hip hop melodi China
  (pemetaan musik kanzo 2026-12-13; semua loop lewat pengaturan
  impor); pemutarnya di `scripts/main.gd` (`set_music_track`)
- `audio/ui/ui-gerak.wav`, `audio/ui/ui-pilih.wav` — suara chip menu
  dari proyek UI stickman, volume mengikuti SETTING
- `tests/test_music.gd` — tes musik termuat, loop, main dari awal, toggle M
- `tools/capture.gd` — demo terjadwal untuk screenshot/video
- `tools/capture_walk.gd` — demo jalan mocap (screenshot per fase langkah)

Belum ada: menu gear, VS ONLINE yang bisa dimainkan di game,
dialog sebelum duel.

## Kontroler Android + APK (2026-12-14)

- `scripts/touch_controls.gd` — kontroler sentuh multi-touch: ◀ ▶ besar
  kiri bawah (tahan, bisa geser antar tombol), LOMPAT besar + JONGKOK
  kanan bawah, tombol MUSIK kiri atas, baris VFX demo kanan atas.
  Tiap jari dilacak sendiri, jadi tahan arah + ketuk LOMPAT bersamaan
  jalan. Mouse juga bisa untuk tes di desktop. Keyboard tetap jalan.
- `tests/test_touch.gd` — tes multi-touch sintetis; `tools/capture_touch.gd`
  — demo kontroler Android.
- APK debug arm64: `~/workspace/your_files/stickman-duel-android.apk`
  (preset "Android" di `export_presets.cfg`, paket
  com.powerx99.stickmanduel, minSdk 24). Ekspor ulang:
  `godot --headless --path . --export-debug "Android" <path.apk>`.
  Toolchain di `~/workspace/tools/` (jdk17, android-sdk build-tools
  36.1.0 + platform android-36); template ekspor 4.8 di
  `~/.local/share/godot/export_templates/4.8.stable/` (android saja).

## Cek update di dalam game (2026-12-14, kanzo: "Buatkan cek update di dalam game")

- `scripts/update_checker.gd` — saat game mulai (dan tombol **CEK UPDATE**
  kiri atas, di bawah MUSIK; label versi di bawahnya) game mengambil
  manifest JSON kecil dari konstanta `MANIFEST_URL`. Kalau `version_code`
  manifest lebih besar dari versi terpasang, muncul popup
  "UPDATE TERSEDIA / Versi X (sekarang vY)" + catatan rilis + tombol
  **UPDATE** / **NANTI**. UPDATE mengunduh APK (bar kemajuan %) ke
  `user://stickman-duel-update.apk`, lalu memicu pemasangan Android.
  Android **selalu** minta konfirmasi pasang dari pengguna di luar Play
  Store (dan sekali izin "pasang aplikasi tidak dikenal" untuk game ini);
  itu ditulis juga di popup. Semua kegagalan (offline, manifest rusak,
  unduhan gagal) gagal tenang dalam Bahasa Indonesia, tidak menghalangi
  permainan; cek otomatis yang gagal tidak menampilkan apa-apa.
- **Hosting: GitHub** (dipilih kanzo 2026-12-14, "Pakai GitHub").
  Repo publik https://github.com/powerx99/stickman-duel (branch `main`).
  `MANIFEST_URL` =
  `https://raw.githubusercontent.com/powerx99/stickman-duel/main/update.json`
  (file `update.json` di akar repo, di-commit ke `main`). APK tiap rilis
  diunggah sebagai aset GitHub Release, URL unduh langsung bentuknya
  `https://github.com/powerx99/stickman-duel/releases/download/v<versi>/stickman-duel-android-v<versi>.apk`.
  Manifest di akar proyek: `{"version", "version_code", "apk_url",
  "notes"}` — URL manifest dan `apk_url` menunjuk langsung ke file
  mentah (JSON/APK), bukan halaman web.
- Versi sekarang **0.7 / versionCode 7** (v0.6/code 6 tombol kombat;
v0.5/code 5 menu
dioptimalkan: pilih petarung/latar/atur waktu+ronde; v0.4/code 4
menu utama;
  v0.3/code 3 update lewat
  GitHub; v0.2/code 2 cek update tapi
  URL placeholder; APK pertama 1.0/code 1;
  konstanta `VERSION`/`VERSION_CODE` di `update_checker.gd` harus selalu
  sama dengan `version/name`/`version/code` di `export_presets.cfg` dan
  `config/version` di `project.godot`). Izin Android ditambah:
  `INTERNET` + `REQUEST_INSTALL_PACKAGES`.
- `tests/test_update.gd` + `tests/fixtures_update/` — tes lokal HTTP:
  versi lama mendeteksi update, unduhan cocok ukuran+MD5, sudah terbaru
  tanpa popup, manifest rusak dan offline gagal tenang.
  `tools/capture_update.gd` — screenshot popup contoh.

### Cara rilis versi baru (GitHub)

Otomatis sejak 2026-12-14 (kanzo memilih source publik seperti
NEKOSTAGE; workflow `.github/workflows/build.yml`):

1. Naikkan `version`, `version_code` (harus selalu naik), dan `notes`
   di `version.txt` — satu-satunya sumber versi.
2. Jalankan `python3 tools/release_version.py apply` (menyinkronkan
   `project.godot`, `export_presets.cfg`, `scripts/update_checker.gd`).
3. Commit dan push ke `main`. GitHub Actions build, menjalankan semua
   tes, mengekspor APK, memverifikasi versi + tanda tangan APK, lalu —
   hanya kalau tag `v<versi>` belum ada — menerbitkan GitHub Release
   dengan aset `stickman-duel-android-v<versi>.apk` dan memperbarui
   `update.json` paling akhir (commit `[skip ci]`).
4. Selesai: pemain membuka game, popup update muncul, tap UPDATE,
   konfirmasi pasang Android sekali.

Kunci tanda tangan APK (yang sama sejak v0.3, supaya update menimpa
versi lama tanpa menghapus data) disimpan sebagai secret GitHub Actions
`ANDROID_KEYSTORE_B64` + `ANDROID_KEYSTORE_PASSWORD`, tidak pernah masuk
repo (`.gitignore` menolak `*.keystore`). Push tanpa menaikkan versi
hanya build + tes, rilis lama tidak ditimpa.

## Menu utama (2026-12-14, kanzo: "Buat menu utama dulu", v0.4)

- Game sekarang membuka di menu utama mengikuti layar awal v2 UI
  Stickman: START, VS ONLINE, SETTING, ABOUT, gaya pixel di isian
  gelap, bingkai berkancing emas, lambang pedang bersilang, judul
  STICKMAN/DUEL, footer POWER X99 + versi. Digambar dari kode di
  `scripts/main_menu.gd` (font bawaan Godot).
- START masuk arena Kaji yang sama; tombol sentuh MENU / Esc kembali.
  Musik dan cek update jalan terus di menu dan arena.
- VS ONLINE belum bisa dimainkan: panel "SEGERA HADIR" mengarahkan ke
  website turnamen. SETTING: musik nyala/mati + volume 0-10 (bawaan
  6 = -8 dB), tersimpan di `user://settings.cfg`, tombol M konsisten.
  ABOUT: DUEL STICKMAN, POWER X99, versi, ringkasan kontrol.
  Kata-kata panel selain "DUEL STICKMAN" pilihan Muse.
- `tests/test_menu.gd` — tes pindah layar menu/arena, panel, dan
  pengaturan tersimpan; `tools/capture_menu.gd` — screenshot menu.

## Kredit motion capture

Gerakan berdiri, berjalan, dan melompat memakai data CMU Graphics Lab Motion Capture Database.
The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
Baris kredit ini wajib ikut saat game/video dipublikasikan.

## Menu pertandingan dioptimalkan (2026-12-14, v0.5)

kanzo: "kita optimalkan menu dulu, menu awal, menu pemilihan
karakter, kemudian latar tempat bisa milih, setting waktu dan
jumlah ronde." Alur START sekarang: PILIH PETARUNG (P1 lalu COM,
roster v6 Kaji/Udin/Zeton/Acak/Zeno/Yui, panel biru/merah, HP dari
combat sheet, pratinjau figur mocap dengan ciri khas tiap
karakter) -> PILIH LATAR (Arena Gelap, Desa Jepang, Kota China,
Kota Senja; arena turnamen tetap khusus VS ONLINE; musik berganti
mengikuti pemetaan kanzo) -> ATUR PERTANDINGAN (30/60/90 detik,
1/3/5 ronde, bawaan 60/3 pilihan Muse; nilai sama di SETTING) ->
arena berlatar terpilih, lawan COM idle berlabel COM, HUD
nama/HP/timer/pip ronde, WAKTU HABIS lanjut ronde, PERTANDINGAN
SELESAI dengan MAIN LAGI/KEMBALI KE MENU. Pilihan terakhir
tersimpan. Belum di versi ini: combat/AI, menu gear. Tes baru
`tests/test_match_setup.gd`; screenshot di
`~/workspace/your_files/image/godot/` (pilih-petarung, pilih-latar,
atur-pertandingan, arena-desa-jepang-yui-zeno, dst.).

## Tombol kombat per karakter (2026-12-14, v0.6)

kanzo: "Update tombol kombat per karakter agar bisa menyerang"
dan "Skill harus ada cooldown". Arena sekarang duel sungguhan:
tombol serangan kanan berubah mengikuti karakter P1 (Kaji
Tebas/Tusuk/Tebas Berat/Kombo; Udin Pukul/Beruntun/Uppercut/
Balasan; Zeno Pukul Api/Hantaman Bara/Cengkeraman/Injakan Api/
Semburan Api; Yui Kirioroshi/Kesagiri/Tsuki/Nukitsuke/Tebasan
Kilat; Zeton Tinju Berat/Sapuan Lengan/Bantingan/Hantaman
Tanah), lengkap nama + damage, plus TANGKIS (tahan) dan HINDAR.
Damage/waktu/jangkauan/tangkis/hindar persis combat sheet.
SEMUA skill ber-cooldown dan tampil di tombol (menggelap, isian
refill naik, angka hitung mundur): serangan dasar cooldown-nya
waktu serangan itu sendiri; skill khusus cooldown tambahan dari
akhir serangan (Tusuk 2, Tebas Berat 4, Kombo 6, Beruntun 4,
Uppercut 3, Hantaman Bara 5, Cengkeraman 6, Injakan Api 4,
Kesagiri 2, Tsuki 2,5, Sapuan Lengan 3, Bantingan 5 detik —
nilai Muse, belum disetujui kanzo; jurus utama 10 detik resmi
dari combat sheet; Balasan hanya jendela 0,2 detik setelah hindar
berhasil; Tebasan Kilat sekali per duel). Cooldown reset tiap
ronde kecuali Tebasan Kilat. Lawan COM bertarung dengan AI
sederhana (mendekat, menyerang, kadang tangkis/hindar, jurus saat
siap). HP berkurang dengan angka damage, K.O./timeout menentukan
pemenang ronde, layar akhir nama karakter lalu WINNER. Keyboard:
J/K/L/U/I serangan, H/Shift tangkis, Spasi hindar (lompat W).
Tombol demo VFX lama dihapus dari arena. Tes baru
`tests/test_combat.gd`; screenshot `arena-kombat-*.png`.

## Desain karakter = promosi (2026-12-15, v0.7)

kanzo: "Samakan desain karakter game dengan video promosi".
Desain kelima petarung di game sekarang mengikuti desain resmi
video promosi (sheet karakter + sumber Remotion): Kaji putih
polos dengan pedang polos biru muda (satu garis + palang, item
sheet); Udin merah-oranye polos bertinju; Zeno hitam dengan rim
crimson, mata pixel merah, dan aura api hitam pixel TEBAL
memeluk badan (inti #050507, tepi #4a1830, bara #b02a33);
Yui samurai baju PIXEL resmi — kimono teal #17635f bertepi
bertangga grid 10 px, kerah krem, lengan lebar menjuntai, obi
plum #7a3b5e + pita belakang, hakama indigo #2c3a63, sandal
tali pink, kuncir panjang + ikat pink + pin emas, wajah
mata/bulu mata/mulut/blush, sarung katana di pinggang, katana
panjang dipegang DUA tangan dengan aura oranye pixel
(#ffd166/#ffb03a/#ff7a1a, halo #f26419); Zeton biru polos
#35a2ff (sisi jauh #1f6fb8) dengan lengan otot sangat besar +
garis otot #14507f, kepala biru solid, poni hitam kecil, sikap
siaga lengan menekuk. Slot pilih petarung dan HUD arena memakai
potret pixel resmi 20x20 (`scripts/portraits.gd`, data persis
Remotion; potret COM dicerminkan). Angka kombat, cooldown,
tombol, alur menu, musik, dan cek update tidak berubah. Tes
baru `tests/test_design.gd`; screenshot `desain-*.png` +
`desain-perbandingan-promosi.png`.

## Visual karakter sama persis promosi (2026-12-15, v0.8)

kanzo: "Kamu fokus upgrade visual karakter biar sama dengan
karakter video promosi, jangan berhenti jika belum sama persis".
Gambar karakter sekarang porting langsung matematika sumber
Remotion (unit dunia sheet x 1,05 px), diverifikasi lembar
perbandingan pose-sama + overlay 50% (`sama-persis-*.png`,
harness `tools/capture_sama.gd` + `tools/sama_sheet.py`):
Kaji/Udin kepala lingkaran SOLID r30, garis 13, anggota jauh
opacity 0,72 warna sama, pedang Kaji garis 8 panjang 170 +
palang 17 di +16 (StickmanDuel); Zeno rim crimson 1,667 unit,
mata pixel sel 5 unit, api hitam heat-grid emitter/partikel/
ambang persis StickmanDark (sel 5,556 unit, dihitung 20x/detik,
run menyatu); Yui baju bentuk poligon sumber dirasterkan grid
4,587 unit (PixelLayer), rambut/wajah/sarung/katana/aura oranye
heat-grid persis StickmanSamuraiPixel; Zeton poligon otot
muscleOutline + deltoid elips 37x33 + kepalan r19 + poni kurva
persis StickmanZetonV3, sikap siaga flex. Sikap siaga tiap
karakter = pose sumber promosinya. Katana Yui tidak lagi
menjulur keluar panel pilih petarung (panel di-clip). Angka
kombat, cooldown, alur menu, dan musik tidak berubah.

## Efek kombat = promosi per karakter (2026-12-15, v0.9)

kanzo: "Perbaharui kombat in game, biar sama efeknya dengan
video promosi perkarakter". Efek tiap jurus sekarang mengikuti
video promosi karakternya (`scripts/combat_fx.gd` ditulis ulang,
hook per jurus di `scripts/main.gd`): Kaji jejak tebasan biru
muda transparan seperti trail pedang promosi, tusukan streak +
kilau ujung, tebas berat busur besar + debu/cincin tanah, kombo
tiga busur bergantian; Udin streak + afterimage kepalan,
beruntun burst cepat, uppercut busur naik oranye, balasan dash
ghost + cincin hijau; Zeno burst bara api hitam tiap pukulan,
hantaman bara ledakan + retakan, cengkeraman streak cakar +
api memeluk target 3 tick, injakan api gelombang api pixel di
lantai, semburan api charge aura aba-aba + kerucut api hitam-
merah-oranye + bara pemulihan, pasif api membakar target dengan
label TERBAKAR!; Yui busur pixel oranye (kirioroshi vertikal,
kesagiri lebar, tsuki streak), nukitsuke ghost dash + garis
tebasan terang tunggal, tebasan kilat ghost flicker + label
KLIK + garis tebasan emas raksasa; Zeton cincin shockwave tinju,
sapuan busur udara biru lebar, bantingan retakan/kawah + batu,
hantaman tanah gelombang debu/batu/retakan berjalan. Rasa
promosi bersama: popup damage "-angka" membesar lalu naik,
hitstop mikro + shake + flash layar diskalakan damage (jam
kombat/cooldown berhenti bersama, tidak desync), percikan
tangkis, ghost hindar, debu mendarat/dorong, ledakan K.O. +
jatuh melambat di awal. Whiff hanya jejak, tanpa efek kena.
Efek dibatasi (maks 96, burst maks 34 kotak) demi frame rate HP.
Angka damage/waktu/cooldown/tangkis/hindar/pasif, desain
karakter v0.8, alur menu, dan musik tidak berubah. Tes efek
ditambah di `tests/test_combat.gd` + `tests/test_vfx.gd`;
screenshot momen efek `efek-*.png` via `tools/capture_efek.gd`.
