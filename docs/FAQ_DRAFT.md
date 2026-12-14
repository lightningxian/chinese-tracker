# Questions section for the front page

**Live since v0.1.83 (2026-12-14).** The owner answered the open points: no
trial class; 13 or older, or the first year of middle school; bring a pencil
case and the books and material we gave; the 2 months start at the first class.
The final words are in `web/index.html` (`#faq`), `web/landing_id.js` and
`lib/features/landing/landing_faq.dart`. The draft below is kept for history.

## The draft

### 1. Is there a trial class? · YOU DECIDE

| English | Indonesian |
|---|---|
| **Is there a trial class?** | **Apakah ada kelas percobaan?** |
| A: Yes. Send us a message on WhatsApp and we will find a time for you. | A: Ada. Kirim pesan lewat WhatsApp dan kami carikan waktunya. |
| B: There is no trial class, but you are welcome to visit the centre and ask questions first. | B: Tidak ada kelas percobaan, tetapi Anda boleh datang dan bertanya dulu di tempat kami. |

### 2. Who can join? · YOU DECIDE (the age)

| English | Indonesian |
|---|---|
| **Who can join?** | **Siapa yang bisa ikut?** |
| Students aged 13 and above, and adults. No Mandarin needed to start. | Siswa mulai usia 13 tahun dan orang dewasa. Tidak perlu bisa Mandarin dulu. |

### 3. Which level should I start at? · OK

| English | Indonesian |
|---|---|
| **Which level should I start at?** | **Saya mulai dari level berapa?** |
| New to Mandarin? You start at HSK 1. If you have learned before, take a short placement test at the centre. | Baru belajar Mandarin? Mulai dari HSK 1. Kalau sudah pernah belajar, ikuti tes penempatan singkat di tempat kami. |

### 4. How big are the classes? · OK

| English | Indonesian |
|---|---|
| **How big are the classes?** | **Berapa siswa dalam satu kelas?** |
| 6 to 8 students. Each student works on material for their own level. | 6 sampai 8 siswa. Setiap siswa belajar dengan materi sesuai levelnya. |

### 5. What if I can't come to a class? · OK in the app, please confirm

| English | Indonesian |
|---|---|
| **What if I can't come to a class?** | **Bagaimana kalau saya tidak bisa datang?** |
| Cancel in the app before the class starts. Your session is kept, and you can book another day before your package ends. If you don't come and don't tell us, the session is used. | Batalkan di aplikasi sebelum kelas mulai. Sesi Anda tidak terpakai, dan Anda bisa memesan hari lain selama paket masih berlaku. Kalau tidak datang tanpa kabar, sesi tetap terpakai. |

### 6. How long can I use my sessions? · OK

| English | Indonesian |
|---|---|
| **How long can I use my sessions?** | **Berapa lama sesi saya berlaku?** |
| 2 months. Sessions you don't use in that time are lost. They can't be refunded or given to another student. | 2 bulan. Sesi yang tidak dipakai dalam waktu itu hangus, tidak bisa diuangkan, dan tidak bisa dipindahkan ke siswa lain. |

### 7. How do I pay? · OK (owner 2026-12-14)

| English | Indonesian |
|---|---|
| **How do I pay?** | **Bagaimana cara membayar?** |
| Cash at the centre or bank transfer. Please pay in full before the first class. | Tunai di tempat kami atau transfer bank. Mohon lunas sebelum kelas pertama. |

### 8. What should I bring? · YOU DECIDE

| English | Indonesian |
|---|---|
| **What should I bring?** | **Apa yang perlu dibawa?** |
| Your HSK book, a notebook and a pencil. You can buy the book at the centre. | Buku HSK, buku tulis, dan pensil. Bukunya bisa dibeli di tempat kami. |

### 9. Can parents follow the progress? · OK

| English | Indonesian |
|---|---|
| **Can parents follow the progress?** | **Apakah orang tua bisa memantau?** |
| Yes. With a free parent account in the app you see attendance, scores and bills. | Bisa. Dengan akun orang tua gratis di aplikasi, Anda melihat kehadiran, nilai, dan tagihan. |

## Found while writing: the front page disagrees with itself

1. **"Pay online … through Midtrans" is shown twice.** The owner decided on
   2026-12-10 that the centre takes no real payments through Midtrans (it
   stays in test mode for the thesis). Visitors are promised something that
   does not work. **Fixed in v0.1.82** (owner: "Yes, change it").
2. **Age.** The top says "kids, teens and adults", the prices say "aged 13
   and above". Flyer (2026-11-16): 13 or older. **Fixed in v0.1.83.**
3. **The 2 months.** The price cards say "from the first class". The app
   counts from the day of payment when a payment creates the voucher.
   **Fixed in v0.1.83** (with the functions deploy).
4. **Class times.** The price section shows other times than the December
   notice.
