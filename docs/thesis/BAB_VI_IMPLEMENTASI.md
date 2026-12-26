# BAB VI
# IMPLEMENTASI

Bab ini menguraikan hasil implementasi rancangan pada Bab V: halaman utama
aplikasi untuk setiap peran, lalu segmen program dari bagian yang menentukan
kebenaran sistem.

## 6.1 Implementasi Desain

Aplikasi dibangun sesuai arsitektur pada Gambar 5.1 dan Gambar 5.2, dipasang di Firebase
Hosting pada alamat https://easy-study.id, dan dibagikan pula
sebagai berkas APK Android. Lingkungan implementasi dirangkum pada Tabel
6.1. Tangkapan layar diambil dari Firebase Emulator Suite dengan data uji
coba. Agar halaman pertama cepat tampil di web, halaman depan disajikan
sebagai HTML biasa yang membaca isinya dan daftar harga dari Cloud
Firestore, sedangkan aplikasi Flutter baru dimuat ketika pengunjung masuk
atau membuka halaman lain, dan kode halaman setiap peran dimuat terpisah
saat pertama kali dibuka. Halaman depan tersedia dalam bahasa Indonesia dan
Inggris, langsung menampilkan cara menghubungi pusat belajar, dan memuat
sembilan pertanyaan yang sering diajukan. Setiap
menu di dalam aplikasi mempunyai alamat web sendiri, sehingga tombol
kembali dan muat ulang pada peramban bekerja seperti pada situs web biasa.
Setiap rilis membawa nomor versi yang tampil
pada tab profil setiap peran, baik di web maupun di APK, sehingga laporan
dari pengguna menyebut versi yang dipakainya.

Tabel 6.1
Lingkungan Implementasi

| Komponen | Teknologi dan versi |
|---|---|
| Aplikasi | Dart dan Flutter 3.44 (web, Android, iOS); go_router 14, provider 6, fl_chart |
| Backend | Firebase Authentication, Cloud Firestore, Cloud Storage, Cloud Messaging, Hosting |
| Logika server | Cloud Functions generasi kedua pada Node.js 22; opencc-js untuk aksara tradisional |
| Pembayaran | Midtrans Snap (sandbox) dengan notifikasi HTTP |

Bagian ini hanya memuat halaman yang paling menentukan. Halaman lainnya
diperlihatkan pada video demonstrasi
⟦ISI: tautan atau kode QR video demonstrasi⟧ dan pada ⟦Lampiran⟧.

### 6.1.1 Halaman Umum

Halaman yang dapat dibuka tanpa masuk adalah halaman depan, halaman masuk,
pendaftaran murid, tes penempatan dengan token dari guru, dan kebijakan
privasi. Formulir
pendaftaran hanya mewajibkan email, nama, nomor WhatsApp, dan kata sandi
yang dipilih sendiri (paling sedikit delapan karakter; kata sandi yang
mudah ditebak ditolak); nama Mandarin dan data orang tua boleh dikosongkan.
Akun yang mendaftar sendiri baru aktif setelah disetujui admin. Akun yang
dibuat admin memperoleh kata sandi sekali pakai, dan pemiliknya diwajibkan
memilih kata sandinya sendiri pada kesempatan masuk pertama sebelum dapat
membuka halaman lain.

### 6.1.2 Halaman Admin

Dasbor admin pada Gambar 6.1 memuat hal yang perlu ditindaklanjuti hari
ini, empat angka ringkas, dan grafik murid baru per bulan. Menu samping
admin dikelompokkan menjadi Orang, Kelas, Pembelajaran, Keuangan, serta
Berita & situs web, dan kotak Cari di bilah atas menemukan halaman,
pengguna, dan voucher dari halaman mana pun. Tombol Muat ulang di sebelahnya
membaca ulang daftar pada halaman yang sedang dibuka, untuk semua peran.

[GAMBAR 6.1: dashboard admin]

Gambar 6.1
Dasbor Admin

Pada halaman persetujuan (Gambar 6.2) admin menetapkan tingkat murid baru,
lalu menyetujui atau menolaknya dengan alasan.

[GAMBAR 6.2: persetujuan pendaftaran]

Gambar 6.2
Persetujuan Pendaftaran

Jadwal mingguan pada Gambar 6.3 menampilkan kelas per ruang dan per hari;
penyimpanannya menolak bentrok guru dan ruang (Segmen Program 6.2). Dengan
tombol Tambah satu kelas admin membuat satu kelas di luar jadwal mingguan,
dan dengan Pindahkan kelas pada halaman sebuah kelas admin memindahkan kelas
itu saja ke hari, jam, ruang, atau guru lain. Murid yang sudah memesan ikut
pindah dan diberi tahu; murid yang tidak dapat ikut disebutkan lebih dahulu
beserta alasannya.

[GAMBAR 6.3: jadwal mingguan]

Gambar 6.3
Jadwal Mingguan

Halaman kenaikan tingkat pada Gambar 6.4 memuat aturan rekomendasi, daftar
syarat tiap tingkat, dan tombol untuk menaikkan atau menurunkan murid secara langsung.
Rekomendasi yang dibuat sistem ketika murid memenuhi syarat muncul di bagian
bawah halaman untuk disetujui admin.

[GAMBAR 6.4: verifikasi kenaikan tingkat]

Gambar 6.4
Verifikasi Kenaikan Tingkat

Laporan pada Gambar 6.5 merangkum murid baru, pendapatan, kehadiran, dan
jam mengajar untuk periode bulan yang dipilih admin, dengan ekspor CSV dan
PDF.

[GAMBAR 6.5: laporan bulanan]

Gambar 6.5
Laporan Bulanan

Halaman admin lainnya (pengguna, bank soal, kode tes, voucher, daftar harga,
tagihan, dan berita) mengikuti pola yang sama; daftar yang panjang dibaca
per halaman dengan pilihan rentang tanggal. Halaman pengguna dibagi per
peran, dan daftar murid dibagi lagi per tingkat HSK. Pada kelompok Kelas,
halaman Kelas memuat kelas yang sedang berlangsung, yang perlu diselesaikan,
dan yang masih akan dimulai hari itu. Halaman Daftar term menyusun term
setiap murid seperti lembar kertas yang dipakai sebelumnya, dengan tanggal
setiap kelas yang terpakai dan sisa sesinya, dan dapat dicetak. Melalui
halaman Pratinjau admin membuka aplikasi sebagai murid, guru, atau orang tua
untuk memeriksa tampilannya; pratinjau atas nama pengguna nyata hanya dapat
membaca dan dicatat pada log audit. Halaman Kata Kuis memuat daftar kosakata
dan aturan kuis kosakata murid. Pada halaman Landing page admin
mengubah isi halaman depan, yaitu pemberitahuan bertanggal seperti hari
libur, teks pembuka, jam kelas, dan kontak. Halaman galat aplikasi memuat
galat yang dilaporkan perangkat pengguna beserta kesehatan sistem, yaitu
keadaan setiap tugas terjadwal. Halaman sebuah voucher menampilkan riwayat
kelasnya, yaitu setiap kelas yang dibayar voucher itu beserta tanggal,
kehadiran, teman sekelas, dan catatan guru; di halaman itu admin menghapus
sesi yang terpotong keliru atau menambah kelas yang terlewat dengan
menuliskan alasannya. Formulir voucher baru menyediakan pilihan masa
berlaku yang mulai pada kelas pertama yang dihadiri dan pilihan tanpa
pembayaran untuk voucher yang dipindahkan dari pencatatan kertas.

### 6.1.3 Halaman Guru

Pada dialog penutupan kelas (Gambar 6.6) guru menandai murid hadir, izin,
atau alpa, membandingkannya dengan papan absensi kertas, bila perlu menulis
catatan untuk admin, lalu menutup sesi (Segmen Program 6.3). Gambar 6.6
diambil dengan aturan alpa memotong sesi dinyalakan pada Aturan jadwal.
Bila aturan itu dimatikan, dialog hanya memuat pilihan Hadir dan Tidak
datang, dan murid yang tidak datang dikeluarkan dari kelas tanpa memotong
sesi. Tanda silang pada nama murid di halaman kelas mengeluarkan murid yang
sudah memesan sampai sesi ditutup, dan sesinya kembali ke voucher. Di
halaman yang sama guru atau admin dapat mencatat berapa lama seorang murid
mengikuti kelas; catatan itu hanya keterangan dan tidak mengubah pemotongan
sesi.

[GAMBAR 6.6: halaman sesi dan absensi]

Gambar 6.6
Penutupan Sesi dan Absensi

Pengawasan sesi tes pada Gambar 6.7 menampilkan token enam karakter dan
kode QR untuk murid beserta sisa waktu bergabung; daftar di bawahnya memuat
bagian yang sedang dikerjakan setiap murid.

[GAMBAR 6.7: pengawasan sesi tes]

Gambar 6.7
Pengawasan Sesi Tes

Beranda guru, yaitu menu Hari ini, dibuka dengan kartu kelas hari ini.
Menu guru lainnya adalah Kelas (jadwal mengajar), Murid (laporan progress),
Latihan (paket latihan), serta Tes & nilai, yang memuat sesi tes dan
antrean penilaian jawaban ketik dan tulisan bebas. Murid tidak terikat pada
satu guru, sehingga setiap guru melihat semua murid pusat kursus dan dapat
menilai jawaban terbuka murid mana pun. Daftar murid yang perlu perhatian
mempunyai pilihan Kelas saya, yaitu murid yang diajar guru itu dalam 30 hari
terakhir, dan Semua murid; peringatan progress seorang murid dikirim kepada
guru-guru itu, atau kepada admin bila tidak ada. Guru membuat dan mengubah
kelas lepasnya sendiri dengan formulir yang sama dengan admin.

### 6.1.4 Halaman Murid

Beranda murid pada Gambar 6.8 dibuka dengan kartu hari ini, yang memuat
kelas berikutnya dan pekerjaan rumah yang belum dikerjakan, diikuti latihan
yang ditugaskan dan sesi kelas hari ini dan besok yang dapat dipesan
(Algoritma 5.2); sisa sesi dan pengumuman yang sedang berlaku tampil di
halaman yang sama.

[GAMBAR 6.8: beranda murid dan pemesanan sesi]

Gambar 6.8
Beranda Murid dan Pemesanan Sesi

Pemutar latihan pada Gambar 6.9 menampilkan soal satu per satu, termasuk
soal ketik, dengan peta soal di sisi kiri dan tombol untuk menandai soal
yang ingin ditinjau lagi; jawaban dikumpulkan satu kali dan dinilai di
server (Segmen Program 6.5). Jawaban yang sudah diisi disimpan di perangkat,
sehingga pengerjaan dapat dilanjutkan setelah aplikasi tertutup.

[GAMBAR 6.9: pemutar latihan (soal ketik)]

Gambar 6.9
Pemutar Latihan dengan Soal Ketik

Leaderboard pada Gambar 6.10 mengurutkan hasil satu kode tes, yang
dikerjakan murid dengan token dari guru, menurut nilai lalu waktu. Setiap
baris memuat waktu selesai, dan murid dapat membagikan hasilnya sendiri.

[GAMBAR 6.10: leaderboard kode tes]

Gambar 6.10
Leaderboard Kode Tes

Halaman pembayaran murid pada Gambar 6.11 memuat voucher aktif, tagihan,
tombol Beli voucher, dan kuitansi PDF untuk tagihan yang lunas; sesi
dikreditkan begitu Midtrans mengabarkan lunas (Segmen Program 6.6).

[GAMBAR 6.11: voucher dan pembayaran murid]

Gambar 6.11
Voucher dan Pembayaran Murid

Laporan progress pada Gambar 6.12 memuat tingkat, grafik nilai latihan,
riwayat tes, kehadiran, voucher, dan peringatan, sama dengan yang dilihat
guru.

[GAMBAR 6.12: laporan progress murid]

Gambar 6.12
Laporan Progress Murid

Halaman murid lainnya adalah menu Kelas, yang memuat pemesanan sesi
beserta riwayat kelas dan voucher, dan daftar latihan yang ditugaskan. Pada
halaman sebuah kelas murid hanya melihat nama teman sekelasnya, bukan data
kehadiran mereka. Setiap pemberitahuan ditulis dalam bahasa Indonesia dan
bahasa Inggris dan ditampilkan menurut bahasa yang dipilih pengguna. Di
atas daftar latihan terdapat Kuis, yaitu jalur kosakata per tingkat HSK
dengan sepuluh soal per level, dan soal latihan yang dijawab salah
dikumpulkan pada daftar Soal yang salah untuk diulang. Bagian tes yang
sedang dikerjakan tidak dapat ditinggalkan dengan tombol kembali, dan
aplikasi Android menolak tangkapan layar pada pemutar tes dan latihan.
Aplikasi Android juga menawarkan versi barunya sendiri dan memeriksa
berkasnya sebelum pemasangan.

## 6.2 Implementasi Program

Kode disusun seperti pada Tabel 6.2. Logika yang menentukan uang, nilai,
dan tingkat berada di Cloud Functions. Segmen program dikutip dari kode
produksi; baris yang diringkas ditandai `// ...`.

Tabel 6.2
Susunan Kode Sumber

| Folder atau berkas | Isi |
|---|---|
| lib/ | Aplikasi Flutter: pengalihan halaman menurut peran, halaman per fitur beserta ViewModel-nya, layanan Firebase, dan model data |
| functions/ | handlers/ (Cloud Functions per bidang), shared.js (penyiapan dan fungsi bantu bersama), index.js (penggabung), dan modul logika murni beserta pengujiannya |
| web/ | Halaman depan HTML (index.html, landing.js) serta berkas pembaca naskah dan penulis transkrip |
| firestore.rules, storage.rules | Aturan akses beserta pengujiannya di rules-tests/ |

### 6.2.1 Aturan Akses Firestore

Penjaga yang sebenarnya adalah Firestore Security Rules, karena aplikasi
dapat dilewati dengan memanggil Firestore langsung. Segmen Program 6.1
memuat tiga koleksi yang mewakili polanya.

Segmen Program 6.1
Aturan Akses exercise_results, schedules, dan voucher_history
01: match /schedules/{scheduleId} {
02:   allow read: if isApprovedUser();
03:   allow write: if false;
04: }
05: match /exercise_results/{resultId} {
06:   allow read: if isApprovedUser() && (
07:     resource == null ||
08:     resource.data.studentId == request.auth.uid ||
09:     readsAsStaff() ||
10:     isParentOf(resource.data.get('studentId', ''))
11:   );
12: }
13: match /voucher_history/{entryId} {
14:   // ... (baca: staf, murid itu sendiri, atau orang tuanya)
15:   allow write: if false;
16: }

Ketiga koleksi tidak dapat ditulis dari aplikasi, sehingga hanya fungsi
saveSchedule, finishExercise, dan closeSession yang menulisnya. Fungsi
readsAsStaff berlaku bagi admin dan guru, serta bagi akun pratinjau admin
yang sedang melihat aplikasi sebagai guru; akun pratinjau hanya dapat
membaca. Aturan ini diuji dengan 140 pengujian pada emulator.

### 6.2.2 Penjadwalan dan Penutupan Sesi

Pengecekan bentrok dari Algoritma 5.1 adalah dua fungsi murni pada
scheduling.js (Segmen Program 6.2).

Segmen Program 6.2
Fungsi overlaps dan conflicts
01: function overlaps(a, b, gapMinutes = 0) {
02:   const g = Number(gapMinutes) || 0;
03:   return a.startMinutes < b.endMinutes + g && b.startMinutes < a.endMinutes + g;
04: }
05: function conflicts(s, ctx) {
06:   const out = [];
07:   const gap = ctx.gapMinutes === undefined ? DEFAULTS.minGapMinutes : ctx.gapMinutes;
08:   // ... (ketersediaan guru)
09:   const live = (x) => x.active !== false && x.id !== s.id;
10:   for (const o of (ctx.teacherSchedules || []).filter(live)) {
11:     if (o.weekday === s.weekday && periodsOverlap(o, s) && overlaps(o, s, gap)) {
12:       // ... (out.push alasan bentrok guru)
13:     }
14:   }
15:   // ... (ruang diperiksa dengan cara yang sama)
16:   return out;
17: }

Fungsi saveSchedule memanggil conflicts di dalam transaksi yang mengunci
guru dan ruang (schedule_locks), sehingga dua jadwal yang bentrok tidak
dapat tersimpan bersamaan.

Pemotongan voucher yang konsisten berada di dalam fungsi closeSession;
Segmen Program 6.3 memuat inti transaksinya.

Segmen Program 6.3
Transaksi closeSession dan Kunci Idempoten voucher_history
01: return db.runTransaction(async (tx) => {
02:   const cur = await tx.get(ref);
03:   const s = cur.data() || {};
04:   const status = tday.effectiveStatus(s, Date.now());
05:   const started = Date.now() >= tday.atMs(s.sessionDate, s.startMinutes);
06:   const decision = tday.closeDecision(status, byAdmin || s.generated !== true, byAdmin && started);
07:   if (decision === "already-done") {
08:     return {status: "done", already: true, credited: 0, excused: 0, failed: []};
09:   }
10:   // ... (daftar hadir dan voucher terkait dibaca)
11:   for (const {ref: aRef, a, termId} of atts) {
12:     const st = tday.closeStatus(a, statuses[a.studentId], absentUsesSession);
13:     // ... (st = hadir, izin, alpa, atau removed; removed: pesanan dibatalkan tanpa buku besar)
14:     // ... (charged: voucher cukup dan sesi terpakai)
15:     tx.set(db.collection(VOUCHER_HISTORY).doc(`${ref.id}_${a.studentId}`), {
16:       // ... (kind, studentId, termId, sessionId, status, sessions, date)
17:     });
18:     tx.update(aRef, {attendanceStatus: st, sessionCredited: charged, closed: true,
19:       ...(usable ? {classTermId: termId} : {}),
20:       ...(hasBoard ? {onBoard: board[a.studentId] === true} : {})});
21:   }
22:   // ... (tx.update voucher; tx.set rekap guru)
23:   tx.update(ref, {status: "done", isConcluded: true, isOpen: false,
24:     concludedAt: FieldValue.serverTimestamp()});
25:   return {status: "done", credited, excused, removed, failed};
26: });

Semua berada dalam satu transaksi. Buku besar memakai id
sessionId_studentId dan sesi berstatus done langsung dikembalikan, sehingga
pemanggilan kedua tidak memotong voucher lagi. Sesi yang guru penggantinya
belum ditunjuk tetap dapat ditutup admin setelah jam mulainya lewat (baris
05 dan 06). Fungsi closeStatus
mengembalikan removed untuk murid yang tidak hadir bila aturan alpa memotong
sesi dimatikan.

### 6.2.3 Penilaian Latihan dan Tes

Pencocokan jawaban ketik dari Algoritma 5.4 berada pada typing_matcher.js
(Segmen Program 6.4).

Segmen Program 6.4
Normalisasi dan Pencocokan Hanzi
01: function normalizeHanzi(text) {
02:   let s = toHalfWidth(text);
03:   s = Array.from(s).map((ch) => CJK_PUNCT[ch] || ch).join("");
04:   s = s.replace(/\s+/g, "");
05:   s = s.replace(ENDING, "");
06:   return toSimplified(s);
07: }
08: function matchHanzi(answer, keys) {
09:   const typed = Array.from(normalizeHanzi(answer));
10:   if (!typed.length) return ZERO;
11:   let best = ZERO;
12:   for (const key of keyList(keys)) {
13:     const want = Array.from(normalizeHanzi(key));
14:     const d = levenshtein(typed, want);
15:     if (d === 0) return FULL;
16:     if (d === 1 && similarity(typed, want, d) >= 0.75) {
17:       best = {credit: 0.5, review: true, reason: "one_character"};
18:     }
19:   }
20:   return best;
21: }

Jarak nol berarti nilai penuh; jarak satu dengan kemiripan paling sedikit
0,75 (Rumus 2.1) berarti setengah nilai dan ditandai untuk guru.

Penilaian satu paket dilakukan fungsi finishExercise (Segmen Program 6.5),
yang dipanggil satu kali setelah semua soal dijawab.

Segmen Program 6.5
Fungsi finishExercise
01: exports.finishExercise = onCall(async (request) => {
02:   const {uid, profile, preview, sample} = await requireCaller(request, {preview: ["student"]});
03:   // ... (exerciseId, answers, dan submitId dari request.data)
04:   const resultRef = submitId ? results.doc(`${exerciseId}_${uid}_${submitId}`) : results.doc();
05:   if (!preview && submitId && (await resultRef.get()).exists) return savedPayload();
06:   const exercise = await loadAssignedPackage(exerciseId, uid, {sample});
07:   const items = await loadPackageItems(exercise);
08:   const scored = play.scoreAttempt(items, answers, {skipNoKey: true});
09:   // ... (akun pratinjau: hasil dikembalikan tanpa disimpan)
10:   const saved = await db.runTransaction(async (tx) => {
11:     let late = false;
12:     // ... (paket berwaktu: late dari jam server; jawaban terlambat dinilai 0)
13:     const status = result.open > 0 ? "pending_marking" : "final";
14:     // ... (tulis exercise_results dan exercise_answers; jawaban terbuka ke marking_items)
15:     return {...result, late, status, resultId: resultRef.id, attemptNo};
16:   });
17:   return {...saved, ...(await reviewExtras(items, saved.review, profile.level))};
18: });

Nomor kiriman (submitId) dibuat aplikasi satu kali untuk setiap pengerjaan,
sehingga kiriman yang terulang karena jaringan lambat mengembalikan hasil
yang sudah tersimpan dan tidak membuat hasil kedua. Soal yang kuncinya belum
diisi dilewati dan tidak dihitung. Hasil dengan jawaban terbuka berstatus
pending_marking sampai dinilai guru.
Tes simulasi HSK dinilai per bagian (Rumus 5.2). Hitungan menuju kenaikan
tingkat pada promotion.js (countsAt dan promotionState) mengikuti Algoritma
5.6.

### 6.2.4 Pembayaran Midtrans

Fungsi createInvoice mengambil harga dari server, lalu meminta token Snap
dengan server key dari Secret Manager. Tanda tangan notifikasi pembayaran
(SHA-512 dari order_id, status_code, gross_amount, dan server key)
diperiksa; yang salah ditolak (MT-02), yang sah memasuki transaksi pada
Segmen Program 6.6.

Segmen Program 6.6
Transaksi Pengkreditan Voucher dan creditDecision
01: function creditDecision(invoice, newStatus, grossAmount) {
02:   const status = (invoice || {}).status || "pending";
03:   // ... (tagihan yang sudah final atau dibuang: "ignore-final")
04:   if (!newStatus) return "no-change";
05:   if (newStatus !== "paid") return "flip";
06:   if (Math.round(Number(grossAmount)) !== Math.round(Number((invoice || {}).amount))) {
07:     return "amount-mismatch";
08:   }
09:   return "credit";
10: }
11: // di dalam midtransNotification (functions/handlers/payments.js):
12: await db.runTransaction(async (tx) => {
13:   const snap = await tx.get(invoiceRef);
14:   const invoice = snap.data() || {};
15:   const decision = payments.creditDecision(invoice, newStatus, grossAmount);
16:   if (decision === "ignore-final" || decision === "no-change") return;
17:   // ... (amount-mismatch: tidak dikreditkan, dicatat untuk admin)
18:   const termSnap = newStatus === "paid" ?
19:     await linkedTermSnap(tx, invoice, invoiceRef.id) : null;
20:   const code = newStatus === "paid" && opensVoucher(invoice, termSnap) ?
21:     await nextVoucherCode(tx) : null;
22:   tx.update(invoiceRef, {
23:     status: newStatus,
24:     ...(newStatus === "paid" ? {paidAt: FieldValue.serverTimestamp()} : {}),
25:   });
26:   if (newStatus !== "paid") return;
27:   credited = creditPaidInvoice(
28:       tx, invoiceRef, withPriceItem(invoice, pricing), termValidDays, termSnap, code,
29:   );
30: });

Status tagihan dan voucher ditulis dalam satu transaksi, sehingga tidak ada
tagihan lunas tanpa voucher; notifikasi yang terkirim dua kali (MT-03)
berhenti pada ignore-final. Voucher yang sudah terkait dengan tagihan dipakai
ulang (linkedTermSnap), dan voucher baru memperoleh kodenya dari penghitung
bulanan di dalam transaksi yang sama (nextVoucherCode), sehingga satu tagihan
tidak pernah menghasilkan dua voucher atau dua kode yang sama. Lima peringatan laporan progress pada fungsi
warningsOf di progress.js mengikuti Algoritma 5.8.
