# Draf buku Tugas Akhir — cara memakai folder ini

Folder ini berisi draf bab buku Tugas Akhir dalam bahasa Indonesia, ditulis
oleh chat PLAN dari proposal revisi (Oktober 2026) dan dokumentasi repo.
Draf ini **bahan mentah**: pemilik membaca, memperbaiki, dan memindahkannya
ke template kampus (`[TEMPLATE] BUKU TA - TESIS.dotx`, satu file Word per
bab). Format akhir (margin, font, caption, nomor halaman) diatur di Word,
bukan di sini; aturannya ada di `docs/THESIS_BOOK_GUIDE.md` §6.

**Tanda yang dipakai**

- `[ISI: …]` = fakta yang hanya pemilik yang tahu (angka, tanggal, nama,
  foto). Semua harus diganti sebelum bab dianggap selesai.
- `[GAMBAR 3.1 …]` / `[TABEL …]` = tempat gambar atau tabel; captionnya
  sudah ditulis sesuai aturan kampus (Gambar: caption di bawah; Tabel:
  caption di atas; nomor per bab).
- Kutipan `[n]` mengacu pada `DAFTAR_PUSTAKA.md` (urut abjad, sesuai aturan
  kampus). Nomornya berbeda dengan nomor di proposal.
- Blok ```mermaid``` adalah **alat bantu menggambar** untuk pemilik (dibuka
  di draw.io atau mermaid.live), bukan isi buku. Di buku, diagram digambar
  ulang dan dimasukkan sebagai gambar.

**Status**

| Bab | File | Status |
|---|---|---|
| I Pendahuluan | `BAB_I_PENDAHULUAN.md` | Draf lengkap, 8 `[ISI]`; 1.4 tanpa alat bantu AI (permintaan pembimbing 2026-11-25); di Word: `word/BUKU TA Easy Study.docx` dan `word/BAB I PENDAHULUAN.docx` |
| II Teori Penunjang | `BAB_II_TEORI_PENUNJANG.md` | Draf lengkap; diperpanjang 2026-11-25 atas masukan pembimbing: Gambar 2.1–2.8 digambar sendiri (`tools/make_bab2_figs.py`), sekitar 2.940 kata, sekitar 15 halaman |
| III Proses Bisnis | `BAB_III_PROSES_BISNIS.md` | Draf lengkap, butuh foto dan angka dari pemilik; sistem lama **tanpa penjadwalan guru** (pemilik 2026-11-24: 3.2.2 dan Gambar 3.2/3.8 dihapus, gambar dinomori ulang); Gambar 3.1–3.3 adalah foto/tangkapan layar pemilik (`word/fig_3_1.png` daftar sesi WhatsApp dengan nama dan nomor diburamkan, `fig_3_2.png` daftar hadir kertas, `fig_3_3.png` halaman nilai HSK dengan data pribadi diburamkan); Gambar 3.4 aplikasi web Nilai Simulasi HSK (tangkapan layar); diagram digambar dari jawaban pemilik 2026-11-24 dan digambar ulang 2026-11-26 dengan aturan setengah halaman: 3.5–3.6 (rich picture), 3.7–3.9 (use case), 3.10–3.13 (activity), dari `tools/make_bab3_figs.py` |
| IV Analisa Sistem | `BAB_IV_ANALISA_SISTEM.md` | Draf lengkap dari jawaban pemilik 2026-11-24 dan dokumen asli (Google Form, Excel daftar siswa dan rekap absensi, kwitansi); Gambar 4.1–4.4 di `word/` (data pribadi diburamkan) |
| V Desain Sistem | `BAB_V_DESAIN_SISTEM.md` | Draf lengkap dari proposal §IV dan kode: 12 sub-bab, Algoritma 5.1–5.8, Rumus 5.1–5.2, Tabel 5.1–5.13; **sejak 2026-11-26 memakai set diagram UML (pilihan pemilik) dengan aturan setengah halaman: Gambar 5.1–5.26** (arsitektur 2, status 2, sequence 3, use case 5, activity 6, struktur koleksi 6, peta halaman 2), masing-masing dengan kalimat pengantar dan penjelasan; teks disesuaikan dengan Build 9 (duduk ulang kode tes, daftar berhalaman, laporan per periode); sekitar 7.600 kata |
| VI Implementasi | `BAB_VI_IMPLEMENTASI.md` | Diringkas dua kali atas masukan pembimbing (hanya bagian penting; batas 120 halaman termasuk halaman depan): Tabel 6.1–6.2, Gambar 6.1–6.12 (12 × 7,28 cm), Segmen Program 6.1–6.6, sekitar 1.720 kata, target 13 halaman (49 pada 2026-11-25, 20 setelah ringkasan pertama); versi lengkap (37 gambar, 17 segmen) di `archive/BAB_VI_LENGKAP_2026-11-25.md` dan `word/bab6_lengkap/` untuk lampiran dan naskah video; dua tanda kuning: tautan video demonstrasi dan huruf lampiran; gambar diambil ulang 2026-12-14 pada v0.1.83 (pertama pada v0.1.81; Gambar 6.6 lagi pada v0.1.84; menu baru: bilah sisi admin berkelompok dan kotak Cari, menu guru Hari ini sampai Tes & nilai, menu Kelas murid, halaman depan berbahasa Indonesia; sebelumnya 2026-12-11 pada v0.1.76, Gambar 6.12 pada v0.1.77 dengan label tab yang utuh; bilah sisi admin menyorot butir yang benar dan memiliki bilah gulir, Gambar 6.12 memakai nama 马文斌, Gambar 6.6 memuat kotak catatan untuk admin; sebelumnya 2026-12-10 pada v0.1.72 dan v0.1.74, 2026-12-03 pada v0.1.58, 2026-11-26 pada v0.1.45) (6.5 periode tiga bulan, 6.6 dialog penutupan kelas, 6.10 papan `H3BOARD` dengan waktu selesai) dan kalimat pengantarnya disesuaikan |
| VII–VIII | belum (kerangka sub-bab ada di buku Word) | setelah uji coba (Januari 2027) |
| Daftar Pustaka | `DAFTAR_PUSTAKA.md` | 20 sumber proposal, urut abjad |

**File Word (`word/`)**

`word/BUKU TA Easy Study.docx` (2026-11-24) adalah **buku lengkap dalam satu
file** untuk diperiksa: halaman judul, pengesahan, surat pernyataan, abstrak,
abstract, kata pengantar, daftar isi/gambar/tabel/algoritma/segmen/rumus,
Bab I–III dari draf `.md`, kerangka Bab IV–VIII (judul sub-bab + catatan
kuning tentang isinya), daftar pustaka, dan riwayat hidup. Nomor halaman pada
semua daftar adalah field PAGEREF: di Word tekan **Ctrl+A lalu F9** (Word juga
menanyakannya saat file dibuka). Setiap `word/fig_<bab>_<n>.png` yang ada
dipasang sebagai gambar untuk Gambar bab.n (ukuran di `FIG_SIZE_CM`, bawaan
14 × 8 cm); yang belum ada tetap kotak kuning. Dibuat oleh `tools/build_book.py`:

```
python3 -I docs/thesis/tools/build_book.py docs/thesis/local/TEMPLATE.dotx \
  "docs/thesis/word/BUKU TA Easy Study.docx"
```

Video demonstrasi (masukan pembimbing butir 3): `node docs/thesis/tools/video/make_demo_video.mjs` pada emulator
dan seed yang baru (`seed_trial.py emulator`, bundel di :5181; naskah langkah di `video/demo_steps.mjs`,
persiapan data di `emu_prep.mjs`). Chrome tanpa kepala merekam sendiri (kanvas + MediaRecorder, H.264), tanpa
perangkat lunak tambahan. Hasil 2026-12-11 (v0.1.76; film sebelumnya disimpan di `local/video/v0.1.74/` dan `local/video/v0.1.75/`): 6 menit 26 detik, 1920 × 1080, 33 MB, takarir bahasa Indonesia,
empat bagian (Admin, Guru, Murid, Guru menilai), di `local/video/Demo Easy Study.mp4` (tidak masuk git; hanya
data uji coba). Setelah pemilik mengunggahnya, tautan atau kode QR menggantikan tanda kuning di Bab VI §6.1.
Opsi `--check <berkas> <folder> <detik,...>` menyimpan bingkai untuk diperiksa. Salinan kecil untuk telepon: `avconvert --source "Demo Easy Study.mp4" --preset Preset960x540 --output "Demo Easy Study (kecil 540p).mp4"` (di bawah 30 MiB). Emulator fungsi memerlukan `functions/.secret.local` dan `functions/.env.local` berisi nilai tiruan dari `CLAUDE.md` (tidak masuk git).

Penyelarasan dengan aplikasi 2026-12-03 (v0.1.47 sampai v0.1.58): Bab IV (foto bukti pembayaran), Bab V (foto bukti,
satu voucher per tagihan, kode voucher dari penghitung bulanan, hapus voucher bersama tagihan, kuitansi, palet Sepia dan
Kertas, huruf Noto Sans, bilah bawah telepon, pembaca naskah HSK 1 sampai 6 dan lembar kunci jawaban, 84 fungsi pada
Tabel 5.13, koleksi `voucher_counters`, `bank_sheets`, `client_errors`; Gambar 5.6 dan 5.18 digambar ulang), Bab VI (alamat
https://easy-study.id, 95 pengujian aturan, Segmen Program 6.5 dan 6.6 disamakan dengan kode, dua belas gambar baru).
Pemeriksaan segmen: setiap baris yang bukan `// ...` harus ada di berkas sumbernya.

Penyelarasan dengan aplikasi 2026-12-10 (v0.1.59 sampai v0.1.74): Bab IV (pendaftaran dengan nama, WhatsApp, email dan
kata sandi sendiri; pesan kelas hari ini atau besok; isi halaman depan dan kegagalan tugas otomatis), Bab V (batas
pemesanan dan baris baru pada Algoritma 5.2, kata sandi sekali pakai untuk akun buatan admin, halaman Landing page,
`system_health` dan `scheduledJob`, 86 fungsi pada Tabel 5.13, baris aturan pemberitahuan guru dan voucher guru; Gambar
5.8, 5.9, 5.13, 5.14, 5.25 digambar ulang), Bab VI (halaman depan HTML dan pemuatan bertahap, 107 pengujian aturan, Tabel
6.2 dengan `functions/handlers/`, Segmen Program 6.3 dan 6.6 disamakan dengan kode setelah fungsi dipecah per bidang:
sumbernya kini `functions/handlers/teaching_day.js`, `exercises.js`, `payments.js`; 37 tangkapan layar dan video baru).

Penyelarasan 2026-12-11 (v0.1.75): satu kalimat tentang nomor versi di Bab VI §6.1 (tampil pada tab profil, web dan
APK); 37 tangkapan layar dan dua belas gambar buku diambil ulang karena bilah sisi admin berubah (halaman Jadwal
mingguan kini menyorot Kelas, ada bilah gulir dan garis di atas Keluar) dan murid student13 pada data uji coba memperoleh
nama Mandarin sendiri (马文斌, Gambar 6.12; 张婷婷 tetap milik Cindy Hartono pada Gambar 6.6 dan 6.7); video difilmkan
ulang; kedua buku dibangun ulang dan buku publik diperiksa lagi (tanpa data pribadi, tanpa foto asli).

Penyelarasan 2026-12-11 (v0.1.76, riwayat kelas voucher): Bab IV (admin melihat dan mengoreksi riwayat kelas voucher;
guru menulis catatan untuk admin), Bab V (paragraf koreksi buku besar lewat `editVoucherHistory` di §5.4, baris
`session_notes` dan field koreksi `voucher_history` pada Tabel 5.11, baris aturan pada Tabel 5.12, 87 fungsi dan
`editVoucherHistory` pada Tabel 5.13), Bab VI (108 pengujian aturan, halaman voucher, catatan pada dialog penutupan
kelas); 37 tangkapan layar, dua belas gambar buku, dan video diambil ulang; enam Segmen Program diperiksa lagi terhadap
kode (tidak ada baris yang hilang); kedua buku dibangun ulang dan buku publik diperiksa lagi.
v0.1.77 tidak mengubah teks buku; hanya Gambar 6.12 diambil ulang (label tab Laporan, Latihan, Pelajaran tampil utuh).
Catatan alat: `shots_bab6.mjs --only 37` tepat setelah seed dapat mengambil laporan sebelum fungsi emulator selesai
menghitung kenaikan tingkat (kartu menulis "HSK 6 adalah level tertinggi"); tunggu sebentar lalu ambil ulang.

Penyelarasan 2026-12-14 (v0.1.79 sampai v0.1.81, navigasi baru): Bab V §5.12 (menu samping admin berkelompok dengan
kotak Cari, setiap menu beralamat web sendiri, halaman depan dua bahasa, halaman orang tua: ringkasan, kelas anak,
pembayaran, profil); Gambar 5.25 dan 5.26 digambar ulang (halaman depan ID / EN, menu Kelas murid, kelas anak pada
orang tua); Bab VI §6.1 (halaman depan dua bahasa dengan kontak, alamat web per menu), §6.1.1 (kebijakan privasi),
§6.1.2 (kelompok menu dan kotak Cari), §6.1.3 (menu guru), §6.1.4 (menu Kelas murid). 37 tangkapan layar dan dua
belas gambar buku diambil ulang; `shots_bab6.mjs` kini membuka tab guru dengan `?tab=N` (2 = latihan, 5 = tes) dan
menekan "Riwayat & voucher" untuk gambar 30. Enam Segmen Program diperiksa lagi terhadap kode (tidak ada baris yang
hilang; `closeSession` kini memanggil `requireStaff` lebih dulu, di luar kutipan). Kedua buku dibangun ulang dan buku
publik diperiksa lagi. Masuk dua langkah untuk admin sudah dibangun tetapi dimatikan, sehingga tidak ditulis di buku.
Penyelarasan 2026-12-14 (v0.1.83, masa berlaku voucher): Bab IV (dua bulan dihitung sejak kelas pertama yang dihadiri;
admin membuka voucher tanpa pembayaran selama peralihan dari kertas); Bab V §5.4 (field validDays dan firstClassId,
closeSession memulai masa berlaku, Algoritma 5.3 bertambah satu baris menjadi 13, Tabel 5.3 baris 3), §5.11 teks
Gambar 5.21 (voucher peralihan before_app dan ledgerBaseUsed) dan baris student_class_terms pada tabel koleksi; Bab VI
§6.1 (sembilan pertanyaan di halaman depan) dan §6.1.2 (pilihan pada formulir voucher). 37 tangkapan layar dan dua
belas gambar buku diambil ulang pada v0.1.83 (kata "murid" di semua teks, tabel yang menyempit tanpa gulir samping,
judul paket utuh di beranda murid). Segmen Program 6.3 dan 6.6 tetap cocok dengan kode. Bab VI menyebut 109 pengujian aturan
sejak 5c44f51 (guru tidak dapat membuat voucher `before_app`).
Penyelarasan 2026-12-14 (v0.1.84, murid yang tidak datang): aturan alpa memotong sesi kini saklar
`settings/scheduling.absentUsesSession` (Aturan jadwal; mati pada operasional, nyala untuk uji coba dan pada
gambar buku). Bab IV §4.4.1 (admin menentukan aturan itu dan mengeluarkan nama murid sebelum sesi ditutup); Bab V
§5.4 (paragraf saklar, Algoritma 5.3 menjadi 14 baris dengan baris saklar mati, Tabel 5.3 berlaku untuk saklar
menyala), §5.7 (persentase dan indikator kehadiran hanya bekerja bila saklar menyala), tabel koleksi (`status` pada
attendance, `absentUsesSession` pada settings); Bab VI §6.1.3 (dialog Hadir dan Tidak datang, tanda silang pada nama)
dan Segmen Program 6.3 (baris `closeStatus`, hasil `removed`; dicocokkan lagi dengan kode). Gambar 6.6 dan
tangkapan 14, 21, 22, 23, 31 diambil ulang pada v0.1.84 dengan saklar menyala (dialog penutupan kini menempel di
atas dan bergulir). `seed_trial.py` (emulator) menyalakan saklar sejak be8fe90; seed uji coba di situs langsung sengaja tidak, lihat `docs/TRIAL_KIT.md` §1.
`emu_prep.mjs`: kelas demo dipendekkan bila kelas guru berikutnya mulai dalam 90 menit.
Penyelarasan 2026-12-25 (v0.1.110, 26 rilis sejak v0.1.84): Bab IV §4.4 (persetujuan menetapkan tingkat saja;
guru melihat setiap murid, murid tidak terikat pada satu guru); Bab V (naik atau turun tingkat langsung oleh admin,
persetujuan tanpa guru, sesi dibuat segera setelah jadwal disimpan dan setiap Minggu 20.00 dan bukan setiap hari,
guru membaca tagihan dan mencatat tagihan yang belum lunas pada tabel aturan akses, **102 Cloud Functions** dengan
Tabel 5.13 yang dicocokkan dengan daftar ekspor: baris baru Kuis kosakata dan Pratinjau admin, empat fungsi latihan
baru); Bab VI §6.1 (tombol Muat ulang, pengguna per peran dan per tingkat HSK, halaman Kelas, Daftar term, Pratinjau,
Kata Kuis, lama murid mengikuti kelas, kartu hari ini di beranda murid, peta soal dan tandai untuk ditinjau, Kuis,
Soal yang salah, tes di telepon, pembaruan aplikasi Android), §6.2.1 (**127 pengujian aturan**, `readsAsStaff`),
Segmen Program 6.1 dan 6.5 disalin ulang dari kode (submitId, transaksi, `skipNoKey`); keenam segmen dicocokkan
baris demi baris. Ke-37 tangkapan layar dan 12 gambar buku diambil ulang pada v0.1.110 (seed uji coba, saklar alpa
menyala); `shots_bab6.mjs`: tangkapan 20 dan 23 memakai label tombol, tangkapan 29 digulir karena kartu hari ini.
Abstrak: tiga angka hasil (skenario lulus, akurasi, skor SUS) dan kalimat kelayakan kini tanda `[ISI]`, supaya tidak
ada angka hasil sebelum uji coba.
Penyelarasan 2026-12-26 (v0.1.111): Bab IV §4.4.1 (admin menambah satu kelas dan memindahkan satu kelas); Bab V
§5.2 dan §5.3 (sesi lepas lewat `saveClass`, pindah satu sesi lewat `moveSession`, hari libur guru yang dicatat
kemudian membuat sesi `needs_teacher`, calon pengganti diperiksa lagi saat disimpan; Gambar 5.3 digambar ulang dengan
panah itu), Tabel 5.11 (`class_rosters`, `placement_contacts`, `titleId`/`bodyId`, `recentTeacherIds`), Tabel 5.12
(aplikasi tidak menulis `class_sessions`; absensi hanya untuk staf, murid itu, dan orang tuanya; nama teman sekelas
dari `class_rosters`), Algoritma 5.8 baris 09 (guru 30 hari terakhir, bila tidak ada admin), **105 Cloud Functions**
dengan Tabel 5.13 = daftar fungsi di live (masuk `saveClass`, `moveSession`, `onTeacherDayOffWritten`,
`onAttendanceRoster`; keluar `checkExerciseAnswer`); Bab VI §6.1 (Tambah satu kelas, Pindahkan kelas, Kelas saya |
Semua murid, nama teman sekelas, pemberitahuan dua bahasa), §6.2.1 (**140 pengujian aturan**), Segmen Program 6.3
disalin ulang (baris `started` dan `closeDecision` tiga argumen); keenam segmen dicocokkan dengan
`chk/excerpts.py` di scratchpad (baris demi baris, berurutan). Ke-37 tangkapan layar diambil ulang pada v0.1.111
(13 di antaranya sama persis dengan v0.1.110). Diambil pukul 05.00, sehingga Kelas Demo tertulis 05:05–06:35 pada
tangkapan 13, 14, 21, 22, 30, 31 dan tangkapan 29 diambil setelah kelas itu selesai; ambil ulang delapan tangkapan itu
pada siang hari (`--only 13,14,21,22,23,29,30,31`) sebelum buku dicetak.
**Keputusan pemilik 2026-12-25:** Bab III §3.2.3 kini menulis bahwa sesi murid yang alpa tidak langsung dipotong,
admin memeriksa daftar hadir terlebih dahulu; Bab I §1.3.1 memuat tiga peran utama ditambah peran orang tua (butir
d. Orang Tua) dan §1.3.2 butir 1 menyebut bahasa Indonesia dan bahasa Inggris; abstrak mengikuti. Batasan lain pada
Bab I (tanpa materi pelajaran) tetap seperti proposal.
**Video belum diambil ulang**: film v0.1.76 masih memakai menu lama; diambil ulang setelah putaran uji langsung
pemilik selesai, karena tampilan masih akan berubah (naskah `make_demo_video.mjs` perlu disesuaikan dengan menu baru).

Tangkapan layar Bab VI: `node docs/thesis/tools/shots_bab6.mjs` (emulator + `seed_trial.py emulator` +
`scripts/run_emulator_web.sh` dulu; 37 halaman, 1280 × 776 dengan bilah peringatan Auth disembunyikan, bahasa
Indonesia; hasil di `word/bab6_lengkap/`; `--only 3,8` mengambil ulang gambar tertentu) lalu
`node docs/thesis/tools/clean_shots.mjs` (menghapus pita EMULATOR; gambar tanpa pita dibiarkan;
dipasang 13 × 7,9 cm; menyalin dua belas gambar yang dipakai buku ke `word/fig_6_<n>.png`
menurut `tools/bab6_book.mjs`). Pencari label halaman dipakai bersama alat video (`tools/page_labels.mjs`). Halaman yang perlu data khusus (sesi hari ini, kelas yang
dipesan, murid dengan hasil tes) dicari skrip itu sendiri di Firestore emulator. Setelah Build 9
(daftar berhalaman, leaderboard dengan waktu, laporan per periode) gambar 6.5 (laporan bulanan) dan 6.10 (leaderboard) diambil ulang.

Gambar Bab II: `python3 -I docs/thesis/tools/make_bab2_figs.py` (SVG digambar skrip, PNG lewat Chrome headless).

**Aturan gambar (pemilik dan pembimbing, 2026-11-26):** sebuah diagram paling besar setengah halaman, sehingga satu
halaman memuat dua diagram beserta penjelasannya. Diagram digambar 14 cm lebar dan paling tinggi 7,7 cm (kanvas
1000 × 550 px); yang tidak muat dipecah menjadi dua. Alat bersama: `tools/figkit.py` (menolak kanvas yang lebih tinggi).
Gambar Bab III: `python3 -I docs/thesis/tools/make_bab3_figs.py`. Gambar Bab V: `python3 -I docs/thesis/tools/make_bab5_figs.py`
(menjalankan bagian a dan b, lalu menyalin ke `word/fig_5_N.png` menurut tabel `BOOK` di dalamnya; nomor mengikuti urutan
di `BAB_V_DESAIN_SISTEM.md`). Tinggi setiap gambar di buku ada di `FIG_SIZE_CM` pada `build_book.py`. Foto 3.1, 3.2, dan 4.1
ditahan pada tinggi 9,5 cm.

Untuk pengumpulan, kampus meminta satu file per bab; file per bab dibuat
dengan `tools/build_bab.py` (contoh di bawah) atau dengan memecah buku lengkap
di Word setelah teks final.

`word/BAB I PENDAHULUAN.docx` (2026-11-23) adalah Bab I yang sudah dimasukkan
ke template kampus: style `[STTS] Judul Bab`, `[STTS] Judul Sub Bab` dengan
nomor otomatis (1.1, 1.3.1), daftar bernomor, caption `[STTS] Gambar`, dan
pengaturan halaman dari template. Tanda `[ISI: …]` disorot kuning. Gambar 1.1
(Waterfall) ada di `word/fig_1_1.png`.

File ini dibuat oleh `tools/build_bab.py` (Python 3, tanpa pustaka tambahan)
dari file `.md` dan template kampus. Template tidak disimpan di repo (bukan
milik kita); taruh salinannya di `docs/thesis/local/` (di-ignore git). Contoh:

```
python3 -I docs/thesis/tools/build_bab.py docs/thesis/local/TEMPLATE.dotx \
  docs/thesis/BAB_I_PENDAHULUAN.md "docs/thesis/word/BAB I PENDAHULUAN.docx" \
  docs/thesis/word/fig_1_1.png
```

Setelah teks di Word diubah tangan, jangan jalankan ulang skrip untuk bab itu
(hasilnya menimpa file Word); ubah `.md`-nya dulu bila ingin tetap sinkron.

Sebelum memindahkan ke Word, tanyakan ke pembimbing: (1) daftar bab
(delapan bab seperti buku contoh kampus, atau digabung), (2) gaya kutipan
(`[n]` seperti draf ini, atau footnote seperti kriteria kampus). Tentang
bantuan AI: pembimbing meminta (2026-11-25) agar buku tidak menyebut alat
bantu AI sama sekali; Bab I §1.4 dan Tabel 6.1 sudah disesuaikan, dan bab
berikutnya mengikuti aturan yang sama.

**Masukan pembimbing 2026-11-25** (rinci di `docs/PLAN.md` §7): Bab II
diperpanjang dengan gambar; Bab V memakai banyak diagram; Bab VI hanya bagian
penting (boleh video demonstrasi); tebal buku 100 sampai 120 halaman; lima
tujuan pada Bab I §1.2 dijawab lima butir kesimpulan pada Bab VIII §8.1 dengan
urutan yang sama.

**Riwayat Hidup:** tanggal lahir dan alamat tidak masuk git (repositori
publik). Data ada di `local/riwayat.json` (kunci `ttl`, `alamat`, `sekolah`
sebagai daftar `[tahun, nama]`, `kerja_tahun`, `kerja`) dan hanya dipakai bila
berkas keluaran ditulis ke `local/`:
`python3 -I docs/thesis/tools/build_book.py "docs/thesis/local/[TEMPLATE] BUKU TA - TESIS.dotx" "docs/thesis/local/BUKU TA Easy Study.docx"`.
Buku di `word/` tetap memakai tanda `[ISI]` pada bagian itu. Pemilik
mengonfirmasi seluruh isi halaman ini pada 2026-12-04 (tahun sekolah, jabatan,
dua universitas di luar negeri, pekerjaan sampai sekarang, tahun lulus 2027):
buku di `local/` tidak lagi memuat tanda kuning pada halaman ini, dan tahun
2027 pada sampul tidak lagi kuning.

**Algoritma dan segmen program di `.md`:** blok `Algoritma 5.1` (baris judul,
lalu baris `01: …`) dan `Segmen Program 6.1` dirender `build_book.py` dengan
style dan numbering template (`01:`), lalu masuk Daftar Algoritma / Daftar
Segmen Program otomatis. Rencana (usulan chat PLAN 2026-11-24; Bab V sudah
ditulis; aturan
kampus: judul TNR 12 bold rata kiri, isi Courier New 10 dengan numbering
template, tidak boleh langsung di bawah judul sub-bab, tidak boleh memenuhi
satu halaman, selalu diikuti paragraf; kode panjang ke Lampiran E):

| No | Algoritma (Bab V, pseudocode bernomor) | Sumber |
|---|---|---|
| 5.1 | Pengecekan Bentrok Jadwal | `functions/scheduling.js` `conflicts`, `overlaps` |
| 5.2 | Pemesanan Sesi | `bookingRefusal`, `termForBooking` |
| 5.3 | Penutupan Sesi dan Pemotongan Voucher | `closeSession` (`functions/index.js`) |
| 5.4 | Pencocokan Jawaban Typing | `functions/typing_matcher.js` |
| 5.5 | Penilaian Tes Simulasi HSK per Bagian | `finishExercise` |
| 5.6 | Kenaikan Tingkat | `functions/promotion.js` `countsAt`, `promotionState` |
| 5.7 | Rekomendasi Tingkat Tes Penempatan | `functions/placement.js` |
| 5.8 | Peringatan Progress Murid | `functions/progress.js` `warningsOf` |

| No | Segmen Program (Bab VI, enam sejak 2026-11-26; nomor versi lengkap dalam kurung) | Sumber |
|---|---|---|
| 6.1 (6.3) | Aturan Akses exercise_results, schedules, dan voucher_history | `firestore.rules` |
| 6.2 (6.4) | Fungsi overlaps dan conflicts | `functions/scheduling.js` |
| 6.3 (6.7) | Transaksi closeSession dan Kunci Idempoten voucher_history | `functions/index.js` |
| 6.4 (6.8) | Normalisasi dan Pencocokan Hanzi | `functions/typing_matcher.js` |
| 6.5 (6.9) | Fungsi finishExercise | `functions/index.js` |
| 6.6 (6.14) | Transaksi Pengkreditan Voucher dan creditDecision | `functions/payments.js`, `index.js` |

Sebelas segmen lainnya (inisialisasi, pengalihan peran, saveSchedule, bookingRefusal, countsAt dan promotionState, createInvoice, token Snap, tanda tangan Midtrans, warningsOf, grafik fl_chart, pemutar latihan) ada di `archive/BAB_VI_LENGKAP_2026-11-25.md`.
