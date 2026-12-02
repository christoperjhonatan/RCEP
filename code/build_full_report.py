# -*- coding: utf-8 -*-
"""Laporan lengkap: Metodologi + Hasil & Interpretasi + Lampiran, gaya
narasi mengikuti draf kajian RCEP kolega (methodology-first, hasil per-tabel
dengan diskusi, implikasi, referensi, lampiran). Persamaan native OOXML (docxkit
equation()). Tidak ada underscore di teks -- nama variabel ditulis deskriptif,
notasi matematis pakai subscript OOXML asli. Istilah Inggris dicetak miring
via *...* (dirender _runs()); tanda pisah "--" dihindari, diganti kalimat
yang mengalir atau em dash asli."""
import docxkit as k
import pandas as pd
import numpy as np
from rtf_table_parser import parse_rtf_tables
from docx.shared import Pt

COUNTRY_NAME = {
    "IDN": "Indonesia", "BRN": "Brunei Darussalam", "KHM": "Kamboja", "LAO": "Laos",
    "MYS": "Malaysia", "MMR": "Myanmar", "PHL": "Filipina", "SGP": "Singapura",
    "THA": "Thailand", "VNM": "Vietnam", "AUS": "Australia", "CHN": "Tiongkok",
    "JPN": "Jepang", "KOR": "Korea Selatan", "NZL": "Selandia Baru",
}

HS2_NAME = {
    "01": "Hewan hidup", "02": "Daging dan jeroan", "03": "Ikan dan krustasea",
    "04": "Susu, telur, madu", "05": "Produk hewani lainnya", "06": "Tanaman hidup",
    "07": "Sayuran", "08": "Buah-buahan", "09": "Kopi, teh, rempah",
    "10": "Serealia (biji-bijian)", "11": "Produk industri penggilingan",
    "12": "Biji dan buah minyak", "13": "Getah dan resin", "14": "Bahan anyaman nabati",
    "15": "Lemak dan minyak hewani/nabati", "16": "Olahan daging/ikan",
    "17": "Gula dan kembang gula", "18": "Kakao dan olahannya",
    "19": "Olahan serealia, tepung", "20": "Olahan sayuran/buah",
    "21": "Olahan pangan lainnya", "22": "Minuman, spiritus, cuka",
    "23": "Residu industri pangan, pakan ternak", "24": "Tembakau",
    "25": "Garam, belerang, batu, semen", "26": "Bijih logam, terak, abu",
    "27": "Bahan bakar mineral, minyak bumi", "28": "Kimia anorganik",
    "29": "Kimia organik", "30": "Produk farmasi", "31": "Pupuk",
    "32": "Ekstrak penyamak/pewarna, cat", "33": "Minyak atsiri, kosmetik",
    "34": "Sabun, lilin, bahan pembersih", "35": "Zat albuminoid, perekat, enzim",
    "36": "Bahan peledak, korek api", "37": "Produk fotografi",
    "38": "Produk kimia lainnya", "39": "Plastik dan barangnya",
    "40": "Karet dan barangnya", "41": "Kulit mentah dan kulit samak",
    "42": "Barang dari kulit", "43": "Bulu berbulu (fur)",
    "44": "Kayu dan barang dari kayu", "45": "Gabus dan barangnya",
    "46": "Barang anyaman dari jerami", "47": "Pulp kayu, kertas daur ulang",
    "48": "Kertas dan karton", "49": "Buku, media cetak", "50": "Sutra",
    "51": "Wol, bulu hewan halus", "52": "Kapas", "53": "Serat tekstil nabati lainnya",
    "54": "Filamen buatan", "55": "Serat stapel buatan", "56": "Wadding, felt, tali",
    "57": "Karpet", "58": "Kain tenun khusus, bordir",
    "59": "Kain tekstil dilapisi/diresapi", "60": "Kain rajutan",
    "61": "Pakaian rajutan", "62": "Pakaian bukan rajutan",
    "63": "Barang tekstil jadi lainnya", "64": "Alas kaki", "65": "Tutup kepala",
    "66": "Payung, tongkat", "67": "Bulu unggas olahan",
    "68": "Barang dari batu, semen, mika", "69": "Produk keramik",
    "70": "Kaca dan barang dari kaca", "71": "Mutiara, perhiasan, logam mulia",
    "72": "Besi dan baja", "73": "Barang dari besi/baja", "74": "Tembaga dan barangnya",
    "75": "Nikel dan barangnya", "76": "Aluminium dan barangnya",
    "78": "Timbal dan barangnya", "79": "Seng dan barangnya",
    "80": "Timah dan barangnya", "81": "Logam dasar lainnya",
    "82": "Perkakas dari logam dasar", "83": "Barang lain dari logam dasar",
    "84": "Mesin dan pesawat mekanik", "85": "Mesin/peralatan elektrik",
    "86": "Lokomotif, kereta api", "87": "Kendaraan bermotor",
    "88": "Pesawat udara, kendaraan luar angkasa", "89": "Kapal dan perahu",
    "90": "Instrumen optik, medis, presisi", "91": "Jam dan arloji",
    "92": "Alat musik", "93": "Senjata dan amunisi", "94": "Furnitur, lampu",
    "95": "Mainan, permainan, olahraga", "96": "Barang lain-lain",
    "97": "Barang seni, koleksi, antik",
}

def hs2_label(code):
    return f"HS {code} - {HS2_NAME.get(code, 'tidak teridentifikasi')}"

def fmt(x):
    return f"{x:.4f}" if pd.notna(x) else ""

def sig(p):
    if pd.isna(p): return ""
    if p < 0.01: return "***"
    if p < 0.05: return "**"
    if p < 0.10: return "*"
    return ""

d = k.new_doc()

# ==============================================================================
# JUDUL
# ==============================================================================
p = d.add_paragraph()
r = p.add_run("Metodologi dan Hasil Estimasi: Dampak RCEP terhadap Perdagangan dan Investasi Langsung Indonesia")
r.bold = True; r.font.size = Pt(16); r.font.name = k.FONT
p.alignment = k.WD_ALIGN_PARAGRAPH.CENTER
d.add_paragraph()

# ==============================================================================
# 1. MODEL DAN DATA YANG DIGUNAKAN
# ==============================================================================
k.bab(d, "1. Model dan Data yang Digunakan")
d.add_paragraph()

k.sub(d, "1.1 Strategi Identifikasi")
k.body(d, "Regional Comprehensive Economic Partnership (RCEP) mulai berlaku bagi sebagian besar anggota pada 1 Januari 2022, dan bagi Indonesia sendiri baru pada 2 Januari 2023. Sebelum RCEP berdiri, Indonesia sesungguhnya sudah memiliki jaringan perjanjian dagang preferensial dengan hampir seluruh mitra RCEP, mulai dari ASEAN Free Trade Area (AFTA) hingga skema ASEAN+1 dengan Tiongkok, Korea, Jepang, serta Australia dan Selandia Baru, ditambah perjanjian bilateral seperti IJEPA dan IA-CEPA. Kondisi inilah yang menimbulkan persoalan identifikasi yang juga dihadapi kajian-kajian sejenis: **perlakuan RCEP tidak dapat disederhanakan menjadi satu *dummy* biner “sudah/belum RCEP”**, sebab bagi banyak pasangan produk dan mitra, preferensi tarif yang ditawarkan RCEP sebagian besar hanya mengulang apa yang sudah tersedia lewat skema lama. Karena hampir seluruh mitra dagang RCEP Indonesia sudah terikat perjanjian preferensial sebelum RCEP berlaku, *dummy* perjanjian dagang konvensional tidak informatif untuk mendefinisikan perlakuan, sebab intensitas preferensi yang benar-benar baru dari RCEP berbeda-beda antarproduk, mitra, dan tahun.")
k.body(d, "Mengikuti kerangka perlakuan kontinu Callaway, Goodman-Bacon, dan Sant’Anna (2024), perlakuan pada laporan ini didefinisikan sebagai **margin preferensi riil**, yaitu selisih antara tarif yang berlaku sebelum RCEP dan tarif berjadwal RCEP, bukan sekadar status keanggotaan semata. Laporan ini menyusun estimasi dampak RCEP pada dua sisi sekaligus, yaitu perdagangan barang Indonesia pada level enam digit Harmonized System (HS6) dan posisi investasi langsung asing (FDI) yang masuk ke 15 negara anggota RCEP, memakai kerangka identifikasi yang selaras pada kedua sisi sehingga temuannya dapat dibaca sebagai satu kesatuan bukti yang saling menguatkan.")
d.add_paragraph()
k.equation(d, r"\text{dose}_{ijt} = \tau^{terapan}_{ijt} - \tau^{RCEP}_{ijt}", number=1)
k.body(d, "dengan i menyatakan produk (HS6), j menyatakan pasar atau mitra dagang, dan t menyatakan tahun. Dua versi dosis dipakai sebagai pasangan uji ketahanan satu sama lain: versi taktersensor mempertahankan tanda asli selisih tersebut, termasuk saat bernilai negatif ketika tarif RCEP justru lebih tinggi dari tarif lama, sedangkan versi tersensor memaksa nilai negatif menjadi nol, dengan asumsi eksportir tidak akan beralih skema apabila RCEP tidak lebih menguntungkan.")

k.sub(d, "1.2 Model Empiris: Perdagangan")
k.body(d, "Estimasi utama menggunakan Poisson Pseudo Maximum Likelihood (PPML) untuk mengatasi nilai nol pada data perdagangan sekaligus heteroskedastisitas yang umum dijumpai pada model gravitasi. Mengikuti Larch dan Yotov (2025), model menyertakan efek tetap tiga arah guna menyerap heterogenitas, baik yang tidak berubah maupun yang berubah antarwaktu.")
d.add_paragraph()
k.equation(d, r"E[X_{ijt}] = \exp(\beta \cdot \text{dose}_{ijt} + \gamma_{ij} + \delta_{it} + \theta_{jt})", number=2)
k.body(d, "dengan X menyatakan nilai ekspor, γ (gamma) menyerap karakteristik dasar tiap pasangan produk dan mitra, δ (delta) menyerap guncangan spesifik satu produk yang sama bagi seluruh mitra pada tahun tertentu, dan θ (theta) menyerap guncangan spesifik satu mitra yang sama bagi seluruh produk, misalnya ketika terjadi resesi di satu negara mitra tertentu. Untuk menelusuri dinamika efek RCEP dari waktu ke waktu, dosis kemudian diinteraksikan dengan indikator tahun dalam kerangka *event study*, dengan tahun 2022 sebagai basis pembanding.")
d.add_paragraph()
k.equation(d, r"E[X_{ijt}] = \exp\Big(\textstyle\sum_{s \neq 2022} \beta_s (\text{dose}_{ij}\times \mathbb{1}\{t=s\}) + \gamma_{ij} + \delta_{it} + \theta_{jt}\Big)", number=3)
k.body(d, "dengan s menyatakan tahun kalender (huruf berbeda dari τ pada Persamaan (1) dipakai di sini secara sengaja, supaya tidak tertukar antara “tahun” dan “tarif”), dan β~s~ adalah koefisien interaksi dosis dengan tahun s. **Spesifikasi inilah yang sekaligus menjadi uji tren paralel utama pada laporan ini**: apabila koefisien β~s~ pada tahun-tahun sebelum 2022 tidak berbeda signifikan dari nol, maka tidak ada indikasi bahwa kelompok dengan dosis RCEP lebih tinggi sudah bergerak berbeda arah sebelum perlakuan berlangsung, sehingga interpretasi kausal atas efek pascaperlakuan menjadi lebih dapat dipercaya.")
k.body(d, "Selanjutnya, untuk memahami mekanisme di balik angka agregat, dampak juga didekomposisi menjadi margin ekstensif, yaitu kemungkinan suatu produk mulai atau berhenti diperdagangkan, dan margin intensif, yaitu besaran nilai perdagangan pada pasangan yang memang sudah aktif berdagang. Perlu dicatat bahwa dekomposisi ini diestimasi lewat dua model linear terpisah, bukan pecahan aritmetika dari koefisien PPML pada Persamaan (2), sehingga angka pada kedua model tersebut tidak harus saling menjumlah menjadi efek agregat.")
d.add_paragraph()
k.equation(d, r"Y_{ijt} = \beta \cdot \text{dose}_{ijt} + \gamma_{ij} + \delta_{it} + \theta_{jt}", number=4)
k.body(d, "dengan Y berupa indikator ekspor lebih dari nol untuk mengukur margin ekstensif melalui model probabilitas linear, atau logaritma ekspor pada sel yang nilainya sudah positif untuk mengukur margin intensif.")
k.body(d, "Untuk melihat efek RCEP pada tiap negara anggota, PPML dilengkapi estimasi per negara yang menyatukan gagasan kelompok pembanding sintetis dari *Synthetic Difference-in-Differences* (SDID; Arkhangelsky, Athey, Hirshberg, Imbens, dan Wager, 2021) dengan desain dosis kontinu dan *staggered* yang sama seperti Persamaan (1) hingga (3). Tiap dari 15 negara RCEP bergiliran menjadi negara asal, dan sampel donor dibentuk seperti pada SDID: hanya mitra dagang dengan rerata nilai ekspor minimal satu juta dolar AS yang dipertahankan, disertai pemeriksaan pra-tren tersendiri. Berbeda dari SDID baku yang memakai penanda perlakuan biner dengan satu tanggal perlakuan bersama, **perlakuan di sini diukur sebagai margin preferensi tarif riil, dan tahun mulai perlakuan mengikuti tanggal efektif RCEP negara asal masing-masing** (Lampiran 1). Command SDID biner resmi tetap dijalankan, tetapi hanya sebagai pembanding silang. Uji tren paralel utama tetap dilakukan lewat *event study* pada Persamaan (3).")
d.add_paragraph()
k.equation(d, r"Y_{pt} = \alpha_p + \lambda_t + \rho\,\big(\text{dose}_{pt}\times \mathbb{1}\{t \geq g_h\}\big) + \varepsilon_{pt}", number=5)
k.body(d, "dengan Y menyatakan logaritma satu ditambah nilai ekspor negara asal h ke mitra p pada tahun t, α~p~ efek tetap mitra, λ~t~ efek tetap tahun, g~h~ tahun efektif RCEP bagi negara asal h, dan dose~pt~ margin preferensi tarif riil dari Persamaan (1) yang dirata-ratakan lintas produk untuk mitra p pada tahun t. Koefisien ρ (rho) menyatakan perubahan logaritma ekspor untuk setiap kenaikan satu poin persentase margin preferensi, dan galat baku dikelompokkan pada level mitra. Persamaan ini diestimasi terpisah untuk tiap negara asal dan untuk kedua versi dosis, taktersensor dan tersensor. Simbol ρ dipakai di sini, dan bukan τ, semata agar tidak tertukar dengan τ pada Persamaan (1) yang bermakna tarif.")

k.sub(d, "1.3 Model Empiris: Investasi Langsung Asing (FDI)")
k.body(d, "Bagi FDI, perlakuan bersifat bertahap atau *staggered* karena tanggal RCEP mulai berlaku berbeda antarnegara: sepuluh negara sudah mulai pada 1 Januari 2022, Korea menyusul pada 1 Februari 2022, Malaysia pada 18 Maret 2022, sedangkan Indonesia, Filipina, dan Myanmar baru bergabung efektif pada semester pertama 2023. Karena preferensi RCEP bagi sepasang negara pelapor dan mitra baru aktif setelah kedua pihak meratifikasi, tahun perlakuan tiap pasangan didefinisikan sebagai tahun terbesar di antara tanggal efektif kedua negara tersebut. Estimasi memakai estimator kelompok-waktu Callaway dan Sant’Anna (2021), yang membandingkan tiap kelompok kohort perlakuan dengan kelompok yang belum diperlakukan tanpa mencampur efek antarkohort seperti yang lazim terjadi pada regresi dua arah konvensional.")
d.add_paragraph()
k.equation(d, r"ATT(g,t) = E\big[Y_t(g) - Y_t(0) \mid G_g = 1\big]", number=6)
k.body(d, "dengan g menyatakan kohort tahun mulai perlakuan suatu pasangan negara, t menyatakan tahun kalender, dan G sebagai penanda keanggotaan kohort tersebut. Efek agregat maupun efek dinamis per periode relatif terhadap tahun perlakuan diperoleh dengan merata-ratakan ATT(g,t) di atas mengikuti bobot ukuran kohort.")
k.body(d, "Sebagai pelengkap, hubungan dosis-respons turut diuji memakai margin preferensi tarif riil yang logikanya sama dengan Persamaan (1). Sebagai uji ketahanan utama, guncangan makro spesifik negara-tahun diserap lewat efek tetap tiga arah, yaitu pasangan negara, pelapor dikali tahun, dan mitra dikali tahun, mengikuti semangat Nagengast dan Yotov (2025) yang menekankan pentingnya mengendalikan guncangan agregat yang kebetulan berimpit dengan waktu perlakuan.")
d.add_paragraph()
k.equation(d, r"\text{ln}(FDI_{rct}) = \beta_1\, Post_{rct} + \beta_2\,(Post_{rct}\times \text{dose}_{rc}) + \gamma_{rc} + \delta_{rt} + \theta_{ct}", number=7)
k.body(d, "dengan r menyatakan negara pelapor selaku penerima investasi, c menyatakan negara mitra asal investasi, β₁ adalah efek rata-rata RCEP secara umum tanpa memperhitungkan besaran preferensi tarif, dan β₂ adalah koefisien yang menjadi perhatian utama karena menangkap hubungan dosis-respons, yaitu apakah pasangan negara dengan margin preferensi tarif lebih besar juga mengalami kenaikan posisi FDI yang lebih besar setelah RCEP berlaku. Adapun γ (gamma) menyerap karakteristik dasar tiap pasangan negara, sedangkan δ (delta) dan θ (theta) masing-masing menyerap guncangan tahunan spesifik negara pelapor dan negara mitra. Notasi ln di sini merujuk pada transformasi logaritmik yang tetap terdefinisi saat posisi investasi bernilai negatif (ketika posisi neto berupa utang) maupun nol, berbeda dari logaritma natural baku yang tidak terdefinisi pada kedua kondisi tersebut.")

k.sub(d, "1.4 Data dan Sumber")
k.body(d, "Data perdagangan bersumber dari UN Comtrade pada level HS6 untuk seluruh mitra dagang Indonesia, periode 2016 hingga 2025, digabung dengan data tarif dari WITS yang mencerminkan tarif terapan sebelum RCEP, serta jadwal tarif resmi RCEP dari Kementerian Perdagangan RI yang mencakup dokumen *General Notes* dan lampiran skedul tarif per negara. Data posisi FDI bersumber dari International Monetary Fund *Direct Investment Positions by Counterpart Economy*, yang dahulu dikenal sebagai *Coordinated Direct Investment Survey* (CDIS), mencakup 15 negara anggota RCEP sebagai pelapor terhadap seluruh negara mitra, periode 2017 hingga 2024, dengan indikator posisi masuk neto seluruh instrumen keuangan. Kontrol gravitasi seperti jarak, kontiguitas, kesamaan bahasa, hubungan kolonial, dan produk domestik bruto bersumber dari basis data Gravity CEPII, sedangkan status perjanjian dagang lain yang sudah ada sebelum RCEP bersumber dari basis data Mario Larch’s Regional Trade Agreements.")

k.sub(d, "1.5 Operasionalisasi Variabel")
d.add_paragraph()
k.vartable(d, "M1", "Operasionalisasi variabel penelitian",
    ["Variabel", "Definisi", "Satuan/Skala", "Sumber"],
    [
        ("Variabel Keluaran", [
            ["Nilai ekspor", "Nilai ekspor Indonesia per sel produk, mitra, dan tahun", "USD", "UN Comtrade"],
            ["Status ekspor", "Indikator ekspor terjadi (lebih dari nol) pada sel tersebut, dipakai untuk margin ekstensif", "0/1", "diturunkan dari nilai ekspor"],
            ["Logaritma ekspor", "Logaritma nilai ekspor, hanya untuk sel dengan ekspor positif, dipakai untuk margin intensif", "ln(USD)", "diturunkan dari nilai ekspor"],
            ["Posisi FDI masuk", "Posisi investasi langsung asing masuk; transformasi ln (tetap terdefinisi untuk nilai negatif/nol) dipakai di estimasi", "juta USD", "IMF DIP (dahulu CDIS)"],
        ]),
        ("Variabel Perlakuan (Dosis)", [
            ["Dosis taktersensor", "Selisih tarif terapan dan tarif berjadwal RCEP, tanda asli dipertahankan", "poin persentase", "WITS + skedul tarif RCEP"],
            ["Dosis tersensor", "Sama seperti taktersensor, namun nilai negatif dipaksa menjadi nol", "poin persentase", "diturunkan"],
            ["Dosis FDI", "Rata-rata margin preferensi tarif RCEP lintas produk untuk sepasang negara", "poin persentase", "panel tarif-dagang gabungan"],
        ]),
        ("Variabel Perlakuan (Waktu, FDI)", [
            ["Tahun efektif RCEP", "Tahun RCEP mulai berlaku efektif bagi suatu negara", "tahun kalender", "General Notes RCEP Secretariat"],
            ["Status pasca-perlakuan", "Bernilai satu jika tahun pengamatan sudah mencapai tahun efektif RCEP bagi pasangan negara", "0/1", "diturunkan"],
        ]),
        ("Efek Tetap dan Kontrol", [
            ["Efek tetap produk-mitra", "Menyerap karakteristik dasar tiap sel yang tidak berubah antarwaktu", "kategorikal", "diturunkan"],
            ["Efek tetap produk-tahun", "Menyerap guncangan spesifik satu produk bagi seluruh mitra", "kategorikal", "diturunkan"],
            ["Efek tetap mitra-tahun", "Menyerap guncangan spesifik satu mitra bagi seluruh produk", "kategorikal", "diturunkan"],
            ["Efek tetap pelapor/mitra-tahun (FDI)", "Menyerap guncangan makro tahunan spesifik tiap negara pada estimasi FDI", "kategorikal", "diturunkan"],
        ]),
    ],
    note="Tabel disusun mengikuti format operasionalisasi variabel standar; rincian teknis pembentukan tiap variabel diuraikan pada Subbab 1.1 sampai 1.3.")

d.add_paragraph()
d.add_paragraph()

# ==============================================================================
# 3. HASIL DAN DISKUSI
# ==============================================================================
k.bab(d, "2. Hasil dan Diskusi")
d.add_paragraph()
k.body(d, "Pembahasan disusun dalam tiga bagian: Subbab 2.1 menyajikan hasil utama perdagangan memakai dosis taktersensor, Subbab 2.2 menyajikan spesifikasi pasangannya memakai dosis tersensor sebagai uji ketahanan, dan Subbab 2.3 menyajikan hasil investasi langsung asing mulai dari efek keseluruhan hingga penguraiannya per negara dan per jenis instrumen bagi Indonesia.")

# ---------------------------------------------------------------------------
k.sub(d, "2.1 Perdagangan: Hasil Utama dengan Dosis Taktersensor")
k.figure(d, "fig_event_trade_unc.png", 1,
    "Koefisien studi peristiwa (event study) dampak RCEP terhadap ekspor Indonesia, dosis taktersensor",
    catatan="Titik = koefisien interaksi dosis x tahun dari kolom (2) Tabel 1; batang = selang kepercayaan 95 persen. Sumbu-x = waktu relatif terhadap tahun 2022 (t=tahun-2022), supaya format sebanding dengan Gambar 2 dan 3. t=0 (2022) adalah basis pembanding, dinormalkan ke nol. t=+3 (tahun 2025) tidak ditampilkan karena kategorinya terisap/omitted akibat kolinearitas sempurna.")
k.body(d, "Cara membaca gambar ini: tiap titik menunjukkan seberapa besar ekspor produk dengan margin preferensi RCEP yang lebih tinggi bergerak berbeda dibandingkan produk dengan margin lebih rendah, pada tahun tersebut, relatif terhadap tahun 2022 sebagai titik pembanding. Batang vertikal di sekeliling tiap titik adalah selang kepercayaan; apabila batang tersebut melewati garis nol horizontal, berarti pergerakan pada tahun itu tidak dapat dibedakan secara statistik dari tidak ada pergerakan sama sekali. Idealnya, sebuah studi peristiwa yang meyakinkan menunjukkan titik-titik di sisi kiri (sebelum t=0) yang datar mengelompok di sekitar nol, lalu titik-titik di sisi kanan (sesudah t=0) yang secara jelas menjauh dari nol dan tetap berada di sana. Pada Gambar 1, pola yang justru muncul adalah kedua sisi sama-sama datar dan berimpit di sekitar garis nol dengan selang kepercayaan yang lebar: tidak ada lompatan atau tren yang terlihat kasat mata begitu RCEP mulai berlaku. Secara substantif, ini berarti kenaikan atau penurunan ekspor tahun ke tahun bagi produk dengan preferensi RCEP yang lebih besar tidak berbeda pola dari produk yang preferensinya kecil, konsisten dengan simpulan bahwa margin tarif RCEP belum menjadi pendorong nyata bagi keputusan eksportir Indonesia.")

d.add_paragraph()
t1 = parse_rtf_tables("ppml_main_uncensored.rtf")[0]["rows"]
k.rtftable(d, 1, "Dampak RCEP terhadap ekspor Indonesia (HS6): PPML utama dan studi peristiwa, dosis taktersensor",
    t1, header_rows=2,
    note="PPML dengan efek tetap tiga arah (produk x mitra, produk x tahun, mitra x tahun). Galat baku robust cluster mitra dagang. Studi peristiwa berbasis tahun 2022. * p<0,10, ** p<0,05, *** p<0,01.")
k.body(d, "Koefisien dosis pada kolom (1) bertanda positif, namun **tidak signifikan secara statistik pada taraf konvensional** (p=0,101), sehingga margin preferensi tarif RCEP belum terbukti mendorong pertumbuhan ekspor Indonesia secara meyakinkan pada level agregat. Kolom (2), yaitu *event study* yang divisualisasikan pada Gambar 1, mendukung pembacaan ini dari dua sisi yang perlu dibedakan. Pertama, dari sisi keabsahan metodologis: seluruh koefisien pada tahun-tahun sebelum 2022 tidak berbeda signifikan dari nol dan tidak menunjukkan tren yang sistematis, sehingga asumsi tren paralel yang mendasari interpretasi kausal tidak tertolak. Kedua, dan terpisah dari soal tren paralel, koefisien pada tahun-tahun sesudah 2022 juga tidak ada yang signifikan atau menonjol secara individual, yang justru memperkuat simpulan substantif bahwa RCEP belum terbukti mendorong ekspor Indonesia secara meyakinkan, bukan menjadi bagian dari bukti tren paralel itu sendiri.")

d.add_paragraph()
sd = pd.read_stata("sdid_results.dta").sort_values("p_dose_unc")
rows_t2 = []
for _, r in sd.iterrows():
    nm = COUNTRY_NAME.get(r["home"], r["home"]) + (" \u2020" if r["flag_unreliable"] == 1 else "")
    rows_t2.append([nm, int(r["treatment_year"]), fmt(r["coef_dose_unc"]) + sig(r["p_dose_unc"]),
                    fmt(r["se_dose_unc"]), fmt(r["p_dose_unc"]), f"{r['att_bin']:.3f} ({r['se_bin']:.3f})"])
k.jtable(d, 2, "Dampak RCEP terhadap ekspor per negara RCEP (15 negara): dosis kontinu staggered pada sampel donor gaya SDID, dosis taktersensor",
    ["Negara asal", "Tahun perlakuan", "Koefisien dosis (\u03c1)", "Std. err.", "p-value", "ATT SDID biner (Std. err.)"], rows_t2,
    note="Keluaran = ln(1 + nilai ekspor). Koefisien dosis = perubahan logaritma ekspor per poin persentase margin preferensi tarif, dengan efek tetap mitra dan tahun serta galat baku cluster mitra. Tahun perlakuan mengikuti tanggal efektif RCEP tiap negara (Lampiran 1). Kolom terakhir adalah ATT SDID biner resmi sebagai pembanding silang, tanpa satu pun yang signifikan. Tanda \u2020 = kualitas donor atau pra-tren lemah (donor kurang dari 50 atau selisih pra-tren melebihi 0,15 pada skala log). Tabel diurutkan dari p-value terkecil. * p<0,10, ** p<0,05, *** p<0,01.")
k.body(d, "Begitu analisis dipecah per negara, **hasilnya beragam dan tidak searah, tanpa pola tunggal yang menyeluruh.** Pada dosis taktersensor, hanya dua dari 15 negara yang signifikan pada taraf 5 persen: Vietnam dengan koefisien negatif yang besar (\u22120,265; p<0,001) dan Korea Selatan dengan koefisien positif yang kecil (0,033; p=0,040). Lima negara lain, yaitu Kamboja dan Jepang (positif) serta Thailand, Myanmar, dan Tiongkok (negatif), hanya signifikan marginal pada taraf 10 persen. Sembilan negara bertanda positif dan enam bertanda negatif, sehingga tidak ada arah yang dominan. Karena 15 negara diuji sekaligus, peluang sebagian hasil tampak signifikan hanya karena kebetulan tidak kecil: dengan koreksi Bonferroni (ambang p=0,0033) hanya Vietnam yang bertahan. Untuk Indonesia sendiri, koefisiennya positif kecil dan tidak signifikan (0,010; p=0,543), sejalan dengan PPML pada Tabel 1. Ketujuh negara dengan kualitas donor dan pra-tren yang memadai (tanpa tanda \u2020) memperlihatkan pola yang sama, sedangkan delapan negara bertanda \u2020 sebaiknya tidak dijadikan andalan. Secara substantif, koefisien negatif Vietnam berarti bahwa mitra yang memberi margin preferensi lebih besar justru mencatat pertumbuhan ekspor Vietnam yang lebih rendah setelah RCEP; tanda ini bisa mencerminkan pasar yang sudah lama protektif dan berbasis kecil, bukan efek merugikan dari RCEP itu sendiri. Sementara itu, ATT SDID biner pada kolom terakhir tidak ada yang signifikan, sehingga perlakuan yang hanya mengukur status keanggotaan tidak menangkap satu pun dari perbedaan tersebut.")

d.add_paragraph()
t3 = parse_rtf_tables("margins_main_uncensored.rtf")[0]["rows"]
k.rtftable(d, 3, "Dekomposisi margin ekstensif dan intensif, Indonesia HS6, dosis taktersensor",
    t3, header_rows=2,
    note="Margin ekstensif = probabilitas linear ekspor lebih dari nol. Margin intensif = logaritma ekspor, hanya untuk sel dengan ekspor lebih dari nol. Efek tetap tiga arah sama seperti Tabel 1. Kedua model diestimasi terpisah dari PPML pada Tabel 1, bukan pecahan aritmetika dari koefisien dosis Tabel 1. * p<0,10, ** p<0,05, *** p<0,01.")
k.body(d, "**Dekomposisi ini justru mengungkap nuansa yang tidak tampak pada angka agregat Tabel 1.** Pada margin ekstensif, dosis RCEP berasosiasi negatif dan signifikan (p<0,05), yang berarti kenaikan margin preferensi berkaitan dengan menurunnya kemungkinan suatu produk mulai diekspor ke suatu pasar. Sebaliknya, pada margin intensif, yaitu nilai ekspor pada pasangan produk dan mitra yang memang sudah aktif berdagang, tidak ditemukan efek yang signifikan. Dengan kata lain, sinyal yang ada justru mengarah pada penyempitan cakupan produk yang diperdagangkan dan bukan perluasan. Ada beberapa penjelasan ekonomi yang masuk akal di balik pola ini, meskipun tidak dapat diuji langsung dari data yang tersedia. Salah satu kemungkinannya adalah biaya kepatuhan: memanfaatkan preferensi RCEP mengharuskan eksportir mengurus surat keterangan asal barang dan memenuhi aturan asal barang tersendiri, sehingga bagi produk yang baru sesekali diekspor dalam volume kecil, biaya administratif ini bisa jadi tidak sebanding dengan penghematan tarif yang diperoleh, membuat eksportir memilih tetap memakai skema lama atau tidak memperluas jangkauan produk sama sekali. Kemungkinan lain adalah bahwa preferensi RCEP yang lebih besar pada suatu produk mencerminkan produk yang memang sudah lama diproteksi tinggi dan kurang kompetitif, sehingga bukan RCEP yang menghambat produk baru masuk, melainkan karakteristik produk itu sendiri yang kebetulan berkorelasi dengan besarnya preferensi. Perlu diingat bahwa kedua margin ini berasal dari model linear yang terpisah dari PPML pada Tabel 1, bukan pecahan langsung dari koefisien dosis pada tabel tersebut, sehingga sinyal negatif di sini tidak bertentangan secara aritmetika dengan efek agregat yang tidak signifikan. Temuan ini masih perlu dibaca berdampingan dengan hasil uji ketahanan pada Tabel 7 sebelum ditarik kesimpulan yang tegas.")

d.add_paragraph()
hs2_df = pd.read_stata("idn_hs2_effects.dta")
hs2_df["pct_unc"] = 100 * (np.exp(hs2_df["coef_unc"]) - 1)
hs2_sig_pos = hs2_df[(hs2_df["coef_unc"] > 0) & (hs2_df["p_unc"] < 0.05)].sort_values("pct_unc", ascending=False)
rows_hs2top = []
for _, row in hs2_sig_pos.head(5).iterrows():
    rows_hs2top.append([hs2_label(row["hs2"]), f"{row['pct_unc']:.1f}" + sig(row["p_unc"]),
                         f"{row['p_unc']:.3f}", f"{int(row['n_obs']):,}"])
k.jtable(d, 4, "Dampak RCEP terhadap ekspor Indonesia per sektor (HS2): lima sektor dengan efek positif signifikan terbesar",
    ["Sektor (kode HS2)", "Perubahan ekspor akibat RCEP (%)", "p-value", "N observasi"], rows_hs2top,
    note="Kolom persentase dihitung sebagai 100x(exp(koefisien dosis taktersensor)-1), diestimasi terpisah per sektor HS2 memakai spesifikasi PPML yang sama dengan Tabel 1. Angka di atas 100 persen bukan kesalahan input: sektor dengan basis ekspor awal kecil dapat menghasilkan persentase perubahan yang sangat besar meski hanya berasal dari kenaikan nilai absolut yang sederhana, sebagaimana dibahas pada paragraf berikut. Hanya sektor dengan p<0,05 yang ditampilkan di sini; peringkat lengkap seluruh 87 sektor (termasuk yang negatif/tidak signifikan) ada di Lampiran 3. * p<0,10, ** p<0,05, *** p<0,01.")
k.body(d, "Di balik ketiadaan efek pada level agregat (Tabel 1), **pemecahan per sektor HS2 memperlihatkan bahwa RCEP tetap memberi dorongan yang nyata pada sejumlah kecil sektor tertentu.** Senjata dan amunisi (HS 93) serta serealia (HS 10) mencatat efek positif signifikan terbesar, disusul lokomotif dan kereta api (HS 86), bahan bakar mineral (HS 27), dan jam serta arloji (HS 91). Pola ini menegaskan bahwa dampak RCEP terhadap ekspor Indonesia, sejauh ada, bersifat sangat terkonsentrasi pada segelintir sektor dan tidak cukup besar untuk terlihat pada angka agregat seluruh produk. Ciri yang menyatukan sebagian besar sektor pada daftar ini juga patut dicermati: hampir semuanya bukan produk andalan ekspor Indonesia sehari-hari, melainkan produk dengan basis ekspor awal yang kecil atau bersifat proyek dan pesanan khusus, seperti perlengkapan pertahanan atau peralatan perkeretaapian. Pada produk semacam ini, satu atau dua transaksi bernilai besar sudah cukup menghasilkan persentase kenaikan yang tampak dramatis, sehingga temuan ini sebaiknya dibaca sebagai indikasi peluang RCEP membantu membuka transaksi bernilai besar dan bersifat sekali waktu di sektor niche tertentu, bukan sebagai bukti bahwa RCEP mengubah struktur ekspor Indonesia secara luas dan berkelanjutan. Gambaran menyeluruh atas ke-87 sektor, termasuk yang menunjukkan efek negatif, disajikan pada Lampiran 3.")

d.add_paragraph()
d.add_paragraph()

# ---------------------------------------------------------------------------
k.sub(d, "2.2 Perdagangan: Uji Ketahanan dengan Dosis Tersensor")
k.figure(d, "fig_event_trade_cen.png", 2,
    "Koefisien studi peristiwa (event study) dampak RCEP terhadap ekspor Indonesia, dosis tersensor (uji ketahanan)",
    catatan="Titik = koefisien interaksi dosis x tahun dari kolom (2) Tabel 5; batang = selang kepercayaan 95 persen. Sumbu-x = waktu relatif terhadap tahun 2022 (t=tahun-2022), format sama dengan Gambar 1 dan 3. Nilainya identik secara numerik dengan Gambar 1 karena penyensoran tidak pernah mengenai titik tahun manapun (lihat catatan Tabel 5). t=+3 (tahun 2025) tidak ditampilkan karena kategorinya terisap/omitted.")
k.body(d, "Cara membacanya sama persis dengan Gambar 1, dan karena penyensoran dosis tidak mengubah satu pun nilai koefisien tahunan, bentuk grafiknya pun identik. Kegunaan gambar ini murni sebagai uji ketahanan visual: seorang pembaca yang skeptis terhadap pilihan aturan penyensoran dosis dapat melihat sendiri bahwa pola datar di sekitar nol, baik sebelum maupun sesudah 2022, tidak berubah sama sekali ketika definisi dosis diganti. Dengan kata lain, ketiadaan pergerakan yang terlihat pada Gambar 1 bukan artefak dari satu pilihan spesifikasi dosis tertentu, melainkan pola yang bertahan pada dua cara berbeda dalam mendefinisikan margin preferensi RCEP.")

d.add_paragraph()
t4 = parse_rtf_tables("ppml_robustness_censored.rtf")[0]["rows"]
k.rtftable(d, 5, "Dampak RCEP terhadap ekspor Indonesia (HS6): PPML dan studi peristiwa, dosis tersensor (uji ketahanan)",
    t4, header_rows=2,
    note="Spesifikasi identik Tabel 1, dosis tersensor (selisih tarif dipaksa lebih besar atau sama dengan nol). Galat baku robust cluster mitra dagang. * p<0,10, ** p<0,05, *** p<0,01.")
k.body(d, "Begitu nilai dosis negatif dipaksa menjadi nol, **kesimpulan utama tidak berubah**: koefisien dosis tetap tidak signifikan (p=0,782), bahkan lebih jauh lagi dari ambang signifikansi dibandingkan spesifikasi taktersensor. Koefisien *event study* pada spesifikasi ini pun secara numerik identik dengan Tabel 1, karena penyensoran hanya mengubah nilai dosis pada sebagian kecil sel yang preferensinya kebetulan bernilai negatif. Kesamaan hasil antara dua aturan penyensoran ini menjadi bukti ketahanan yang meyakinkan bagi simpulan tidak adanya dampak agregat RCEP terhadap ekspor Indonesia.")

d.add_paragraph()
rows_t6 = []
sd6 = pd.read_stata("sdid_results.dta")
sd6 = sd6.assign(nm=sd6["home"].map(lambda c: COUNTRY_NAME.get(c, c))).sort_values("nm")
for _, r in sd6.iterrows():
    nm = r["nm"] + (" \u2020" if r["flag_unreliable"] == 1 else "")
    if pd.isna(r["p_dose_cen"]):
        rows_t6.append([nm, int(r["treatment_year"]), "-", "-", "-"])
    else:
        rows_t6.append([nm, int(r["treatment_year"]), f"{r['coef_dose_cen']:.4f}" + sig(r["p_dose_cen"]),
                        f"{r['se_dose_cen']:.4f}", fmt(r["p_dose_cen"])])
k.jtable(d, 6, "Dampak RCEP terhadap ekspor per negara RCEP (15 negara): dosis kontinu staggered pada sampel donor gaya SDID, dosis tersensor (uji ketahanan)",
    ["Negara asal", "Tahun perlakuan", "Koefisien dosis (\u03c1)", "Std. err.", "p-value"], rows_t6,
    note="Spesifikasi identik Tabel 2 dengan dosis tersensor (margin negatif dipaksa nol). Tanda hubung berarti dosis tersensor tidak bervariasi pada sampel negara tersebut (Singapura), sehingga koefisien tidak dapat diestimasi. Setelah penyensoran, variasi dosis mengecil pada sebagian negara sehingga koefisien per poin persentase dapat sangat besar dan tidak stabil (misalnya Brunei Darussalam dan Vietnam). Tabel diurutkan menurut abjad nama negara. Tanda \u2020 = kualitas donor atau pra-tren lemah. * p<0,10, ** p<0,05, *** p<0,01.")
k.body(d, "**Uji ketahanan ini menunjukkan bahwa hasil per negara pada Tabel 2 tidak dapat dijadikan dasar kesimpulan yang tegas.** Ketika margin negatif dipaksa menjadi nol, tanda koefisien Vietnam berbalik dari negatif signifikan menjadi positif signifikan (4,617; p<0,001), dan koefisien Brunei Darussalam melonjak menjadi \u221237,1 dengan galat baku yang sangat lebar. Lonjakan seperti ini terjadi karena penyensoran membuang sebagian besar variasi dosis, sehingga koefisien per poin persentase dihitung dari variasi yang sangat kecil. Indonesia yang tidak signifikan pada Tabel 2 menjadi negatif signifikan (\u22120,202; p=0,014), padahal PPML tersensor pada Tabel 5 tetap tidak signifikan, dan Indonesia termasuk negara bertanda \u2020 dengan pra-tren yang lemah. Myanmar dan Malaysia hanya signifikan marginal. Berbaliknya tanda antarpilihan penyensoran, seperti yang juga terjadi pada margin ekstensif (Tabel 3 dan 7), menegaskan bahwa temuan per negara sangat peka terhadap definisi dosis dan belum cukup kokoh untuk ditafsirkan sebagai efek RCEP yang nyata.")

d.add_paragraph()
t6 = parse_rtf_tables("margins_robustness_censored.rtf")[0]["rows"]
k.rtftable(d, 7, "Dekomposisi margin ekstensif dan intensif, Indonesia HS6, dosis tersensor (uji ketahanan)",
    t6, header_rows=2,
    note="Spesifikasi identik Tabel 3, dosis tersensor. * p<0,10, ** p<0,05, *** p<0,01.")
k.body(d, "**Hasil pada tabel ini justru menuntut kehati-hatian ekstra dalam pembacaan.** Pada dosis tersensor, koefisien margin ekstensif berbalik tanda menjadi positif dan sangat signifikan (p<0,01), berlawanan arah dengan hasil dosis taktersensor pada Tabel 3 yang negatif dan signifikan. Pembalikan tanda antarpilihan penyensoran ini menjadi sinyal penting, sebab temuan margin ekstensif pada Tabel 3 ternyata tidak tahan terhadap perubahan cara mendefinisikan dosis, sehingga belum dapat disimpulkan secara meyakinkan apakah RCEP mendorong atau justru menghambat perluasan cakupan produk yang diperdagangkan. Margin intensif tetap tidak signifikan pada kedua spesifikasi, konsisten dengan simpulan bahwa RCEP belum memengaruhi nilai perdagangan pada hubungan dagang yang sudah berjalan.")

d.add_paragraph()
d.add_paragraph()

# ---------------------------------------------------------------------------
k.sub(d, "2.3 Investasi Langsung Asing (FDI)")
k.figure(d, "fig_event_fdi.png", 3,
    "Studi peristiwa dinamis (Callaway-Sant'Anna) dampak RCEP terhadap posisi FDI masuk",
    catatan="Titik = koefisien ATT dinamis per periode relatif dari Tabel 8 (label t minus 5 s.d. t plus 2); batang = selang kepercayaan 95 persen. Sumbu-x = waktu relatif terhadap tahun perlakuan, format sama dengan Gambar 1 dan 2. Berbeda dari Gambar 1-2, titik t=0 di sini adalah tahun perlakuan yang diestimasi langsung (bukan basis yang dinormalkan/dipaksa ke nol secara mekanis), sehingga nilainya bisa signifikan sebagaimana dibahas pada teks.")
k.body(d, "Cara membaca gambar ini serupa dengan Gambar 1 dan 2, dengan satu perbedaan penting: titik pada t=0 (tahun perlakuan) di sini bukan angka nol yang dipaksakan secara mekanis, melainkan estimasi sungguhan atas selisih posisi FDI antara pasangan negara yang sudah terkena RCEP dan pasangan negara yang belum, tepat pada tahun RCEP mulai berlaku bagi pasangan tersebut. Pada sisi kiri grafik (t minus 5 hingga t minus 1), titik-titik memang berfluktuasi di sekitar nol tanpa arah yang jelas, sesuai dengan yang diharapkan bila tren paralel terpenuhi: sebelum RCEP berlaku, tidak ada tanda bahwa pasangan negara yang kelak menerima dosis RCEP lebih besar sudah lebih dulu menarik investasi lebih banyak. Begitu memasuki t=0, titik-titik mulai bergerak naik dan mencapai puncaknya pada t plus 1, sebelum kembali menurun mendekati nol pada t plus 2. Pola menanjak lalu meluruh secepat ini, dengan selang kepercayaan yang terus melebar, adalah gambaran visual dari mengapa efek positif pada Tabel 8 tergolong rapuh: kenaikan posisi FDI yang tampak terjadi di sekitar waktu RCEP berlaku tidak bertahan cukup lama untuk disebut sebagai pergeseran struktural dalam pola investasi, dan lebih menyerupai fluktuasi sementara yang kemudian mereda.")
d.add_paragraph()
att_df = pd.read_stata("fdi_pooled_att.dta")
ev_df = pd.read_stata("fdi_pooled_event.dta")
label_relabel = {
    "Pre_avg": "Rerata pra-perlakuan", "Post_avg": "Rerata pasca-perlakuan",
    "Tm5": "t minus 5", "Tm4": "t minus 4", "Tm3": "t minus 3", "Tm2": "t minus 2", "Tm1": "t minus 1",
    "Tp0": "t (tahun perlakuan)", "Tp1": "t plus 1", "Tp2": "t plus 2",
}
rows_c1 = []
for _, row in pd.concat([att_df, ev_df], ignore_index=True).iterrows():
    lbl = label_relabel.get(row["label"], row["label"])
    rows_c1.append([lbl, fmt(row["coef"]) + sig(row["p"]), fmt(row["se"]), fmt(row["p"])])
k.jtable(d, 8, "Investasi langsung asing masuk: efek rata-rata perlakuan keseluruhan (15 negara RCEP) dan studi peristiwa dinamis",
    ["Periode/Ringkasan", "Koefisien (ATT)", "Std. err.", "p-value"], rows_c1,
    note="Keluaran = ln(posisi FDI masuk, juta USD). Kelompok pembanding = belum diperlakukan. t minus/plus N = tahun sebelum/sesudah tahun perlakuan. * p<0,10, ** p<0,05, *** p<0,01.")
k.body(d, "**Efek rata-rata keseluruhan atau *overall* bertanda positif dan marginal signifikan pada taraf 10 persen** (p=0,060). Rerata efek sebelum perlakuan tidak signifikan (p=0,572), yang menandakan asumsi tren paralel terpenuhi sehingga hasil pasca-perlakuan layak ditafsirkan secara kausal dengan kehati-hatian yang wajar. Meski demikian, efek dinamis memperlihatkan pola yang meluruh: signifikan marginal pada tahun perlakuan dan satu tahun sesudahnya, lalu menghilang pada tahun kedua. Pola memudar secepat ini mengindikasikan bahwa efek positif yang terdeteksi kemungkinan rapuh, sehingga perlu diuji lebih lanjut ketahanannya terhadap guncangan makro yang mungkin berimpit dengan waktu perlakuan, sebagaimana dilakukan pada Tabel 9 berikut.")

d.add_paragraph()
t7 = parse_rtf_tables("fdi_dose_response.rtf")[0]["rows"]
k.rtftable(d, 9, "Investasi langsung asing masuk: hubungan dosis-respons margin tarif riil dan uji ketahanan efek tetap tiga arah",
    t7, header_rows=3,
    note="Dosis = rata-rata pengurangan tarif RCEP (poin persentase). Kolom (1)-(2) memakai sampel yang sama (N=1.137, pasangan negara dengan dosis terhitung) & menyertakan interaksi dosis; kolom (3) memakai sampel penuh (N=18.759, seluruh pasangan pelapor-mitra) tapi TANPA interaksi dosis, murni menguji efek pascaperlakuan biner. Efek tetap tiga arah = pasangan + pelapor x tahun + mitra x tahun. Galat baku cluster negara pelapor.")
k.body(d, "**Tabel ini perlu dibaca cermat karena ketiga kolom tidak sepenuhnya sebanding satu sama lain.** Kolom (1) dan (2) memakai sampel yang identik (N=1.137, terbatas pada pasangan negara yang dosisnya dapat dihitung) dan hanya berbeda pada struktur efek tetap: begitu efek tetap tiga arah ditambahkan pada kolom (2), koefisien pascaperlakuan justru membesar dari 0,460 menjadi 1,113, meskipun keduanya tetap tidak signifikan secara statistik karena galat baku yang juga melebar. Dengan kata lain, pada perbandingan spesifikasi yang benar-benar setara, penambahan efek tetap tiga arah tidak serta-merta mengecilkan efek RCEP. Kolom (3) sendiri bukan pembanding langsung yang setara: kolom ini memakai sampel penuh (N=18.759, mencakup seluruh pasangan pelapor-mitra, bukan hanya yang dosisnya terhitung) dan sama sekali tidak menyertakan interaksi dosis, sehingga koefisiennya yang kecil (0,08, p=0,335) lebih tepat dibaca sebagai akibat perluasan sampel dan perubahan spesifikasi model secara bersamaan, bukan semata-mata akibat penambahan efek tetap tiga arah. Yang tetap konsisten di ketiga kolom adalah tidak satu pun koefisien pascaperlakuan yang signifikan secara statistik, sehingga simpulan bahwa efek marginal pada Tabel 8 tidak cukup kokoh tetap berlaku, meskipun mekanisme di baliknya lebih tepat digambarkan sebagai kombinasi ukuran sampel yang kecil dan galat baku yang lebar, bukan semata bukti tunggal kontaminasi guncangan makro. Adapun hubungan dosis-respons sendiri hanya dapat diuji pada kolom (1) dan (2), karena kolom (3) tidak menyertakan dosis sama sekali; pada kedua kolom tersebut, koefisien interaksi dosis tidak signifikan, sehingga besar-kecilnya pengurangan tarif tidak berkaitan secara sistematis dengan besar-kecilnya perubahan posisi FDI.")

d.add_paragraph()
pc = pd.read_stata("fdi_did_per_country.dta").sort_values("att", ascending=False)
rows_c3 = []
for _, row in pc.iterrows():
    negara = COUNTRY_NAME.get(row["reporter"], row["reporter"])
    if pd.isna(row["att"]):
        rows_c3.append([negara, "-", "-", "-", int(row["n_treated_pairs"]), int(row["n_control_pairs"])])
    else:
        rows_c3.append([negara, fmt(row["att"]) + sig(row["p"]), fmt(row["se"]), fmt(row["p"]),
                         int(row["n_treated_pairs"]), int(row["n_control_pairs"])])
k.jtable(d, 10, "Investasi langsung asing masuk: efek RCEP per negara pelapor (subsampel per negara), diurutkan dari ATT terbesar",
    ["Negara", "ATT", "Std. err.", "p-value", "N pasangan treated", "N pasangan control"], rows_c3,
    note="Keluaran = ln(posisi FDI masuk, juta USD). Tanda hubung berarti estimasi gagal konvergen atau observasi treated terlalu sedikit. Tabel diurutkan dari titik estimasi ATT terbesar, bukan dari signifikansi statistik, sehingga negara di baris atas (mis. Korea Selatan, Indonesia) belum tentu signifikan; lihat kolom p-value. * p<0,10, ** p<0,05, *** p<0,01.")
k.body(d, "**Pemecahan per negara ini menyingkap heterogenitas yang cukup besar di balik efek *pooled* yang lemah.** Korea Selatan dan Indonesia memang menempati titik estimasi tertinggi, namun keduanya jauh dari signifikan (p=0,255 dan p=0,290) karena galat bakunya turut melebar. Di antara seluruh negara, hanya Kamboja yang menunjukkan efek positif signifikan kuat (p=0,022), dengan Laos signifikan marginal pada arah yang sama. Pola ini masuk akal secara ekonomi: Kamboja dan Laos adalah dua negara RCEP dengan upah buruh dan biaya produksi termurah, sehingga bagi investor manufaktur padat karya yang sudah lama mempertimbangkan pemindahan sebagian rantai pasok keluar dari Tiongkok, aturan asal barang RCEP yang memperbolehkan akumulasi bahan baku lintas negara anggota bisa menjadi pertimbangan tambahan untuk menjadikan kedua negara ini basis produksi baru, meski tentu tidak bisa dipastikan RCEP satu-satunya penyebabnya. Sebaliknya, Australia justru menunjukkan efek negatif signifikan marginal (p=0,064), pola yang layak digali lebih lanjut mengingat kemungkinan investasi teralihkan ke pasar RCEP lain alih-alih bertambah secara neto; Australia sendiri adalah salah satu negara maju di kawasan yang preferensi tarifnya terhadap Indonesia sudah relatif lengkap tercakup lewat IA-CEPA sebelum RCEP berlaku, sehingga RCEP kemungkinan besar tidak menambah insentif baru dan investasi yang ada justru bisa teralihkan ke tujuan lain yang preferensinya lebih baru dan lebih menarik. Sebelas dari lima belas negara, termasuk Korea Selatan dan Indonesia di atas, tidak menunjukkan efek yang dapat dibedakan dari nol, sedangkan Myanmar tidak dapat diestimasi karena sampel pasangan yang diperlakukan terlalu kecil untuk mencapai konvergensi. Pola tidak meratanya efek ini konsisten dengan simpulan perdagangan pada Subbab 2.1, yaitu RCEP tampaknya tidak memberi dorongan yang seragam bagi seluruh anggotanya, dan sejauh ada dampak, dampak tersebut tampak lebih menguntungkan negara berbiaya rendah yang menjadi tujuan relokasi produksi ketimbang negara maju yang preferensi dagangnya dengan Indonesia sudah mapan sejak sebelum RCEP.")

d.add_paragraph()
ed = pd.read_stata("fdi_equity_debt_summary.dta")
label_map = {"equity": "Ekuitas", "debt": "Utang", "total": "Total"}
samp_map = {"pooled": "Pooled (15 negara)", "IDN": "Indonesia"}
rows_c4 = []
for _, row in ed.iterrows():
    rows_c4.append([samp_map[row["sampel"]], label_map[row["jenis"]],
                     fmt(row["att"]) + sig(row["p"]), fmt(row["se"]), fmt(row["p"])])
k.jtable(d, 11, "Investasi langsung asing masuk Indonesia: dekomposisi efek menurut jenis instrumen (ekuitas dan utang)",
    ["Sampel", "Jenis instrumen", "ATT", "Std. err.", "p-value"], rows_c4,
    note="Ekuitas dihitung sebagai total dikurangi utang (turunan, karena basis data IMF tidak memiliki kode ekuitas murni). Utang mengacu pada indikator posisi neto instrumen utang antarperusahaan. Keluaran = ln(posisi FDI, juta USD). * p<0,10, ** p<0,05, *** p<0,01.")
k.body(d, "Baik pada sampel *pooled* maupun Indonesia, komponen ekuitas dan utang secara terpisah sama-sama tidak signifikan. Namun pola titik estimasi bagi Indonesia tetap cukup informatif untuk dicermati: dari efek total sebesar 0,414, yang juga tidak signifikan, porsi yang berasal dari komponen ekuitas sebesar 0,372 jauh lebih besar dibandingkan porsi dari komponen utang yang hanya 0,044, sehingga sekitar sembilan dari sepuluh bagian efek total berasal dari ekuitas. Meskipun belum signifikan secara statistik akibat ukuran sampel Indonesia yang kecil, pola ini secara ekonomi tetap masuk akal, sebab apabila RCEP memang mendorong investasi masuk ke Indonesia, dorongan tersebut lebih menyerupai penanaman modal jangka panjang berupa kepemilikan saham atau pendirian fasilitas produksi, ketimbang aliran utang antarperusahaan yang sifatnya jauh lebih mudah berpindah.")

d.add_paragraph()
d.add_paragraph()

# ==============================================================================
# REFERENSI
# ==============================================================================
k.bab(d, "Referensi")
d.add_paragraph()
refs = [
    "Arkhangelsky, D., Athey, S., Hirshberg, D. A., Imbens, G. W., & Wager, S. (2021). Synthetic difference-in-differences. *American Economic Review*, 111(12), 4088-4118.",
    "Callaway, B., & Sant’Anna, P. H. C. (2021). Difference-in-differences with multiple time periods. *Journal of Econometrics*, 225(2), 200-230.",
    "Callaway, B., Goodman-Bacon, A., & Sant’Anna, P. H. C. (2024). Difference-in-differences with a continuous treatment (*NBER Working Paper*). National Bureau of Economic Research.",
    "Larch, M., & Yotov, Y. V. (2025). Estimating the effects of trade agreements: Lessons from 60 years of methods and data. *World Bank Economic Review*.",
    "Nagengast, A. J., & Yotov, Y. V. (2025). Staggered difference-in-differences in gravity settings: Revisiting the effects of trade agreements. *American Economic Journal: Applied Economics*.",
]
for rf in refs:
    k.refpar(d, rf)

d.add_paragraph()
d.add_paragraph()

# ==============================================================================
# LAMPIRAN
# ==============================================================================
k.bab(d, "Lampiran")
d.add_paragraph()
k.sub(d, "Lampiran 1. Tanggal Efektif RCEP per Negara")
try:
    rt = pd.read_stata("rcep_treatment_year.dta")
    rows_l1 = [[row["reporter"], str(row["effective_date"]), str(int(row["treatment_year"]))] for _, row in rt.sort_values("effective_date").iterrows()]
    k.jtable(d, "L1", "Tanggal RCEP mulai berlaku efektif per negara anggota",
        ["Negara", "Tanggal efektif", "Tahun perlakuan (aturan semester)"], rows_l1,
        note="Tanggal 10 negara batch pertama, Korea, Malaysia, dan Indonesia bersumber dari dokumen resmi General Notes RCEP Secretariat. Tanggal Filipina dan Myanmar merupakan estimasi penulis dan perlu diverifikasi ulang ke sumber resmi.")
except Exception as e:
    k.body(d, f"(Tabel tanggal efektif tidak dapat dimuat: {e})")

d.add_paragraph()
k.sub(d, "Lampiran 2. Persamaan Lengkap")
k.body(d, "Bagian ini menyajikan versi lengkap dari empat persamaan pada Bagian 1 yang disederhanakan di teks utama demi keterbacaan, yaitu Persamaan (2), (3), (6), dan (7), dengan seluruh notasi indeks dan struktur kovarian galat baku dituliskan secara eksplisit bagi pembaca yang memerlukan rincian teknis penuh. Persamaan (1), (4), dan (5) tidak diulang di sini karena bentuknya di Bagian 1 sudah lengkap apa adanya dan tidak memiliki komponen tambahan (seperti struktur galat baku atau indeks penjumlahan) yang perlu dijabarkan lebih jauh.")

d.add_paragraph()
k.body(d, "Persamaan (2) secara lengkap, dengan indeks penuh dan struktur galat baku:", indent=False)
k.equation(d, r"X_{ijt} = \exp\big(\beta \cdot \text{dose}_{ijt} + \gamma_{ij} + \delta_{it} + \theta_{jt}\big)\cdot \varepsilon_{ijt},\quad \varepsilon_{ijt} \perp \gamma_{ij},\delta_{it},\theta_{jt}", number="L1")
k.body(d, "dengan i indeks produk pada level HS6, j indeks pasar atau mitra dagang, t indeks tahun dari 2016 hingga 2025, dan galat baku dikelompokkan (*cluster*) pada level mitra dagang untuk mengakomodasi korelasi residual antarwaktu dan antarproduk dalam satu mitra yang sama.")

k.body(d, "Persamaan (3) secara lengkap, studi peristiwa dengan seluruh titik tahun:", indent=False)
k.equation(d, r"X_{ijt} = \exp\Big(\textstyle\sum_{s=2016}^{2025} \beta_s \big(\text{dose}_{ij}^{final}\times \mathbb{1}\{t=s\}\big) + \gamma_{ij} + \delta_{it} + \theta_{jt}\Big)\cdot\varepsilon_{ijt},\quad s \neq 2022", number="L2")
k.body(d, "dengan dosis final didefinisikan sebagai nilai maksimum dosis sepanjang waktu untuk tiap sel produk dan mitra, guna memastikan intensitas perlakuan konstan antarwaktu sesuai kerangka Callaway, Goodman-Bacon, dan Sant’Anna (2024), sedangkan tahun 2022 menjadi basis pembanding dengan koefisien dinormalkan ke nol.")

k.body(d, "Persamaan (6) secara lengkap, dengan agregasi ATT dinamis dan keseluruhan:", indent=False)
k.equation(d, r"ATT^{es}(e) = \frac{1}{|\mathcal G_e|}\textstyle\sum_{g\,\in\,\mathcal G_e} ATT(g,\,g+e), \qquad ATT^{o} = \textstyle\sum_{g} P(G=g)\, ATT^{es}(0)", number="L3")
k.body(d, "dengan e menyatakan waktu relatif terhadap tahun perlakuan, sehingga e sama dengan nol pada tahun perlakuan itu sendiri, G dengan subskrip e adalah himpunan kohort yang mengamati periode relatif e, dan ATT dengan superskrip o adalah efek keseluruhan yang dilaporkan pada Tabel 8, hasil rata-rata lintas kohort dengan bobot proporsi ukuran kohort.")

k.body(d, "Persamaan (7) secara lengkap, dengan struktur galat baku:", indent=False)
k.equation(d, r"\text{ln}(FDI_{rct}) = \beta_1\, Post_{rct} + \beta_2\,(Post_{rct}\times \text{dose}_{rc}) + \gamma_{rc} + \delta_{rt} + \theta_{ct} + \varepsilon_{rct},\quad \varepsilon_{rct} \perp \gamma_{rc},\delta_{rt},\theta_{ct}", number="L4")
k.body(d, "dengan r indeks negara pelapor, c indeks negara mitra asal investasi, t indeks tahun dari 2017 hingga 2024, dan galat baku dikelompokkan pada level negara pelapor. Spesifikasi Tabel 9 kolom (1) hanya menyertakan γ (gamma) dan efek tetap tahun tunggal tanpa interaksi, sedangkan kolom (2) dan (3) menyertakan interaksi penuh sebagaimana dituliskan di atas.")

d.add_paragraph()
k.sub(d, "Lampiran 3. Hasil Lengkap Efek RCEP per Sektor (HS2) untuk Indonesia")
k.body(d, "Tabel berikut menyajikan hasil lengkap estimasi PPML per sektor HS2 yang ringkasannya (lima sektor dengan efek positif signifikan terbesar) sudah disajikan pada Tabel 4 di Subbab 2.1. Seluruh 87 sektor ditampilkan di sini, diurutkan dari efek RCEP (%) terbesar ke terkecil, termasuk sektor yang efeknya negatif atau tidak signifikan, dengan spesifikasi dosis taktersensor yang sama seperti Tabel 1.")
d.add_paragraph()
hs2_full = hs2_df.sort_values("pct_unc", ascending=False)
rows_hs2full = []
for _, row in hs2_full.iterrows():
    p_disp = f"{row['p_unc']:.3f}" if pd.notna(row["p_unc"]) else "-"
    rows_hs2full.append([hs2_label(row["hs2"]), f"{row['pct_unc']:.1f}" + sig(row["p_unc"]),
                          p_disp, f"{int(row['n_obs']):,}"])
k.jtable(d, "L2", "Dampak RCEP terhadap ekspor Indonesia per sektor (HS2), hasil lengkap 87 sektor, dosis taktersensor",
    ["Sektor (kode HS2)", "Perubahan ekspor akibat RCEP (%)", "p-value", "N observasi"], rows_hs2full,
    note="Kolom persentase = 100x(exp(koefisien dosis taktersensor)-1), diestimasi terpisah per sektor HS2 memakai spesifikasi PPML yang sama dengan Tabel 1 (efek tetap produk-mitra sejauh tersedia dalam sektor tersebut, produk-tahun, mitra-tahun). Sebagaimana dibahas pada Tabel 4, sektor dengan basis ekspor awal kecil dapat menghasilkan persentase perubahan yang sangat besar meski nilai absolutnya sederhana; angka tiga digit atau lebih pada tabel ini bukan kesalahan input. Tanda hubung pada kolom p-value berarti model tidak dapat mengestimasi galat baku pada sektor tersebut (misalnya karena observasi treated terlalu sedikit). * p<0,10, ** p<0,05, *** p<0,01.")

d.save("RCEP_Laporan_Lengkap.docx")
print("SELESAI: RCEP_Laporan_Lengkap.docx")
