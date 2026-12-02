# -*- coding: utf-8 -*-
"""Susun dokumen kompilasi tabel RCEP (trade HS6 + FDI), gaya PUSAKA JATENG
(docxkit.py). Tabel dari RTF dibaca via rtf_table_parser (data ASLI outreg2,
tdk diketik ulang). Tabel FDI yg bukan dari outreg2 (csdid) dibaca dari .dta
hasil Stata (pandas.read_stata) -> jtable(), jg tanpa angka diketik manual."""
import docxkit as k
import pandas as pd
from rtf_table_parser import parse_rtf_tables
from docx.enum.section import WD_ORIENT
from docx.enum.text import WD_BREAK
from docx.shared import Cm

def landscape_section(doc):
    """Section baru orientasi LANDSCAPE (murni layout halaman, spy tabel
    16-kolom SDID muat -- tidak menyentuh isi/nilai tabel sama sekali)."""
    sec = doc.add_section()
    sec.orientation = WD_ORIENT.LANDSCAPE
    sec.page_width, sec.page_height = sec.page_height, sec.page_width
    sec.left_margin = sec.right_margin = Cm(1.5)
    sec.top_margin = sec.bottom_margin = Cm(2)
    return sec

def portrait_section(doc):
    sec = doc.add_section()
    sec.orientation = WD_ORIENT.PORTRAIT
    sec.page_width, sec.page_height = sec.page_height, sec.page_width
    sec.left_margin = sec.right_margin = Cm(2.54)
    sec.top_margin = sec.bottom_margin = Cm(2.54)
    return sec

d = k.new_doc()

p = d.add_paragraph()
r = p.add_run("KOMPILASI HASIL REGRESI RCEP")
r.bold = True; r.font.size = k.Pt(18); r.font.name = k.FONT
p.alignment = k.WD_ALIGN_PARAGRAPH.CENTER

p2 = d.add_paragraph()
r2 = p2.add_run("Dampak RCEP terhadap Perdagangan (Indonesia, HS6) dan FDI Inward (15 Negara RCEP)")
r2.italic = True; r2.font.size = k.Pt(12); r2.font.name = k.FONT
p2.alignment = k.WD_ALIGN_PARAGRAPH.CENTER

d.add_paragraph()

# ==============================================================================
# BAGIAN A -- TRADE: HASIL UTAMA (dosis TAKTERENSOR / uncensored)
# ==============================================================================
k.bab(d, "A. Hasil Utama -- Dosis Takterensor (Uncensored)")
d.add_paragraph()

t1 = parse_rtf_tables("ppml_main_uncensored.rtf")[0]["rows"]
k.rtftable(d, 1, "Dampak RCEP terhadap ekspor Indonesia (HS6) -- PPML utama & event study, dosis takterensor",
    t1, header_rows=2,
    note="PPML dgn FE tiga-arah (produk-mitra, produk-tahun, mitra-tahun). Galat baku robust cluster mitra dagang. Event study basis tahun 2022. * p<0,10, ** p<0,05, *** p<0,01.")
d.add_paragraph()

t2 = parse_rtf_tables("sdid_results.rtf")[0]["rows"]
landscape_section(d)
k.rtftable(d, 2, "Dampak RCEP terhadap ekspor -- Synthetic DiD (SDID) per negara RCEP (15 negara)",
    t2, header_rows=2, page_w_cm=29.7-2*1.5,
    note="Tiap kolom = satu negara RCEP dijadikan home country. Koefisien 'treat' = ATT SDID (paket resmi Stata). N treated/N total bisa pecahan krn pembobotan sintetis. * p<0,10, ** p<0,05, *** p<0,01.")
portrait_section(d)
d.add_paragraph()

t3 = parse_rtf_tables("margins_main_uncensored.rtf")[0]["rows"]
k.rtftable(d, 3, "Dekomposisi intensive vs extensive margin -- Indonesia HS6, dosis takterensor",
    t3, header_rows=2,
    note="Extensive margin = probabilitas linear ekspor>0. Intensive margin = ln(ekspor) | ekspor>0. FE tiga-arah sama spt Tabel 1. * p<0,10, ** p<0,05, *** p<0,01.")

d.add_paragraph()
d.add_paragraph()

# ==============================================================================
# BAGIAN B -- TRADE: ROBUSTNESS (dosis TERSENSOR / censored)
# ==============================================================================
k.bab(d, "B. Uji Ketahanan -- Dosis Tersensor (Censored)")
d.add_paragraph()

t4 = parse_rtf_tables("ppml_robustness_censored.rtf")[0]["rows"]
k.rtftable(d, 4, "Dampak RCEP terhadap ekspor Indonesia (HS6) -- PPML & event study, dosis tersensor (robustness)",
    t4, header_rows=2,
    note="Spesifikasi identik Tabel 1, dosis tersensor (delta dipaksa >=0). Galat baku robust cluster mitra dagang. * p<0,10, ** p<0,05, *** p<0,01.")
d.add_paragraph()

landscape_section(d)
k.rtftable(d, 5, "Dampak RCEP terhadap ekspor -- SDID per negara RCEP (15 negara)",
    t2, header_rows=2, page_w_cm=29.7-2*1.5,
    note="Tabel identik dgn Tabel 2 -- desain SDID memakai dummy treatment biner, tdk mempunyai varian dosis tersensor/takterensor terpisah. Ditampilkan ulang di sini utk kelengkapan bagian robustness.")
portrait_section(d)
d.add_paragraph()

t6 = parse_rtf_tables("margins_robustness_censored.rtf")[0]["rows"]
k.rtftable(d, 6, "Dekomposisi intensive vs extensive margin -- Indonesia HS6, dosis tersensor (robustness)",
    t6, header_rows=2,
    note="Spesifikasi identik Tabel 3, dosis tersensor. * p<0,10, ** p<0,05, *** p<0,01.")

d.add_paragraph()
d.add_paragraph()

# ==============================================================================
# BAGIAN C -- FDI
# ==============================================================================
k.bab(d, "C. Dampak RCEP terhadap FDI Inward")
d.add_paragraph()

# --- C1: ATT keseluruhan (pooled) + event study, dari csdid (Callaway-Sant'Anna) ---
att = pd.read_stata("fdi_pooled_att.dta")
ev = pd.read_stata("fdi_pooled_event.dta")

def fmt(x):
    return f"{x:.4f}" if pd.notna(x) else ""

def sig(p):
    if pd.isna(p): return ""
    if p < 0.01: return "***"
    if p < 0.05: return "**"
    if p < 0.10: return "*"
    return ""

rows_c1 = []
for _, row in pd.concat([att, ev], ignore_index=True).iterrows():
    rows_c1.append([row["label"], fmt(row["coef"]) + sig(row["p"]), fmt(row["se"]), fmt(row["p"])])

k.jtable(d, 7, "FDI inward -- ATT keseluruhan (pooled, 15 negara RCEP) & event study dinamis (Callaway-Sant'Anna)",
    ["Periode/Ringkasan", "Koefisien (ATT)", "Std. err.", "p-value"], rows_c1,
    note="Outcome = asinh(posisi FDI inward, juta USD). Kontrol = not-yet-treated. Pre_avg/Post_avg = rata2 efek sblm/ssdh treatment; Tm5..Tm1 = tahun sblm treatment; Tp0..Tp2 = tahun ssdh treatment. * p<0,10, ** p<0,05, *** p<0,01.")
d.add_paragraph()

# --- C2: dose-response + robustness FE tiga arah (dari outreg2, reghdfe) ---
t7 = parse_rtf_tables("fdi_dose_response.rtf")[0]["rows"]
k.rtftable(d, 8, "FDI inward -- dose-response RCEP (margin tarif riil) & robustness FE tiga arah",
    t7, header_rows=2,
    note="Dose = rata2 pengurangan tarif RCEP (poin persentase, AHS/MFN - rcep_staged). (9a) FE pasangan+tahun; (9b)-(9c) FE tiga arah (pasangan + reporter x tahun + counterpart x tahun). Galat baku cluster reporter. * p<0,10, ** p<0,05, *** p<0,01.")

d.add_paragraph()
d.add_paragraph()

# --- C3: efek per negara ---
pc = pd.read_stata("fdi_did_per_country.dta")
pc = pc.sort_values("att", ascending=False)
rows_c3 = []
for _, row in pc.iterrows():
    if pd.isna(row["att"]):
        rows_c3.append([row["reporter"], "-", "-", "-", int(row["n_treated_pairs"]), int(row["n_control_pairs"])])
    else:
        rows_c3.append([row["reporter"], fmt(row["att"]) + sig(row["p"]), fmt(row["se"]), fmt(row["p"]),
                         int(row["n_treated_pairs"]), int(row["n_control_pairs"])])

k.jtable(d, 9, "FDI inward -- efek RCEP (ATT) per negara reporter (Callaway-Sant'Anna, subsample per negara)",
    ["Negara", "ATT", "Std. err.", "p-value", "N pasangan treated", "N pasangan control"], rows_c3,
    note="Outcome = asinh(posisi FDI inward, juta USD). '-' = csdid gagal konvergen / observasi treated terlalu sedikit. * p<0,10, ** p<0,05, *** p<0,01.")
d.add_paragraph()

# --- C4: Indonesia -- ekuitas vs utang ---
ed = pd.read_stata("fdi_equity_debt_summary.dta")
label_map = {"equity": "Ekuitas", "debt": "Utang", "total": "Total"}
samp_map = {"pooled": "Pooled (15 negara)", "IDN": "Indonesia"}
rows_c4 = []
for _, row in ed.iterrows():
    rows_c4.append([samp_map[row["sampel"]], label_map[row["jenis"]],
                     fmt(row["att"]) + sig(row["p"]), fmt(row["se"]), fmt(row["p"])])

k.jtable(d, 10, "FDI inward Indonesia -- dekomposisi ATT menurut jenis instrumen (ekuitas vs utang)",
    ["Sampel", "Jenis instrumen", "ATT", "Std. err.", "p-value"], rows_c4,
    note="Ekuitas = total - utang (turunan, krn IMF DIP tdk py kode ekuitas murni). Utang = indikator INWD_D_NETLA_FL_ALL. Outcome = asinh(posisi FDI, juta USD). * p<0,10, ** p<0,05, *** p<0,01.")

d.save("RCEP_Kompilasi_Hasil_Regresi_v2.docx")
print("SELESAI: RCEP_Kompilasi_Hasil_Regresi_v2.docx")
