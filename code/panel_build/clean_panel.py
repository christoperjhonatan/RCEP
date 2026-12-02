import pandas as pd

REF = r"G:\My Drive\RCEP\Comtrade Raw\reporter_reference.csv"
IN = r"C:\Users\chris\AppData\Local\Temp\claude\G--My-Drive-RCEP\8ad493d9-27dc-4551-8eac-c2c266005e9d\scratchpad\rcep15_panel_merged_local.csv"
OUT_LOCAL = r"C:\Users\chris\AppData\Local\Temp\claude\G--My-Drive-RCEP\8ad493d9-27dc-4551-8eac-c2c266005e9d\scratchpad\rcep15_panel_clean_local.csv"

ref = pd.read_csv(REF)
valid = ref[(ref['isGroup'] == False) & (ref['entryExpiredDate'].isna())]
VALID_ISO3 = set(valid['reporterCodeIsoAlpha3'].dropna().unique())
print(f"Whitelist negara riil: {len(VALID_ISO3)} kode", flush=True)

first = True
total_in = 0
total_out = 0
drop_partner_group = 0
drop_hs_unclass = 0
drop_self_trade = 0

reader = pd.read_csv(IN, chunksize=1_000_000, dtype={"hs6": str, "home_iso3": str, "partner_iso3": str}, low_memory=False)
for i, chunk in enumerate(reader):
    n0 = len(chunk)
    total_in += n0

    m_group = ~chunk['partner_iso3'].isin(VALID_ISO3)
    drop_partner_group += m_group.sum()

    m_unclass = chunk['hs6'] == '999999'
    drop_hs_unclass += (m_unclass & ~m_group).sum()

    m_self = chunk['home_iso3'] == chunk['partner_iso3']
    drop_self_trade += (m_self & ~m_group & ~m_unclass).sum()

    keep = ~(m_group | m_unclass | m_self)
    clean = chunk[keep].copy()
    clean['hs6'] = clean['hs6'].str.zfill(6)

    clean.to_csv(OUT_LOCAL, mode="w" if first else "a", header=first, index=False)
    first = False
    total_out += len(clean)
    print(f"  chunk {i+1}: in={n0:,} kept={len(clean):,} cumulative_out={total_out:,}", flush=True)

print("DONE CLEANING.", flush=True)
print(f"total_in={total_in:,}", flush=True)
print(f"total_out={total_out:,}", flush=True)
print(f"dropped partner non-country (World/ASEAN/EU/nes/expired)={drop_partner_group:,}", flush=True)
print(f"dropped hs6=999999 (unclassified)={drop_hs_unclass:,}", flush=True)
print(f"dropped self-trade (home==partner)={drop_self_trade:,}", flush=True)
