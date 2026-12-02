# RCEP — dampak terhadap perdagangan & FDI Indonesia

Studi empiris dampak RCEP: ekspor HS6 Indonesia (PPML dosis kontinu, SDID per negara) dan FDI (Callaway–Sant'Anna).

## Struktur
- `code/panel_build/` — membangun `rcep15_MASTER_LONG.dta` (HS6 × tahun × negara asal × mitra; tarif RCEP/MFN/AHS + nilai dagang)
- `code/analysis_trade_final.do` — PPML + event study, SDID 15 negara, margin, sektor HS2
- `code/analysis_fdi_final.do` — FDI (CSDID) dan dosis-respons
- `code/*.py` — figur dan penyusunan laporan
- `results/`, `figures/` — keluaran akhir; `docs/` — laporan dan handbook
- `run_2026-11-19/` — rerun pada data yang diperbarui (SDID & perbandingan data lama–baru)
- `data_small/` — data kecil; **panel besar tidak ada di repo** (3,6 GB; melebihi batas GitHub 100 MB)

## Catatan
- Perangkat lunak: Stata 19 (`ppmlhdfe`, `reghdfe`, `sdid`, `csdid`, `outreg2`) dan Python 3.
- Path di do-file masih absolut (`C:\Users\chris\RCEP_local`); ubah sebelum menjalankan.
- Hasil 19 Nov 2026: tarif & nilai ekspor Indonesia identik dengan versi lama; koefisien ATT biner SDID mengikuti run terbaru.
