import pandas as pd
import numpy as np
import time

LOCAL = r"C:\Users\chris\AppData\Local\Temp\claude\G--My-Drive-RCEP\8ad493d9-27dc-4551-8eac-c2c266005e9d\scratchpad"
TRADE_CSV = LOCAL + r"\rcep15_panel_clean_local.csv"
WITS_RAW = LOCAL + r"\DataJobID-3133592_3133592_mala.dta"
RCEP_MASTER = LOCAL + r"\rcep_master.dta"
OUT_CSV = LOCAL + r"\rcep15_MASTER_LONG.csv"

NAME_TO_ISO3 = {
    "Australia": "AUS", "Brunei": "BRN", "Cambodia": "KHM", "China": "CHN",
    "Indonesia": "IDN", "Japan": "JPN", "Korea, Rep.": "KOR", "Korea": "KOR",
    "Lao PDR": "LAO", "Laos": "LAO", "Malaysia": "MYS", "Myanmar": "MMR",
    "New Zealand": "NZL", "Philippines": "PHL", "Singapore": "SGP",
    "Thailand": "THA", "Vietnam": "VNM",
}
t0 = time.time()

# ============================================================
# [A] AHS + MFN: sudah LONG by year di raw WITS -> tinggal pivot DutyType jadi kolom
# ============================================================
print("[A] Loading raw WITS (AHS+MFN, already long by year)...", flush=True)
wits = pd.read_stata(WITS_RAW, columns=['ReporterName','PartnerName','Product','TariffYear','DutyType','SimpleAverage'])
wits = wits[wits['DutyType'].isin(['AHS','MFN'])].copy()
wits['home_iso3'] = wits['ReporterName'].map(NAME_TO_ISO3)
wits['partner_iso3'] = wits['PartnerName'].map(NAME_TO_ISO3)
wits = wits.dropna(subset=['home_iso3','partner_iso3'])
wits['hs6'] = wits['Product'].astype(str).str.zfill(6)
wits = wits.rename(columns={'TariffYear':'year'})
wits_long = wits.pivot_table(index=['home_iso3','partner_iso3','hs6','year'], columns='DutyType', values='SimpleAverage', aggfunc='first').reset_index()
wits_long.columns.name = None
wits_long = wits_long.rename(columns={'AHS':'ahs','MFN':'mfn'})
print(f"    wits_long shape: {wits_long.shape}  years {wits_long['year'].min()}-{wits_long['year'].max()}  (t={time.time()-t0:.1f}s)", flush=True)

# ============================================================
# [B] RCEP staged schedule: WIDE (rcep_2022..rcep_2057) -> melt to LONG
# ============================================================
print("[B] Loading rcep_master.dta and melting RCEP schedule to long...", flush=True)
rmaster = pd.read_stata(RCEP_MASTER)
rmaster['home_iso3'] = rmaster['eksportir'].map(NAME_TO_ISO3)
rmaster['partner_iso3'] = rmaster['importir'].map(NAME_TO_ISO3)
rmaster['hs6'] = rmaster['hs06'].astype(str).str.zfill(6)

rcep_year_cols = [c for c in rmaster.columns if c.startswith('rcep_') and c[5:].isdigit()]
static_cols = ['hs02','hs02_desc','hs04','hs04_desc','hs06_desc','sitc4','sitc4_desc',
               'bec4','bec4_desc','sna','sna_desc','rcep_day_one','rcep_end','tariff_flag']
static_cols = [c for c in static_cols if c in rmaster.columns]

id_cols = ['home_iso3','partner_iso3','hs6']
rcep_long = rmaster[id_cols + rcep_year_cols].melt(id_vars=id_cols, value_vars=rcep_year_cols,
                                                     var_name='year_col', value_name='rcep_staged')
rcep_long['year'] = rcep_long['year_col'].str.replace('rcep_','').astype(int)
rcep_long = rcep_long.drop(columns=['year_col']).dropna(subset=['rcep_staged'])
print(f"    rcep_long shape: {rcep_long.shape}  years {rcep_long['year'].min()}-{rcep_long['year'].max()}  (t={time.time()-t0:.1f}s)", flush=True)

static_ref = rmaster[id_cols + static_cols].drop_duplicates(subset=id_cols)
print(f"    static_ref shape: {static_ref.shape}  (t={time.time()-t0:.1f}s)", flush=True)

# ============================================================
# [C] Gabungkan AHS/MFN long + RCEP long -> satu tariff panel long
# ============================================================
print("[C] Merging AHS/MFN long + RCEP long on (home,partner,hs6,year)...", flush=True)
tariff_long = wits_long.merge(rcep_long, on=['home_iso3','partner_iso3','hs6','year'], how='outer')
tariff_long = tariff_long.merge(static_ref, on=id_cols, how='left')
print(f"    tariff_long shape: {tariff_long.shape}  (t={time.time()-t0:.1f}s)", flush=True)
tariff_long.to_csv(LOCAL + r"\tariff_long_ref.csv", index=False)

# ============================================================
# [D] Merge ke trade panel LONG (Comtrade), key = home,partner,hs6,year
# ============================================================
print("[D] Merging tariff_long onto Comtrade trade panel (long-long merge)...", flush=True)
TRADE_COLS = ["year","home_iso3","home_country","flow","partner_iso3","partner_country",
              "partner_code","hs6","qty","qtyUnitAbbr","netWgt","value_usd"]
first = True
total = 0
matched_ahs = 0
matched_rcep = 0
for i, chunk in enumerate(pd.read_csv(TRADE_CSV, usecols=lambda c: c in TRADE_COLS, chunksize=1_000_000,
                                        dtype={"hs6": str, "home_iso3": str, "partner_iso3": str}, low_memory=False)):
    chunk["hs6"] = chunk["hs6"].str.zfill(6)
    merged = chunk.merge(tariff_long, on=["home_iso3","partner_iso3","hs6","year"], how="left")
    merged.to_csv(OUT_CSV, mode="w" if first else "a", header=first, index=False)
    first = False
    total += len(merged)
    matched_ahs += merged["ahs"].notna().sum()
    matched_rcep += merged["rcep_staged"].notna().sum()
    print(f"    chunk {i+1}: cumulative {total:,}  ahs_matched {matched_ahs:,}  rcep_matched {matched_rcep:,}  (t={time.time()-t0:.1f}s)", flush=True)

print(f"\nDONE. total={total:,}  ahs_matched={matched_ahs:,} ({100*matched_ahs/total:.1f}%)  rcep_matched={matched_rcep:,} ({100*matched_rcep/total:.1f}%)  total_time={time.time()-t0:.1f}s", flush=True)
