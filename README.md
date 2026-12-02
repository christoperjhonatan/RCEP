# RCEP — DiD perdagangan & FDI Indonesia

Dua do-file Stata:
- `code/analysis_trade_final.do` — DiD perdagangan: PPML dosis kontinu + event study (HS6 ekspor Indonesia), SDID per negara, margin, sektor HS2.
- `code/analysis_fdi_final.do` — DiD FDI: Callaway–Sant'Anna (`csdid`) dan dosis-respons.

## Data
Data tidak disertakan di repo. Letakkan file berikut di folder kerja, lalu sesuaikan `global WORK` di bagian atas do-file.

| File | Dipakai oleh | Unduh |
|---|---|---|
| `rcep15_MASTER_LONG.dta` (3,8 GB) | trade, FDI (dosis tarif) | [Google Drive](https://drive.google.com/file/d/1hXv6NYhJtCwdbY-7btki20QBfGyFYQzG/view?usp=drive_link) |
| `dataset_2026-09-15T12_33_51.315651810Z_DEFAULT_INTEGRATION_IMF.STA_DIP_12.0.1.csv` (97 MB; IMF DIP) | FDI | [Google Drive](https://drive.google.com/file/d/1nU4_ADOqzpodEXTLsjXueLNGmc7pVgfM/view?usp=drive_link) |
| `RTA DATA.dta` (95 MB) | FDI (kontrol RTA) | [Google Drive](https://drive.google.com/file/d/1SgaSzKEzA39iDUU6a9ILu_xCn_V8PMmh/view?usp=drive_link) |
| `Gravity_V202211_local.dta` (1,4 GB) | FDI (kontrol gravity) | [Google Drive](https://drive.google.com/file/d/1-IjGAj0V67krIlkQ99M-I5OvnIqqx6ql/view?usp=drive_link) |

Paket Stata: `ppmlhdfe`, `reghdfe`, `sdid`, `csdid`, `outreg2`.
