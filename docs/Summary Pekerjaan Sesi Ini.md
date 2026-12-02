# Ringkasan Pekerjaan — Proyek Data Tarif RCEP

Dokumen ini merangkum seluruh proses yang sudah dikerjakan dalam sesi ini, dari eksplorasi sumber data sampai file-file final yang siap dipakai untuk analisis.

---

## 1. Eksplorasi Sumber Data Tarif

- **WITS API/Web** dieksplorasi untuk data tarif MFN/preferensial (dataset `TARIFF_TRAINS`), berhasil tarik contoh HS06 untuk beberapa negara ASEAN+1 — tapi ditemukan **WITS tidak punya data RCEP sama sekali**, dan cakupan tarif applied-nya mentok di 2021.
- Dicoba juga **MacMap (ITC)** — hasilnya sama, mentok di 2021.
- Dijelaskan perbedaan jenis tarif: **MFN vs AHS (Applied) vs Preferential vs Bound**, dan bedanya **Simple Average vs Weighted Average vs Standard Deviation vs Min/Max Rate vs Domestic/International Peak vs Binding Coverage**.
- Ditemukan file **bulk WITS AHS** (`DataJobID-3130669...csv`, 2,68 juta baris) di folder pengguna yang datanya sampai **2023** — lebih lengkap dari API/web langsung.

## 2. Download Jadwal Tarif Resmi RCEP

- Berhasil menemukan dan mengunduh **35 file Excel "Schedule of Tariff Commitments"** resmi dari situs **DFAT Australia** (mencakup semua 15 negara RCEP kecuali Singapura yang tidak punya jadwal terpisah).
- Juga diunduh **25 file pendukung**: Headnote per negara, Appendix Tariff Differentials, General Notes, dan Malaysia TRQ.
- Sempat ada kendala jaringan (curl/PowerShell gagal akses file tertentu) — diatasi dengan `fetch()` langsung dari Browser pane, hasilnya di-encode base64 lalu didekode jadi file asli.
- Semua file disimpan di `RCEP Tariff Schedules/`.

## 3. Compile Data Staging RCEP (Tahap 1 & 2)

- **Tahap 1**: 35 file Excel dibaca dan digabung jadi satu **panel panjang** (`rcep_staging_hsline`) — satu baris per (negara, mitra, kode HS-line, tahun).
- **Tahap 2**: diagregasi ke level **HS6** (`rcep_staging_hs6`) — rata-rata sederhana antar kode HS-line di bawah satu HS6, plus file terpisah untuk baris yang dikecualikan (`rcep_excluded_lines`, ditandai `"U"` di jadwal asli).
- **Dua bug ditemukan dan diperbaiki** di versi pertama:
  1. Angka catatan kaki nempel ke tarif teks (contoh: `"30%2"` salah terbaca jadi 302% alih-alih 30%).
  2. Baris sub-heading kosong ikut terhitung sebagai baris tarif riil.
- **Filipina digabung**: file `Common Concession` + 4 file `_override` disatukan jadi 6 mitra bersih (ASEAN, Australia, China, Jepang, Korea, New Zealand), konsisten dengan format negara lain.

## 4. Audit Menyeluruh

Dilakukan berkali-kali sepanjang sesi, mencakup:
- Pengecekan pemetaan tahun (`year_n → calendar_year`) sesuai EIF tiap negara (2022 untuk 13 negara, 2023 untuk Indonesia & Filipina).
- Verifikasi kelengkapan struktural (36 kombinasi reporter-partner, tidak ada kode HS yang kepotong angka nol depannya).
- Cross-check manual matematika agregasi terhadap sumber mentah, termasuk kasus tarif ekstrem Korea (554,8% untuk oats) yang **terverifikasi sebagai data asli**, bukan bug.
- **Bug kedua ditemukan** (di file wide, dijelaskan di bagian 7): `baseline_pct` sempat salah dihitung (dibobot jumlah tahun staging, bukan rata-rata sederhana per kode HS-line) — sudah diperbaiki, terbukti mengubah 1.736 baris.

## 5. Konversi Semua File ke Format Stata (.dta)

Setiap file CSV yang dibuat juga disediakan versi `.dta`, dengan perhatian khusus pada:
- Kolom kode HS (`hs6`, `hs_code_raw`) **dipaksa sebagai teks**, bukan angka, supaya kode HS chapter 01-09 tidak kehilangan angka nol di depan (bug ini sempat terjadi di percobaan pertama, sudah diperbaiki).
- Untuk file besar (jutaan baris), dipakai tipe data hemat memori (`category`, `float32`, `int32`) supaya proses konversi tidak macet.

## 6. Tahap 3 — Join dengan Data WITS AHS

- Baris `partner_group = "ALL"` / `"ASEAN"` di-**expand** jadi bilateral penuh (satu baris per mitra riil) sebelum digabung dengan WITS.
- Nama negara diselaraskan (`Korea → Korea, Rep.`, `Laos → Lao PDR`).
- Awalnya cuma tarik `Simple Average`, lalu diperluas menarik **semua 10 metrik WITS** (Simple/Weighted Average, Std Dev, Min/Max, Total Lines, Domestic/International Peaks, Import Value, Binding Coverage).
- Match rate dengan WITS cuma **~2,4%** — dijelaskan sebabnya: WITS cuma sampai 2023 sementara staging RCEP sampai 2057, dan bahkan di tahun yang overlap (2022-2023) tidak semua kombinasi tercatat di WITS (karena WITS cuma catat yang benar-benar ada transaksi/dilaporkan).

## 7. Harmonisasi Kode HS (H4/H5/H6)

- Ditemukan data WITS memakai **3 revisi HS berbeda** (H4=HS2012, H5=HS2017, H6=HS2022) tercampur.
- Diputuskan **harmonisasi ke H4**, karena RCEP sendiri berbasis HS2012 secara native (sesuai General Notes resmi RCEP).
- Diunduh **tabel korelasi resmi UNSD** (HS2017→HS2012 dan HS2022→HS2012), dan diterapkan ke seluruh data WITS (2,68 juta baris): 16,8% sudah H4, 65,4% dikonversi dari H5, 17,7% dari H6, cuma 0,04% gagal termapping.

## 8. File Wide-Format Baru

- Dibuat `rcep_wits_wide` (980.168 baris × 60 kolom): satu baris per (reporter, partner, HS6), dengan metrik WITS 2022/2023 dan staging RCEP (`baseline`, `year_1` s.d. `year_36`) dilebarkan jadi kolom.
- Ditemukan dan diperbaiki bug `baseline_pct` (lihat bagian 4), diverifikasi ulang setelah perbaikan.
- Dikonfirmasi staging terpanjang adalah **36 tahun** (China→Korea), diverifikasi langsung dari header Excel aslinya.

## 9. File Snapshot RCEP-Only

- Dibuat `rcep_snapshot_2023_2030_end` (980.168 baris × 7 kolom): murni data RCEP tanpa WITS, isinya tarif di tahun **2023**, **2030**, dan **tahun staging terakhir** (`rate_end` + `end_year_calendar`), dengan pemetaan tahun yang **sadar-EIF** (beda untuk Indonesia/Filipina vs 13 negara lain).
- Diurutkan ulang berdasarkan reporter → partner → hs6 untuk kemudahan baca.
- Dikonfirmasi kombinasi yang 100% dikecualikan (`"U"`) memang tidak masuk file ini maupun file wide (6.103 dari 192.571 total kombinasi) — tercatat terpisah di `rcep_excluded_lines`.

## 10. Dokumentasi

- Dibuat **Handbook RCEP.docx** — dokumentasi kolom untuk semua file `.dta` utama, termasuk penjelasan metrik AHS lengkap dengan rumus (format OOXML native, Times New Roman 12pt, spacing 1,5), dan kolom "Sumber" (RCEP/WITS/Dihitung sendiri) di tiap tabel.

---

## Daftar File Final di `G:\My Drive\RCEP\`

| File | Isi |
|---|---|
| `RCEP Tariff Schedules/` | 60 file sumber (35 Schedule + 25 pendukung) dari DFAT |
| `HS Correlation Tables/` | 2 tabel korelasi resmi UNSD (H5→H4, H6→H4) |
| `rcep_staging_hsline.csv` / `.dta` | Panel panjang, per kode HS-line per tahun (8,16 juta baris) |
| `rcep_staging_hs6.csv` / `.dta` | Agregat HS6 per tahun (4,33 juta baris) |
| `rcep_excluded_lines.csv` / `.dta` | Daftar kode HS yang dikecualikan (17.498 baris) |
| `rcep_wits_joined.csv` / `.dta` | Gabungan RCEP + semua metrik WITS, format panjang (21,4 juta baris) |
| `rcep_wits_wide.csv` / `.dta` | Format lebar: RCEP staging + WITS 2022/2023 per kolom (980.168 baris) |
| `rcep_snapshot_2023_2030_end.csv` / `.dta` | RCEP saja: snapshot 2023, 2030, akhir staging (980.168 baris) |
| `Handbook RCEP.docx` | Dokumentasi lengkap struktur kolom semua file `.dta` |

---

## Catatan Metodologis Penting (untuk diingat)

1. **Delta (AHS − RCEP staged) belum dihitung otomatis** di file wide — perlu pemetaan `year_N` yang sadar-EIF per reporter kalau mau dihitung manual (dijelaskan di sesi, belum dieksekusi jadi kolom).
2. **Match rate WITS rendah (~2,4%)** adalah keterbatasan struktural (cakupan tahun WITS vs RCEP), bukan bug pemrosesan.
3. **Base rate RCEP** sempat salah dihitung sekali (bug baseline_pct) — sudah diperbaiki dan diverifikasi, tapi jadi pengingat untuk selalu audit ulang tiap agregasi baru sebelum dipakai analisis serius.
