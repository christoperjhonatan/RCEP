# RCEP — DiD perdagangan & FDI Indonesia

Dua do-file Stata:
- `code/analysis_trade_final.do` — DiD perdagangan: PPML dosis kontinu + event study (HS6 ekspor Indonesia), SDID per negara, margin, sektor HS2.
- `code/analysis_fdi_final.do` — DiD FDI: Callaway–Sant'Anna (`csdid`) dan dosis-respons.

## Data
Data tidak disertakan di repo. Letakkan file berikut di folder kerja, lalu sesuaikan `global WORK` di bagian atas do-file.

| File | Dipakai oleh |
|---|---|
| `rcep15_MASTER_LONG.dta` | trade, FDI (dosis tarif) |
| `dataset_2026-09-15T12_33_51.315651810Z_DEFAULT_INTEGRATION_IMF.STA_DIP_12.0.1.csv` (IMF DIP) | FDI |
| `RTA DATA.dta` | FDI (kontrol RTA) |
| `Gravity_V202211_local.dta` | FDI (kontrol gravity) |

Paket Stata: `ppmlhdfe`, `reghdfe`, `sdid`, `csdid`, `outreg2`.
